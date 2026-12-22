// This shelf belongs to the local studio. Loading a patch never changes the mixer.
import { recall, remember } from '../session.js';
const key='pulsarCasePatches';
let library=await recall(key);

export function patchShelf(el,state,load) {
  const toggle=el.querySelector('.patches'), shelf=el.querySelector('.patch-shelf');
  shelf.innerHTML=`<strong>My patches</strong>
    <input maxlength="48" placeholder="Patch name" aria-label="Patch name">
    <button class="sm">Save patch</button>
    <select aria-label="Saved patches"></select>
    <button class="sm">Load patch</button><button class="sm">Delete</button>
    <span role="status"></span>`;
  const input=shelf.querySelector('input'), select=shelf.querySelector('select');
  const [save,recall,del]=shelf.querySelectorAll('button'), status=shelf.querySelector('span');
  let items=[], pending=null;
  try {
    const data=library;
    if (Array.isArray(data)) items=data.filter(x=>typeof x?.name==='string' && Array.isArray(x.patch?.inputs));
  } catch { status.textContent='Could not read the patch library.'; }
  function reset() {
    pending=null;
    status.textContent='Saved on this Mac, including all eight Sequence banks.';
  }
  function list(index=0) {
    select.replaceChildren(...items.map((x,i)=>new Option(x.name,String(i))));
    select.disabled=recall.disabled=del.disabled=!items.length;
    if (items.length) select.selectedIndex=index;
  }
  function confirmAction(action,message) {
    if (pending===action) return true;
    pending=action;
    status.textContent=message;
    return false;
  }
  async function write(next,index,message) {
    save.disabled=del.disabled=true;
    try { await remember(key,next); library=next; }
    catch { status.textContent='Could not save changes on this Mac.'; return; }
    finally { save.disabled=del.disabled=false; }
    items=next; list(index); reset(); status.textContent=message;
  }
  toggle.onclick=()=>{
    shelf.hidden=!shelf.hidden;
    toggle.setAttribute('aria-expanded',!shelf.hidden);
    reset();
  };
  input.oninput=reset;
  select.onchange=()=>{reset(); input.value=items[select.selectedIndex].name;};
  save.onclick=()=>{
    const name=input.value.trim();
    if (!name) {reset(); status.textContent='Enter a patch name.'; input.focus(); return;}
    const index=items.findIndex(x=>x.name===name);
    if (index>=0 && !confirmAction(save,'Press Save patch again to replace this patch.')) return;
    const {inputs,knobs,notes,bank,conductor,root,scale,layout,samples}=state();
    const patch=JSON.parse(JSON.stringify({inputs,knobs,notes,bank,conductor,root,scale,layout,samples}));
    const next=items.slice(), i=index<0 ? items.length : index;
    next[i]={name,patch};
    write(next,i,'Saved '+name);
  };
  recall.onclick=()=>{
    if (confirmAction(recall,'Press Load patch again to replace the case and its sequence.')) load(items[select.selectedIndex].patch);
  };
  del.onclick=()=>{
    if (confirmAction(del,'Press Delete again to remove the selected patch.'))
      write(items.filter((_,i)=>i!==select.selectedIndex),0,'Patch deleted.');
  };
  list();
}
