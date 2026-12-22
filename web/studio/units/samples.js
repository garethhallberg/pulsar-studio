// Import only. The native engine owns playback, timing and loop transitions.
import { MOD } from '../engine.js';

const rate = 24000, minutes = 15, maxSeconds = minutes * 60, limit = maxSeconds * rate;
// The decoder reads the whole source, even when we keep only a short clip.
const sourceMiB = 128;
export function sampleSizeError(bytes) {
  return bytes > sourceMiB * 1024 * 1024 ? `Choose a file up to ${sourceMiB} MiB` : '';
}

export function readSample(raw) {
  const empty = {name:'', data:'', loop:false};
  if (!raw || typeof raw.data !== 'string' || !raw.data || raw.data.length > limit * 8 / 3) return empty;
  try {
    const bytes = atob(raw.data);
    if (!bytes.length || bytes.length % 2 || btoa(bytes) !== raw.data) return empty;
  } catch { return empty; }
  return {name:typeof raw.name === 'string' ? raw.name.slice(0,120) : 'Sample', data:raw.data, loop:raw.loop === true};
}

export function excerpt(buffer, start, frames) {
  const channels = Array.from({length:buffer.numberOfChannels}, (_,i)=>buffer.getChannelData(i));
  const n = Math.min(limit, frames, buffer.length-start);
  const bytes = new Uint8Array(n*2);
  for (let i=0;i<n;i++) {
    let sum=0;
    for (const channel of channels) sum+=channel[start+i];
    const value=Math.round(Math.max(-1,Math.min(1,sum/channels.length))*32767);
    bytes[2*i]=value;
    bytes[2*i+1]=value>>8;
  }
  let binary='';
  for (let p=0;p<bytes.length;p+=8192) binary+=String.fromCharCode(...bytes.subarray(p,p+8192));
  return btoa(binary);
}

function waveform(path, data) {
  const bytes=atob(data), n=bytes.length/2;
  draw(path,n,i=>{
    const v=bytes.charCodeAt(i*2) | bytes.charCodeAt(i*2+1)<<8;
    return Math.abs(v<<16>>16);
  });
  return n/rate;
}

function draw(path,n,amplitude) {
  let d='';
  for (let x=0;x<300 && n;x++) {
    let peak=0;
    const stride=Math.max(1,Math.floor(n/300000));
    for (let i=Math.floor(n*x/300);i<n*(x+1)/300;i+=stride) {
      peak=Math.max(peak,amplitude(i));
    }
    const h=Math.max(.5,peak/1638.4);
    d+='M'+x+' '+(21-h)+'v'+(2*h);
  }
  path.setAttribute('d',d);
}

