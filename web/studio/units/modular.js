// Socket numbers are part of the song and take formats. Zero means unplugged.
import { instruments, readConductor, pushConductor } from './conductor.js';
import { UNIT, MOD, P } from '../engine.js';
import { knob, num, pct, BANK_NAMES, NN } from '../ui.js';

const defaults = [.22, .04,.14,.55,.04, .02,.1,.08,.06, .5,.502,.32,.35, 7/31,3/32,0, 1,1];
const blank = Array(19).fill(0);
const lessons = [
  ['Blank', blank, 'Press Start. Connect VCO A Saw to Output In. Try Square in its place.'],
  ['Drone', [...blank.slice(0,12),9], 'Turn Tune on VCO A. The oscillator runs continuously. A gate tells the amplifier when to let it through.'],
  ['Notes', [2,0,1,0,0,0,0,0,9,7,0,0,15], 'Unplug Pitch on VCO A. The rhythm stays, but every note now has the same pitch. Reconnect Sequence Pitch.'],
  ['Pluck', [2,2,1,0,0,0,9,8,14,7,0,0,15], 'Turn Decay on Envelope B to stretch the bright start of each note. Envelope A shapes the volume.'],
  ['Twin saw', [2,2,1,1,9,11,13,8,14,7,0,0,15], 'Move Tune on VCO B just off centre. Listen for a slow pulse as the two waves drift apart.'],
  ['Three in eight', [3,3,1,1,9,12,13,8,14,7,0,0,15], 'Turn Length to 7. The rhythm now slips against the eight pitches. Rotate moves the hits around the circle.'],
  ['Clockwork', [2,19,1,0,0,0,9,8,14,7,0,0,15,17,0,0,0,19], 'Output 1 steps the tune. Output 3 opens the filter and feeds the scope. Change its rate to hear the bright notes move.'],
  ['Slow sweep', [2,0,1,0,0,0,9,18,14,7,0,0,15,17,0,0,0,18], 'Output 2 sweeps the filter and feeds the scope. Try changing its level, then switch between positive and bipolar voltage.'],
  ['Orbit-1', [5,5,4,4,9,12,13,8,14,7,0,0,15], 'Enter notes on Orbit-1 in Rack first. An empty pattern is silent. Mute its mixer strip to hear just the case. Its pitch and gate still reach Studio In.'],
  ['Bass double', [26,26,25,25,9,12,13,8,14,7,0,0,15], 'Program a line on Squelch-03 in Rack first. The case plays the same notes on its own voice. Move Tune on VCO B by an octave or a fifth to harmonise.'],
  ['Kick pulse', [31,0,0,0,0,0,0,0,0,0,9,7,0,0,0,0,0,7,16], 'Program a kick on Pulsar-16 in Rack first. Each kick fires Envelope A, which opens VCA B on a VCO A drone. It plays through Output 2, on the Modular 2 strip. Raise Attack to swell after each hit.'],
  ['Track', [2,37,1,25,0,0,9,18,14,7,11,8,15,17,44,0,0,8,16], 'Tutorial 19. Output 1: the sequencer plucks on Conductor-8 output 1, filter swept by output 2. Output 2: a drone on the Squelch-03 note, swelling after each Vector-9 kick. Each new section resets the tune.'],
];
for (const [,wires] of lessons) while (wires.length<blank.length) wires.push(0);
const colours = ['#ffbd54','#79e3cd','#ff829a','#8cbcff','#deb0fc'];
const colour = i => colours[(i-1)%colours.length];
const signed = n => (n > 0 ? '+' : '') + n;
const tune = v => signed(+((v-.5)*24).toFixed(2));
const gain = v => signed(Math.round((v-.5)*100))+'%';
const rounded = n => v => Math.round(n*v);
const length = v => 1+rounded(31)(v);
const note = n => n ? NN[(n-1)%12]+(2+Math.floor((n-1)/12)) : '–';

