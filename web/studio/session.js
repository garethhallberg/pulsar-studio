// A long clip exceeds localStorage on its own. Read older sessions there
// until the first successful IndexedDB write for each key.
function openSession() {
  return new Promise((resolve,reject)=>{
    const request=indexedDB.open('pulsarSession',1);
    request.onupgradeneeded=()=>request.result.createObjectStore('state');
    request.onsuccess=()=>resolve(request.result);
    request.onerror=()=>reject(request.error);
  });
}
const db=typeof indexedDB==='undefined' ? null : await openSession().catch(()=>null);

// Keep audio in the same transaction as its controls, but avoid writing
// megabytes of identical PCM for every fader movement.
let lastAudio;
export async function recall(key) {
  if (db) {
    const value=await new Promise((resolve,reject)=>{
      const tx=db.transaction('state');
      const store=tx.objectStore('state');
      const request=store.get(key);
      const audio=key==='pulsarStudio' && store.get('pcm');
      tx.oncomplete=()=>{
        const state=request.result;
        if (audio && audio.result && state?.mod?.samples) {
          lastAudio=audio.result;
          state.mod.samples.forEach((s,i)=>{s.data=lastAudio[i];});
        }
        resolve(state);
      };
      tx.onabort=()=>reject(tx.error);
    });
    if (value!==undefined) return value;
  }
  try { return JSON.parse(localStorage.getItem(key)); } catch { return null; }
}

export async function remember(key,value) {
  if (!db) {
    localStorage.setItem(key,JSON.stringify(value));
    return;
  }
  await new Promise((resolve,reject)=>{
    const tx=db.transaction('state','readwrite');
    tx.oncomplete=()=>resolve();
    tx.onabort=()=>reject(tx.error);
    const store=tx.objectStore('state');
    if (key==='pulsarStudio' && value.mod?.samples) {
      const audio=value.mod.samples.map(s=>s.data);
      const samples=value.mod.samples.map(s=>({...s,data:''}));
      value={...value,mod:{...value.mod,samples}};
      if (audio.some((data,i)=>data!==lastAudio?.[i])) {
        store.put(audio,'pcm');
        lastAudio=audio;
        tx.onabort=()=>{ lastAudio=undefined; reject(tx.error); };
      }
    }
    store.put(value,key);
  });
  try { localStorage.removeItem(key); } catch { /* already migrated */ }
}
