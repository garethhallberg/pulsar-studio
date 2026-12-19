// Each panel owns its first socket permanently, even if its title changes.
const players = ['i49','i50'];
const layoutVersion = 2;
export const factory = [
  ['17','i17'],
  ['45','i19','i21','i22'],
  ['i13','i15','6','i0','i1'],
  ['i2','i3','i4','i6','i8','i10','i12'],
  ['4','25','29','31','37','43'],
  ['i41','i43','i47','i48',...players],
];
const families = [
  ['i47','i48'],
  ['i2','i3','i23','i32'], ['i0','i1','i24','i33'], ['i8','i10','i25','i34'],
  ['6','53','61'], ['i6','i27','i36'], ['i4','i29','i38'], ['i22','i31','i40'],
];
const keys = new Set([...factory.flat(), ...families.flat()]);
const limit = 10;

export function readLayout(raw) {
  const seen = new Set();
  const rails = [];
  if (Array.isArray(raw?.rails)) {
    for (const row of raw.rails.slice(0,limit)) {
      if (!Array.isArray(row)) continue;
      rails.push(row.slice(0,keys.size).filter(id=>{
        if (!keys.has(id) || seen.has(id)) return false;
        seen.add(id);
        return true;
      }));
    }
  }
  if (!seen.size) return {version:layoutVersion, rails:factory.map(row=>row.slice()), folded:factory.map(()=>false), zoom:100};
  const folded = rails.map((_,i)=>raw.folded?.[i]===true);
  const zoom = [60,70,80,90,100,110,120,130,140,150].includes(raw.zoom) ? raw.zoom : 100;
  // Old songs and autosaves explicitly list the original four utilities.
  // Mark migrated layouts so deliberately removing both players stays permanent.
  if (raw.version === undefined && rails[5]?.join(',') === 'i41,i43,i47,i48' &&
      !players.some(id=>seen.has(id))) {
    rails[5].push(...players);
  }
  return {version:layoutVersion,rails,folded,zoom};
}

export function movePanel(layout,id,row,before) {
  if (!keys.has(id) || !layout.rails[row] || id===before) return;
  for (const rail of layout.rails) {
    const i=rail.indexOf(id);
    if (i>=0) rail.splice(i,1);
  }
  const dest=layout.rails[row], index=dest.indexOf(before);
  dest.splice(index<0 ? dest.length : index,0,id);
  layout.folded[row]=false;
}

// Keep custom positions. Missing players go beside their partner or on rail 6.
export function showSamples(layout) {
  const {rails,folded}=layout;
  const partner=rails.findIndex(row=>players.some(id=>row.includes(id)));
  const dest=partner<0 ? Math.min(5,rails.length-1) : partner;
  let changed=false;
  for (const id of players) {
    const row=rails.findIndex(ids=>ids.includes(id));
    if (row<0) {rails[dest].push(id); changed=true;}
    const r=row<0 ? dest : row;
    if (folded[r]) {folded[r]=false; changed=true;}
  }
  return changed;
}