export function modularUnit(engine, save) {
  const el = document.getElementById('modular');
  const send = (id,v) => engine.param(UNIT.mod,id,v);
  const u = {
    key:'mod', name:'Modular', el, vol:.6, mute:false, bank:0,
    onLevel:()=>send(P.level,u.vol), onMute:()=>send(P.mute,+u.mute),
    drawMute:()=>el.querySelector('.cut')?.setAttribute('aria-pressed',u.mute),
    setPlayBank:b=>{ playBank=b; },
    drawSolo:on=>{solo=on;el.querySelector('.solo')?.setAttribute('aria-pressed',on);},
    push, render, show, restore, monitor,
    state:()=>({vol:u.vol,mute:u.mute,vol2:second.vol,mute2:second.mute,bank:u.bank,inputs,knobs,notes,conductor}),
  };
  // Output 2 has its own mixer strip, Modular 2. Section mutes cover both.
  const second = u.second = {
    key:'mod2', name:'Modular 2', el, vol:.6, mute:false,
    onLevel:()=>engine.param(UNIT.mod2,P.level,second.vol),
    onMute:()=>engine.param(UNIT.mod2,P.mute,+second.mute),
    drawMute:()=>{}, setPlayBank:()=>{}, show:()=>{},
  };
  let conductor=readConductor(), trace, solo=false, lastSeq=-1, lastRhythm=-1;
  let inputs=blank.slice(), knobs=defaults.slice(), notes=Array(64).fill(0);
  notes.splice(0,8, 1,13,8,11,1,16,8,13);
  let selected=0, playBank=null, step=-1, panel, hint, ring, leads, jacks, guide=0;
  function restore(s) {
    u.vol=num(s.vol,.6,0,1);
    u.mute=s.mute===true;
    second.vol=num(s.vol2,.6,0,1);
    second.mute=s.mute2===true;
    u.bank=Math.floor(num(s.bank,0,0,7));
    conductor=readConductor(s.conductor);
    inputs=blank.map((_,i)=>Number.isInteger(s.inputs?.[i]) && s.inputs[i]>=0 && s.inputs[i]<=MOD.outs ? s.inputs[i] : 0);
    knobs=defaults.map((v,i)=>num(s.knobs?.[i],v,0,1));
    notes=Array.from({length:64},(_,i)=>Math.floor(num(s.notes?.[i],0,0,25)));
    guide=lessons.findIndex(([,wires])=>wires.every((v,i)=>inputs[i]===v));
  }
  function push() {
    u.onLevel(); u.onMute(); second.onLevel(); second.onMute();
    pushConductor(conductor,send);
    knobs.forEach((v,i)=>send(MOD.knob+i,v));
    notes.forEach((v,i)=>send(MOD.step+i,v));
    inputs.forEach((v,i)=>send(MOD.input+i,v));
    engine.call('select_bank',UNIT.mod,u.bank);
  }
  function rhythm() {
    const n=length(knobs[13]), h=Math.min(n,rounded(32)(knobs[14])), r=rounded(31)(knobs[15]);
    ring.innerHTML=Array.from({length:n},(_,i)=>{
      const angle=i*360/n;
      const hit=((i+n-r%n)*h)%n<h;
      return `<i class="${hit?'hit':''}" style="transform:rotate(${angle}deg) translateY(-36px)"></i>`;
    }).join('');
  }
  function show(n) {
    step=n;
    if (!ring) return;
    if (n<0) lastSeq=lastRhythm=-1;
    lights();
    el.querySelector('.running').textContent=playBank==null?'': 'Playing '+BANK_NAMES[playBank];
  }
  function lights() {
    [...ring.children].forEach((dot,i)=>dot.classList.toggle('now',i===lastRhythm));
    panel.querySelectorAll('.steps select').forEach((s,i)=>s.classList.toggle('now',playBank===u.bank && lastSeq===i));
  }
  function monitor(m,offset) {
    if (el.hidden || !trace || m.length<offset+MOD.outs+2) return;
    const report=m.slice(offset);
    if (lastSeq!==report[MOD.outs] || lastRhythm!==report[MOD.outs+1]) {
      lastSeq=report[MOD.outs]; lastRhythm=report[MOD.outs+1]; lights();
    }
    trace(report,inputs[17]);
    for (let i=1;i<=MOD.outs;i++) {
      jacks[i].style.setProperty('--signal',Math.min(1,Math.abs(report[i-1])/5));
    }
  }
  function draw() {
    if (!panel?.offsetWidth) return;
    const rect=panel.getBoundingClientRect();
    const centre=button=>{
      const b=button.firstChild.getBoundingClientRect();
      return [b.left+b.width/2-rect.left,b.top+b.height/2-rect.top];
    };
    leads.innerHTML=inputs.map((out,i)=>{
      const input=jacks['i'+i];
      input.style.setProperty('--lead',out?colour(out):'transparent');
      input.title=out?jacks[out].ariaLabel+' → '+input.ariaLabel+' · Click to unplug':input.ariaLabel;
      if (!out) return '';
      const [x,y]=centre(jacks[out]), [a,b]=centre(input);
      const sag=Math.min(100,30+Math.abs(a-x)*.14);
      return `<path stroke="${colour(out)}" d="M${x} ${y} C${x} ${y+sag} ${a} ${b+sag} ${a} ${b}"/>`;
    }).join('');
    Object.entries(jacks).forEach(([key,b])=>b.setAttribute('aria-pressed',+key===selected));
    hint.textContent=selected?jacks[selected].ariaLabel+' selected. Choose an input or press Escape.':'Drag or click a coloured output, then a white input. Click a connected input to unplug.';
  }
  function patch(i) {
    inputs[i]=selected;
    send(MOD.input+i,selected);
    selected=0; draw(); save();
  }
  const resize=new ResizeObserver(draw);
  function render() {
    resize.disconnect();
    selected=0; jacks={};
    el.innerHTML=`<div class="patchbar"><strong>Pulsar Modular</strong><span>Load wiring</span>
      ${lessons.map(([name],i)=>`<button class="sm" data-patch="${i}">${name}</button>`).join('')}
      <button class="sm dim">Dim cables</button><button class="sm solo">Solo</button><button class="sm cut">Mute</button></div>
      <div class="lesson"></div><div class="case"><svg aria-hidden="true"></svg></div>
      <p class="patchhelp" role="status"></p>`;
    panel=el.querySelector('.case'); leads=panel.querySelector('svg'); hint=el.querySelector('.patchhelp');
    el.querySelector('.lesson').textContent=lessons[guide]?.[2] ?? 'Custom patch. Hover over a connected input to trace its cable.';
    el.querySelectorAll('[data-patch]').forEach(b=>b.onclick=()=>{
      guide=+b.dataset.patch;
      inputs=lessons[guide][1].slice();
      inputs.forEach((v,i)=>send(MOD.input+i,v));
      el.querySelector('.lesson').textContent=lessons[guide]?.[2] ?? 'Custom patch. Hover over a connected input to trace its cable.';
      selected=0; draw(); save();
    });
    el.querySelector('.dim').onclick=()=>leads.classList.toggle('faint');
    el.querySelector('.cut').onclick=()=>{u.mute=!u.mute;u.onMute();u.drawMute();save();};
    el.querySelector('.solo').onclick=()=>u.toggleSolo();
    u.drawSolo(solo); u.drawMute();
    const row=()=>panel.appendChild(document.createElement('div'));
    let rail=row();
    function module(name, weight, controls, ports) {
      const m=rail.appendChild(document.createElement('section'));
      m.style.flexGrow=weight;
      m.innerHTML=`<h3>${name}</h3><div class="controls"></div><div class="ports"></div>`;
      const c=m.querySelector('.controls');
      controls.forEach(([id,label,fmt=pct])=>knob(c,label,()=>knobs[id],v=>{
        knobs[id]=v; send(MOD.knob+id,v);
        if (id>=13 && id<=15) {rhythm();show(step);}
      },fmt,0,1,save));
      ports.forEach(([key,label])=>{
        const out=typeof key==='number';
        const b=document.createElement('button');
        jacks[key]=b;
        b.className=out?'source':'sink';
        b.ariaLabel=name+' '+label+(out?' output':' input');
        b.innerHTML=`<i></i>${label}`;
        if (out) {
          b.style.setProperty('--lead',colour(key));
          b.title=b.ariaLabel;
          let dragged=false;
          b.onpointerdown=e=>{
            dragged=false;
            b.setPointerCapture(e.pointerId);
          };
          b.onpointermove=e=>{
            if (!b.hasPointerCapture(e.pointerId)) return;
            const rect=panel.getBoundingClientRect(), jack=b.firstChild.getBoundingClientRect();
            const x=jack.left+jack.width/2-rect.left, y=jack.top+jack.height/2-rect.top;
            const a=e.clientX-rect.left, d=e.clientY-rect.top;
            if (!dragged && Math.hypot(a-x,d-y)<10) return;
            dragged=true;
            leads.querySelector('.loose')?.remove();
            leads.insertAdjacentHTML('beforeend',`<path class="loose" stroke="${colour(key)}" d="M${x} ${y} Q${(x+a)/2} ${Math.max(y,d)+50} ${a} ${d}"/>`);
          };
          b.onpointercancel=draw;
          b.onpointerup=e=>{
            const target=document.elementFromPoint(e.clientX,e.clientY)?.closest('.sink');
            if (target && panel.contains(target)) {
              dragged=true;
              selected=key;
              patch(+target.dataset.input);
            } else draw();
          };
          b.onclick=e=>{
            if (dragged && e.detail) return;
            selected=selected===key?0:key;
            draw();
          };
        } else { b.dataset.input=key.slice(1); b.onclick=()=>patch(+key.slice(1)); }
        m.lastChild.appendChild(b);
      });
      return c;
    }
    trace=instruments(conductor,send,save,module,colour);
    rail=row();
    const seq=module('Sequence',4,[],[['i13','Clock'],['i14','Reset'],[1,'Pitch'],[2,'Gate']]);
    seq.innerHTML=`<div class="banks">${[...BANK_NAMES].map((b,i)=>`<button aria-pressed="${u.bank===i}">${b}</button>`).join('')}</div><div class="steps"></div><span class="running"></span>`;
    seq.querySelectorAll('button').forEach((b,i)=>b.onclick=()=>{
      u.bank=i;engine.call('select_bank',UNIT.mod,i);render();save();
    });
    for (let i=0;i<8;i++) {
      const s=seq.querySelector('.steps').appendChild(document.createElement('select')), index=u.bank*8+i;
      s.ariaLabel='Step '+(i+1);
      s.innerHTML=Array.from({length:26},(_,n)=>`<option value="${n}">${note(n)}</option>`).join('');
      s.value=notes[index];
      s.onchange=()=>{notes[index]=+s.value;send(MOD.step+index,+s.value);save();};
    }
    const rhythmPanel=module('Euclidean',3,[[13,'Length',length],[14,'Hits',rounded(32)],[15,'Rotate',rounded(31)]],[['i15','Clock'],['i16','Reset'],[3,'Gate']]);
    ring=document.createElement('div');ring.className='pulsewheel';rhythmPanel.prepend(ring);rhythm();
    module('LFO',1,[[0,'Rate',v=>(.05+12*v*v).toFixed(2)+' Hz']],[[6,'Sine']]);
    for (let i=0;i<2;i++) module('Envelope '+(i?'B':'A'),2,['Attack','Decay','Sustain','Release'].map((n,j)=>[1+4*i+j,n]),[['i'+i,'Gate'],[7+i,'Out']]);
    rail=row(); rail.className='voices';
    for (let i=0;i<2;i++) module('VCO '+(i?'B':'A'),2,[[9+i,'Tune',tune]],[['i'+(2+i),'Pitch'],[9+i*2,'Saw'],[10+i*2,'Square']]);
    module('Mix',2,[[16,'A',gain],[17,'B',gain]],[['i4','A'],['i5','B'],[13,'Out']]);
    module('Filter',2,[[11,'Cutoff'],[12,'Res']],[['i6','In'],['i7','CV'],[14,'Low']]);
    for (let i=0;i<2;i++) module('VCA '+(i?'B':'A'),2,[],[['i'+(8+i*2),'In'],['i'+(9+i*2),'CV'],[15+i,'Out']]).innerHTML='<span class="amp">▷</span>';
    const output=module('Output',2,[],[['i12','In 1'],['i18','In 2']]);
    u.updVol=knob(output,'Level 1',()=>u.vol,v=>{u.vol=v;u.onLevel();u.onVolChange?.();},pct,0,1,save);
    second.updVol=knob(output,'Level 2',()=>second.vol,v=>{second.vol=v;second.onLevel();second.onVolChange?.();},pct,0,1,save);
    // Studio In: what the other boxes are playing, as voltages.
    rail=row(); rail.className='studio-in';
    const label=(c,t)=>{c.textContent=t;};
    label(module('Orbit-1',2,[],[[4,'Pitch'],[5,'Gate']]),'Studio In');
    label(module('Squelch-03',4,[],[[25,'Pitch'],[26,'Gate'],[27,'Accent'],[28,'Slide']]),'Studio In');
    label(module('Nova-6',2,[],[[29,'Pitch'],[30,'Gate']]),'Lowest note');
    for (const [name,first] of [['Pulsar-16',31],['Vector-9',37]]) {
      label(module(name,6,[],['BD','SD','CP','CH','OH','Acc'].map((n,i)=>[first+i,n])),'Studio In');
    }
    label(module('Song',2,[],[[43,'Bar'],[44,'Section']]),'Pulses');
    panel.onkeydown=e=>{if(e.key==='Escape'){selected=0;draw();}};
    panel.querySelectorAll("section").forEach(m=>resize.observe(m));
    resize.observe(panel); show(step); draw();
  }
  return u;
}
