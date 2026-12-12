// Pulsar Studio rack: wires the units to the engine, runs the transport UI
// and keeps state in this browser.

import { Engine, UNIT, P } from './engine.js';
import { knob, pct } from './ui.js';
import { drumUnit } from './units/drums.js';
import { bassUnit } from './units/bass.js';
import { novaUnit } from './units/nova.js';
import { SONGS } from './songs.js';
import { createMixer } from './mixer.js';

const $ = (id) => document.getElementById(id);
const STORE = 'pulsarStudio';

const engine = new Engine();
let tempo = 120, swing = 0, mvol = 0.85, playing = false;

let saveTimer = 0;
const save = () => {
  clearTimeout(saveTimer);
  saveTimer = setTimeout(() => {
    try {
      const o = { tempo, swing, mvol, mix: mixer.state() };
      units.forEach((u) => (o[u.key] = u.state()));
      localStorage.setItem(STORE, JSON.stringify(o));
    } catch (e) { /* storage unavailable: the rack still works */ }
  }, 250);
};

const units = [drumUnit('p16', engine, save), drumUnit('v9', engine, save), bassUnit(engine, save), novaUnit(engine, save)];
units.forEach((u) => (u.playing = () => playing));

// Master level is shared by the transport knob and the mixer's master fader.
let updMasterKnob = null;
const master = {
  get: () => mvol,
  set: (v) => { mvol = v; engine.param(UNIT.global, P.master, mvol); updMasterKnob && updMasterKnob(); master.updFader && master.updFader(); },
};
const mixer = createMixer(engine, units, master, save);

// ---- views ----
function showView(v) {
  const mix = v === 'mixer';
  $('rack').hidden = mix;
  $('mixer').hidden = !mix;
  document.querySelectorAll('.tabs button').forEach((b) => b.setAttribute('aria-selected', b.dataset.v === v));
  if (mix) mixer.sync();
  try { sessionStorage.setItem('pulsarView', v); } catch (e) { /* fine */ }
}
document.querySelector('.tabs').addEventListener('click', (e) => { const b = e.target.closest('button'); if (b) showView(b.dataset.v); });

// ---- transport ----
const sendGlobal = () => { engine.param(UNIT.global, P.tempo, tempo); engine.param(UNIT.global, P.swing, swing); engine.param(UNIT.global, P.master, mvol); };
function masterKnobs() {
  const m = $('master');
  m.innerHTML = '';
  knob(m, 'Tempo', () => tempo, (v) => { tempo = Math.round(v); $('lcd').textContent = tempo; engine.param(UNIT.global, P.tempo, tempo); }, (v) => Math.round(v), 60, 180, save);
  knob(m, 'Swing', () => swing, (v) => { swing = v; engine.param(UNIT.global, P.swing, swing); }, pct, 0, 0.6, save);
  updMasterKnob = knob(m, 'Master', () => mvol, (v) => { mvol = v; engine.param(UNIT.global, P.master, mvol); master.updFader && master.updFader(); }, pct, 0, 1, save);
  $('lcd').textContent = tempo;
}

// The worklet reports the step as it renders it; show it when it's heard.
const pending = [];
engine.onStep = (n, at) => pending.push({ n, at: at + engine.latency() });
function frame() {
  const now = engine.ctx ? engine.ctx.currentTime : 0;
  while (pending.length && pending[0].at <= now) {
    const { n } = pending.shift();
    units.forEach((u) => u.show(n));
    [...$('beat').children].forEach((b, i) => b.classList.toggle('on', n >= 0 && i === ((n % 16) >> 2)));
  }
  requestAnimationFrame(frame);
}
requestAnimationFrame(frame);

async function start() {
  await engine.resume();
  engine.call('start');
  playing = true;
  $('start').textContent = 'Stop';
  $('start').setAttribute('aria-pressed', 'true');
}
function stop() {
  engine.call('stop');
  playing = false;
  pending.length = 0;
  units.forEach((u) => u.show(-1));
  [...$('beat').children].forEach((b) => b.classList.remove('on'));
  $('start').textContent = 'Start';
  $('start').setAttribute('aria-pressed', 'false');
}
$('start').addEventListener('click', () => (playing ? stop() : start()));
document.addEventListener('keydown', (e) => {
  if (e.code === 'Space' && e.target === document.body && engine.ready) { e.preventDefault(); playing ? stop() : start(); }
});
document.addEventListener('visibilitychange', () => { if (document.hidden && playing) stop(); });

// ---- grooves ----
function loadSong(name) {
  const s = SONGS[name];
  tempo = s.tempo; swing = s.swing;
  units[0].load(s.p16); units[1].load(s.v9); units[2].load(s.sq); units[3].load(s.nv);
  if (s.sqLen) units[2].len = s.sqLen;
  if (s.nvLen) units[3].len = s.nvLen;
  units.forEach((u) => (u.mute = false));
  pushAll(); renderAll(); save();
}
$('songs').insertAdjacentHTML('beforeend', Object.keys(SONGS).map((n) => `<button class="chip" data-s="${n}">${n}</button>`).join(''));
$('songs').addEventListener('click', (e) => { const b = e.target.closest('button'); if (b) loadSong(b.dataset.s); });

// ---- state ----
const pushAll = () => { sendGlobal(); units.forEach((u) => u.push()); mixer.push(); };
const renderAll = () => { masterKnobs(); units.forEach((u) => u.render()); mixer.render(); };

let saved = null;
try { saved = JSON.parse(localStorage.getItem(STORE) || 'null'); } catch (e) { saved = null; }
if (saved) {
  tempo = saved.tempo || 120; swing = saved.swing || 0; mvol = saved.mvol ?? 0.85;
  units.forEach((u) => saved[u.key] && u.restore(saved[u.key]));
  mixer.restore(saved.mix);
  pushAll(); renderAll();
} else {
  loadSong('Acid house');
}

// ---- engine ----
engine.onStatus = (ok, text) => {
  $('eng-light').className = ok ? 'ok' : 'bad';
  $('eng-text').textContent = text;
  $('start').disabled = !ok;
};
engine.boot();
let startView = 'rack';
try { startView = sessionStorage.getItem('pulsarView') || 'rack'; } catch (e) { /* fine */ }
showView(startView);