export function caseEditor({el,panel,layout,modules,save,draw,copy,connected,remove}) {
  const q=s=>el.querySelector(s);
  const viewport=q('.case-window'), bar=q('.case-tools'), tray=q('.case-tray');
  const list=q('.available'), target=q('.destination'), detail=q('.module-tip');
  const stock=document.createElement('aside');
  stock.hidden=true;
  panel.append(stock);
  const name=id=>modules.get(id).name;
  const placed=()=>layout.rails.flat();
  const button=(text,title,action)=>{
    const b=document.createElement('button');
    b.className='sm'; b.textContent=text; b.title=title; b.ariaLabel=title;
    b.onclick=action;
    return b;
  };
  let editing=false, destination=0, dragging=null;
  const scale=()=>{
    panel.style.zoom=layout.zoom+'%';
    panel.style.minWidth=layout.zoom>100 ? layout.zoom+'%' : '';
    q('.scale').textContent=layout.zoom+'%';
    q('.smaller').disabled=layout.zoom<=60;
    q('.larger').disabled=layout.zoom>=150;
  };
  function update(store=true) {
    const previous=list.value;
    const mounted=placed();
    destination=Math.min(destination,layout.rails.length-1);
    target.replaceChildren(...layout.rails.map((_,i)=>new Option('Rail '+(i+1),String(i))));
    target.value=destination;
    list.replaceChildren(...[...modules.keys()].filter(id=>!mounted.includes(id)).map(id=>new Option(name(id),id)));
    if (previous && !mounted.includes(previous)) list.value=previous;
    list.disabled=q('.mount').disabled=!list.length;
    q('.new-rail').disabled=layout.rails.length>=limit;
    list.onchange=()=>{detail.textContent=modules.get(list.value)?.tip ?? 'All modules are in the case.';};
    list.onchange();
    panel.classList.toggle('arranging',editing);
    for (const {node} of modules.values()) stock.append(node);
    panel.querySelectorAll(':scope > .rail').forEach(r=>r.remove());
    layout.rails.forEach((ids,r)=>{
      const rail=document.createElement('div');
      rail.className='rail'; rail.dataset.row=r;
      panel.append(rail);
      const header=document.createElement('header');
      const folded=!!layout.folded[r];
      const fold=button((folded?'▸  ':'▾  ')+'Rail '+(r+1),(folded?'Unfold':'Fold')+' rail '+(r+1),()=>{
        layout.folded[r]=!folded; update();
      });
      fold.setAttribute('aria-expanded',!folded);
      header.append(fold);
      const summary=document.createElement('span');
      summary.textContent=folded ? ids.map(name).join('  ·  ') : ids.length ? '' : 'Drop a module here';
      header.append(summary);
      if (editing && !ids.length && layout.rails.length>1) {
        header.append(button('Remove rail','Remove empty rail '+(r+1),()=>{
          layout.rails.splice(r,1); layout.folded.splice(r,1); update();
        }));
      }
      rail.append(header);
      ids.forEach((id,i)=>{
        const {node}=modules.get(id);
        node.hidden=folded;
        rail.append(node);
        node.querySelector('.mounts')?.remove();
        if (!editing) return;
        const tools=document.createElement('div');
        tools.className='mounts';
        const grip=button('⠿ '+name(id),'Drag '+name(id)+' or use arrow keys',()=>{});
        grip.className='grip';
        grip.onkeydown=e=>{
          const rows=layout.rails;
          if (!['ArrowLeft','ArrowRight','ArrowUp','ArrowDown'].includes(e.key)) return;
          e.preventDefault();
          const to=r+(e.key==='ArrowUp'?-1:e.key==='ArrowDown'?1:0);
          if (!rows[to] || (e.key==='ArrowLeft' && !i)) return;
          movePanel(layout,id,to,rows[to][to===r ? i+(e.key==='ArrowLeft'?-1:2) : i]);
          update(); node.querySelector('.grip').focus();
        };
        grip.onpointerdown=e=>{
          if (e.button!==0) return;
          grip.focus({preventScroll:true});
          grip.setPointerCapture(e.pointerId);
          dragging=id; node.classList.add('moving');
        };
        const clear=()=>panel.querySelectorAll('.moving,.insert,.drop').forEach(n=>n.classList.remove('moving','insert','drop'));
        function locate(e) {
          const hit=document.elementFromPoint(e.clientX,e.clientY);
          const row=hit?.closest('.rail');
          if (!row || !panel.contains(row)) return null;
          const section=hit.closest('section');
          let before=section;
          if (section) {
            const box=section.getBoundingClientRect();
            if (e.clientX>box.left+box.width/2) before=section.nextElementSibling;
          }
          return {row,before};
        }
        grip.onpointermove=e=>{
          if (dragging!==id) return;
          clear(); node.classList.add('moving');
          const dest=locate(e);
          if (dest) (dest.before || dest.row).classList.add(dest.before?'insert':'drop');
          const bounds=viewport.getBoundingClientRect();
          if (e.clientX<bounds.left+36) viewport.scrollLeft-=24;
          if (e.clientX>bounds.right-36) viewport.scrollLeft+=24;
          if (e.clientY<bounds.top+36) viewport.scrollTop-=24;
          if (e.clientY>bounds.bottom-36) viewport.scrollTop+=24;
        };
        grip.onpointercancel=()=>{dragging=null;clear();};
        grip.onpointerup=e=>{
          if (dragging!==id) return;
          dragging=null; clear();
          const dest=locate(e);
          if (!dest || dest.before===node || (dest.row===rail && dest.before===node.nextElementSibling)) return;
          movePanel(layout,id,+dest.row.dataset.row,dest.before?.dataset.slot);
          update();
        };
        tools.append(grip);
        const spare=families.find(group=>group.includes(id))?.find(k=>!mounted.includes(k) && !connected(k));
        if (spare) tools.append(button('⧉','Duplicate '+name(id)+' as '+name(spare),()=>{
          copy(id,spare); movePanel(layout,spare,r,ids[i+1]); update();
        }));
        const off=button('×','Remove '+name(id)+' and unplug its cables',()=>{
          if (connected(id) && off.textContent==='×') { off.textContent='Unplug?'; return; }
          remove(id); ids.splice(i,1); destination=r; update();
          list.value=id; list.onchange();
        });
        off.onblur=()=>{off.textContent='×';};
        off.disabled=mounted.length===1;
        tools.append(off);
        node.prepend(tools);
      });
    });
    scale(); draw();
    if (store) save();
  }
  q('.show-samples').onclick=()=>{
    if (showSamples(layout)) update();
    modules.get(players[0]).node.scrollIntoView({block:'nearest'});
  };
  target.onchange=()=>{destination=+target.value;};
  q('.mount').onclick=()=>{
    const id=list.value;
    movePanel(layout,id,destination); update();
    modules.get(id).node.scrollIntoView({block:'nearest'});
  };
  q('.new-rail').onclick=()=>{
    destination=layout.rails.length; layout.rails.push([]); layout.folded.push(false); update();
    panel.lastChild.scrollIntoView({block:'nearest'});
  };
  q('.wired').onclick=()=>{
    // Keep the final output in reach even on a silent patch.
    const rows=layout.rails.map(row=>row.filter(id=>connected(id) || id==='i12')).filter(row=>row.length);
    layout.rails=rows.length ? rows : [['i12']];
    layout.folded=layout.rails.map(()=>false);
    update();
  };
  q('.standard').onclick=()=>{
    const extras=placed().filter(id=>!factory.flat().includes(id));
    Object.assign(layout,readLayout());
    if (extras.length) {layout.rails.push(extras); layout.folded.push(false);}
    update();
  };
  q('.arrange').onclick=e=>{
    editing=!editing; tray.hidden=!editing;
    e.currentTarget.textContent=editing?'Done':'Edit layout';
    e.currentTarget.setAttribute('aria-pressed',editing);
    update(false);
  };
  bar.querySelectorAll('[data-zoom]').forEach(b=>b.onclick=()=>{
    layout.zoom=+b.dataset.zoom ? layout.zoom+Number(b.dataset.zoom) : 100;
    scale(); draw(); save();
  });
  // A rail header doubles as a pan handle, away from knobs and sockets.
  let pan;
  viewport.onpointerdown=e=>{
    if (e.button!==0 || !e.target.closest('.rail header') || e.target.closest('button')) return;
    viewport.setPointerCapture(e.pointerId);
    pan=[viewport.scrollLeft+e.clientX,viewport.scrollTop+e.clientY];
  };
  viewport.onpointermove=e=>{
    if (!pan || !viewport.hasPointerCapture(e.pointerId)) return;
    viewport.scrollLeft=pan[0]-e.clientX;
    viewport.scrollTop=pan[1]-e.clientY;
  };
  viewport.onlostpointercapture=()=>{pan=null;};
  // A wiring lesson or an older file may need a panel that was taken out.
  function reveal() {
    const mounted=placed();
    let changed=false;
    for (const id of modules.keys()) {
      if (mounted.includes(id) || !connected(id)) continue;
      const home=factory.findIndex(row=>row.includes(id));
      const row=Math.min(home<0?3:home,layout.rails.length-1);
      layout.rails[row].push(id);
      layout.folded[row]=false;
      changed=true;
    }
    if (changed) update(false);
  }
  update(false);
  reveal();
  return reveal;
}
