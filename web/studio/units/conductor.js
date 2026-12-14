// Stored in this order per output. Keep in step with Channel::set in Rust.
import { MOD } from '../engine.js';
import { num } from '../ui.js';

const rates = ['÷64','÷32','÷16','÷8','÷4','÷3','÷2','×1','×1.5','×2','×3','×4','×6','×8','×12','×16'];
const shapes = ['Gate','Sine','Triangle','Random','Decay','Euclid'];
const times = ['10 ms','100 ms','2 s','8 s'];
const options = labels => labels.map((label,i)=>`<option value="${i}">${label}</option>`).join('');
const initial = [[9,0],[4,1],[10,0],[7,0],[6,2],[11,5],[9,3],[3,4]];
const bounds = [[0,15],[0,5],[0,1],[.01,.99],[0,1],[0,1],[1,32],[0,32],[0,64],[0,1]];

export function readConductor(s) {
  const channels=initial.map(([rate,shape],i)=>{
    const row=[rate,shape,i===1 ? .4 : 1,.5,0,1,8,3,0,0];
    return row.map((d,k)=>{
      const v=num(s?.channels?.[i]?.[k],d,...bounds[k]);
      return k>=2 && k<=5 ? v : Math.round(v);
    });
  });
  return {channels,time:Math.round(num(s?.time,2,0,3)),seed:Math.round(num(s?.seed,1,0,65535))};
}

export function pushConductor(state,send) {
  state.channels.forEach((row,i)=>row.forEach((v,k)=>send(MOD.channel+10*i+k,v)));
  send(MOD.time,state.time);
  send(MOD.seed,state.seed);
}

export function instruments(state,send,save,module,colour) {
  const bank=module('Conductor-8',3,[],initial.map((_,i)=>[17+i,String(i+1)]));
  bank.parentElement.classList.add('conductor');
  const scope=module('Oscilloscope',2,[],[['i17','In']]);
  scope.parentElement.classList.add('scope');
  bank.innerHTML=`<div class="channels"></div><div class="editor"></div>`;
  const channels=bank.firstChild, editor=bank.lastChild;
  let selected=0;
  const traces=state.channels.map((row,i)=>{
    const button=document.createElement('button');
    button.style.setProperty('--channel',colour(17+i));
    button.innerHTML=`<b>${i+1}</b><span></span><svg viewBox="0 0 80 28" preserveAspectRatio="none" aria-hidden="true"><path/></svg>`;
    button.onclick=()=>edit(i);
    channels.append(button);
    return {button,path:button.querySelector('path'),values:new Float32Array(40)};
  });

  function edit(i) {
    selected=i;
    const row=state.channels[i];
    editor.replaceChildren();
    function label(text,control) {
      const l=document.createElement('label');
      l.append(text,control);
      editor.append(l);
      return l;
    }
    function change(k,v) {
      row[k]=v;
      send(MOD.channel+10*selected+k,v);
      summary();
      save();
    }
    function select(k,name,choices) {
      const s=document.createElement('select');
      s.innerHTML=options(choices);
      s.value=row[k];
      s.onchange=()=>{change(k,+s.value); if (k===1) {edit(i); editor.querySelectorAll('select')[1].focus();}};
      label(name,s);
    }
    function slider(k,name,format) {
      const s=document.createElement('input');
      s.type='range';
      [s.min,s.max]=bounds[k];
      s.step=k<6 ? .01 : 1;
      s.value=row[k];
      const value=document.createElement('output');
      const update=()=>{
        value.textContent=format?format(row[k]):String(row[k]);
        s.setAttribute('aria-valuetext',value.textContent);
      };
      label(name,s).append(value);
      s.oninput=()=>{change(k,+s.value);update();};
      update();
    }
    const pct=v=>Math.round(v*100)+'%';
    select(0,'Rate',rates);
    select(1,'Shape',shapes);
    slider(2,'Level',v=>+(5*v).toFixed(2)+' V');
    if (![1,3].includes(row[1])) slider(3,row[1]===2?'Peak':row[1]===4?'Decay':'Width',pct);
    slider(4,'Phase',pct);
    slider(5,'Chance',pct);
    if (row[1]===5) {slider(6,'Length');slider(7,'Hits');}
    slider(8,'Repeat',v=>v||'Off');
    select(9,'Range',['Positive','Bipolar']);
    summary();
  }
  function summary() {
    traces.forEach(({button},i)=>{
      const [r,s]=state.channels[i];
      button.children[1].textContent=rates[r]+' '+shapes[s];
      button.setAttribute('aria-pressed',i===selected);
      button.ariaLabel='Edit output '+(i+1)+', '+rates[r]+' '+shapes[s];
    });
  }
  edit(0);
  const seed=document.createElement('input');
  seed.type='number';seed.min=0;seed.max=65535;seed.value=state.seed;
  seed.ariaLabel='Random seed';
  seed.onchange=()=>{
    state.seed=Math.round(num(seed.valueAsNumber,state.seed,0,65535));
    seed.value=state.seed;send(MOD.seed,state.seed);save();
  };
  bank.parentElement.querySelector('h3').append(' · Seed ',seed);

  scope.innerHTML=`<div class="screen">
    <svg viewBox="0 0 320 110" preserveAspectRatio="none" aria-label="Voltage over time" role="img">
      <path class="grid" d="M0 5H320 M0 30H320 M0 55H320 M0 80H320 M0 105H320 M80 0V110 M160 0V110 M240 0V110"/>
      <path class="wave"/>
    </svg>
    <span>+5<br>0<br>−5</span>
    </div>
    <div class="readout"><select aria-label="Scope time span">${options(times)}</select>
    <output></output><button class="sm" aria-pressed="false">Freeze</button></div>`;
  const time=scope.querySelector('select'), hold=scope.querySelector('button');
  const path=scope.querySelector('.wave'), voltage=scope.querySelector('output');
  let frozen=false;
  time.value=state.time;
  time.onchange=()=>{state.time=+time.value;send(MOD.time,state.time);save();if (frozen) hold.click();};
  hold.onclick=()=>{frozen=!frozen;hold.setAttribute('aria-pressed',frozen);hold.textContent=frozen?'Resume':'Freeze';};

  // These are measured samples. Even the preview strips follow the Rust engine
  // when a recorded take changes a control independently of the panel.
  return (m,source)=>{
    traces.forEach(({path,values},i)=>{
      values.copyWithin(0,1);
      values[39]=m[16+i];
      let line='';
      values.forEach((v,j)=>{line+=(j?'L':'M')+(j*2)+' '+(14-2.5*v).toFixed(1);});
      path.setAttribute('d',line);
    });
    if (frozen) return;
    let line='';
    for (let i=MOD.outs+2;i<m.length;i+=2) {
      const x=i-MOD.outs-2;
      line+=(x?'L':'M')+x+' '+(55-10*m[i]).toFixed(1)+'V'+(55-10*m[i+1]).toFixed(1);
    }
    path.setAttribute('d',line);
    voltage.textContent=source?m[source-1].toFixed(2)+' V':'Patch In';
  };
}