export function samplePanel(row, slot, sample, {send,replace,save,playing,patched}) {
  row.parentElement.classList.add('sampler');
  row.innerHTML=`<div class="recording">
    <div class="clip-info"><span></span><time></time></div>
    <svg viewBox="0 0 300 42" preserveAspectRatio="none" aria-hidden="true"><path/></svg>
    <div class="clip-actions"><input type="file" accept="audio/*,.wav,.aif,.aiff,.m4a" hidden>
      <button class="sm">Load…</button><button class="sm">Clear</button>
      <button class="sm">▶ Hit</button><button class="sm">Cut</button><button class="sm">Loop</button></div>
    <div class="trim" hidden>
      <label>From <input type="number" min="0" step="0.01"> s</label>
      <label>Length <input type="number" min="0.01" max="${maxSeconds}" step="0.01"> s</label>
      <button class="sm">Use clip</button><button class="sm">Cancel</button>
    </div>
    <output role="status"></output></div>`;
  const q=s=>row.querySelector(s);
  const [load,clear,hit,cut,loop,apply,cancel]=row.querySelectorAll('button');
  const [file,start,length]=row.querySelectorAll('input');
  const status=q('output'), trim=q('.trim');
  let source=null, filename='', generation=0;
  const seconds=n=>n.toFixed(2)+' s';
  function show(name,data) {
    q('span').textContent=name || 'No sample';
    q('span').title=name;
    const duration=waveform(q('path'),data);
    q('time').textContent=duration ? seconds(duration) : '';
  }
  function refresh() {
    show(sample.name,sample.data);
    loop.setAttribute('aria-pressed',sample.loop);
    clear.disabled=hit.disabled=cut.disabled=loop.disabled=!sample.data;
    status.textContent=!sample.data ? `Load audio · up to ${minutes} min per clip` :
      !patched() ? 'Patch Out to an Output input' : 'Press Start, then Hit or use Trig';
  }
  function finish(value) {
    source=null;
    trim.hidden=true;
    q('.clip-actions').hidden=false;
    if (value) {
      sample=value;
      replace(sample);
    }
    refresh();
  }
  function selection() {
    const from=Math.max(0,Math.min(source.length-1,Math.round((+start.value||0)*rate)));
    const count=Math.min(source.length-from,limit,Math.max(1,Math.round((+length.value||0)*rate)));
    return {from,count};
  }
  function preview() {
    // Preview directly from the source. Encode only once, on Use clip.
    const {from,count}=selection();
    q('span').textContent=q('span').title=filename;
    q('time').textContent=seconds(count/rate);
    const channels=Array.from({length:source.numberOfChannels},(_,i)=>source.getChannelData(i));
    draw(q('path'),count,i=>{
      let sum=0;
      for (const c of channels) sum+=c[from+i];
      return Math.min(1,Math.abs(sum/channels.length))*32767;
    });
    status.textContent=`Source ${seconds(source.duration)} · up to ${minutes} min`;
  }
  load.onclick=()=>file.click();
  file.onchange=async()=>{
    const audio=file.files[0];
    file.value='';
    if (!audio) return;
    const error=sampleSizeError(audio.size);
    if (error) { status.textContent=error; return; }
    const request=++generation;
    status.textContent='Reading audio…';
    load.disabled=true;
    try {
      const decoder=new OfflineAudioContext(1,1,rate);
      const decoded=await decoder.decodeAudioData(await audio.arrayBuffer());
      if (request!==generation || !row.isConnected) return;
      if (!decoded.length || decoded.sampleRate!==rate) throw new Error();
      source=decoded;
      filename=audio.name.slice(0,120);
      start.value=0;
      start.max=Math.max(0,decoded.duration-.01);
      length.value=Math.min(maxSeconds,Math.ceil(decoded.duration*100)/100);
      q('.clip-actions').hidden=true;
      trim.hidden=false;
      preview();
    } catch {
      if (request===generation) status.textContent='Could not read audio. Try a WAV file.';
    } finally { load.disabled=false; }
  };
  start.oninput=length.oninput=preview;
  apply.onclick=()=>{
    if (!start.value || !length.value || +start.value<0 || +start.value>=source.duration || +length.value<=0 || +length.value>maxSeconds) {
      status.textContent=`Choose a start inside the file and up to ${minutes} min`; return;
    }
    const {from,count}=selection();
    finish({name:filename,data:excerpt(source,from,count),loop:sample.loop});
  };
  cancel.onclick=()=>finish(null);
  clear.onclick=()=>{generation++;finish(readSample(null));};
  hit.onclick=()=>{
    if (!playing()) { status.textContent='Press Start in the transport first'; return; }
    send(MOD.fire+slot,1);
    status.textContent=patched() ? 'Triggered' : 'Patch Out to an Output input';
  };
  cut.onclick=()=>{send(MOD.fire+slot,0);status.textContent='Cut · the next trigger plays again';};
  loop.onclick=()=>{
    sample.loop=!sample.loop;
    loop.setAttribute('aria-pressed',sample.loop);
    send(MOD.loop+slot,+sample.loop);
    status.textContent=sample.loop ? 'Loops from Start or a patched trigger' : 'Plays once per trigger';
    save();
  };
  refresh();
}
