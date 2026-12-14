// Pulsar Studio rack: wires the units to the engine, runs the transport UI,
// autosaves state and hands whole-studio snapshots to the song document.

import { Engine, UNIT, P } from './engine.js';
import { knob, pct } from './ui.js';
import { drumUnit } from './units/drums.js';
import { bassUnit } from './units/bass.js';
import { novaUnit } from './units/nova.js';
import { modularUnit } from './units/modular.js';
import { orbitUnit } from './units/orbit.js';
import { SONGS } from './songs.js';
import { createMixer } from './mixer.js';
import { createSong } from './song.js';
import { createDoc } from './doc.js';
import { createExport } from './export.js';
import { createTake } from './take.js';

const $ = (id) => document.getElementById(id);
const STORE = 'pulsarStudio';

const engine = new Engine();
let tempo = 120, swing = 0, mvol = 0.85, playing = false;

let saveTimer = 0;
function store() {
  try {
    const o = { v: 2, tempo, swing, mvol, mix: mixer.state(), song: song.state(), take: take ? take.state() : null };
    units.forEach((u) => (o[u.key] = u.state()));
    localStorage.setItem(STORE, JSON.stringify(o));
  } catch (e) { console.warn('Autosave failed:', e); }
}
const save = () => {
  clearTimeout(saveTimer);
  saveTimer = setTimeout(() => { saveTimer = 0; store(); if (doc) doc.changed(); }, 250);
};
/** Autosave now, rather than in 250 ms (before quitting). */
const flush = () => { clearTimeout(saveTimer); saveTimer = 0; store(); };

const units = [drumUnit('p16', engine, save), drumUnit('v9', engine, save), bassUnit(engine, save), novaUnit(engine, save), orbitUnit(engine, save), modularUnit(engine, save)];
units.forEach((u) => (u.playing = () => playing));

// Master level is shared by the transport knob and the mixer's master fader.
let updMasterKnob = null;
const master = {
  get: () => mvol,
  set: (v) => { mvol = v; engine.param(UNIT.global, P.master, mvol); updMasterKnob && updMasterKnob(); master.updFader && master.updFader(); },
};
// The mixer has one strip per engine strip: the units, then Modular 2.
const mixer = createMixer(engine, [...units, units[5].second], master, save);
const song = createSong(engine, units, save);
let doc = null;
// Made below, once pushAll exists; save() and snapshot() check for it.
let take = null;

// ---- whole-studio state, for song files ----
const clone = (o) => JSON.parse(JSON.stringify(o));
const snapshot = () => clone({
  tempo, swing, master: mvol,
  units: Object.fromEntries(units.map((u) => [u.key, u.state()])),
  mixer: mixer.state(),
  song: song.state(),
  take: take ? take.state() : null,
});
// Captured before anything is restored: what New starts from.
const DEFAULTS = snapshot();
/** Replace everything with `s`; parts it lacks go back to their defaults. */
function applyState(s) {
  tempo = s.tempo ?? DEFAULTS.tempo; swing = s.swing ?? DEFAULTS.swing; mvol = s.master ?? DEFAULTS.master;
  units.forEach((u) => { u.restore(clone(DEFAULTS.units[u.key])); if (s.units && s.units[u.key]) u.restore(clone(s.units[u.key])); });
  mixer.restore(clone(DEFAULTS.mixer)); if (s.mixer) mixer.restore(clone(s.mixer));
  song.restore(clone(DEFAULTS.song)); if (s.song) song.restore(clone(s.song));
  take.restore(s.take ? clone(s.take) : null);
  pushAll(); renderAll();
  if (!$('song').hidden) song.render();
  save();
}

// ---- views ----
function showView(v) {
  if (!['rack', 'mixer', 'song', 'modular'].includes(v)) v = 'rack';
  $('rack').hidden = v !== 'rack';
  $('mixer').hidden = v !== 'mixer';
  $('modular').hidden = v !== 'modular';
  $('song').hidden = v !== 'song';
  document.querySelectorAll('.tabs [role=tab]').forEach((b) => b.setAttribute('aria-selected', b.dataset.v === v));
  if (v === 'mixer') mixer.sync();
  if (v === 'song') song.render();
  try { sessionStorage.setItem('pulsarView', v); } catch (e) { /* fine */ }
}
document.querySelector('.tabs').addEventListener('click', (e) => { const b = e.target.closest('[role=tab]'); if (b) showView(b.dataset.v); });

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
engine.onStep = (m) => pending.push({ ...m, at: m.at + engine.latency() });
function frame() {
  const now = engine.now();
  while (pending.length && pending[0].at <= now) {
    const m = pending.shift(), n = m.n;
    // Playing banks: four bits per unit in rack order, 15 = none.
    units.forEach((u, i) => { const b = (m.pb >>> (4 * i)) & 15; u.setPlayBank(n < 0 || b === 15 ? null : b); });
    units.forEach((u) => u.show(n));
    song.show(m);
    if (n >= 0 && Math.round(m.bpm) !== tempo) $('lcd').textContent = Math.round(m.bpm);
    [...$('beat').children].forEach((b, i) => b.classList.toggle('on', n >= 0 && i === ((n % 16) >> 2)));
  }
  if (take) take.tick();
  requestAnimationFrame(frame);
}
requestAnimationFrame(frame);

async function start() {
  await engine.resume();
  take.beforeStart();
  engine.call('start');
  take.afterStart();
  playing = true;
  $('start').textContent = 'Stop';
  $('start').setAttribute('aria-pressed', 'true');
}
function stop() {
  engine.call('stop');
  take.afterStop();
  playing = false;
  pending.length = 0;
  units.forEach((u) => { u.setPlayBank(null); u.show(-1); });
  song.show({ n: -1 });
  // A section may have changed the tempo: go back to the panel's.
  engine.param(UNIT.global, P.tempo, tempo);
  $('lcd').textContent = tempo;
  [...$('beat').children].forEach((b) => b.classList.remove('on'));
  $('start').textContent = 'Start';
  $('start').setAttribute('aria-pressed', 'false');
}
const togglePlay = () => { if (engine.ready) (playing ? stop() : start()); };
$('start').addEventListener('click', togglePlay);
document.addEventListener('keydown', (e) => {
  if (e.code === 'Space' && e.target === document.body && engine.ready) { e.preventDefault(); playing ? stop() : start(); }
});
document.addEventListener('visibilitychange', () => { if (document.hidden && playing) stop(); });

// ---- grooves ----
function loadSong(name) {
  const s = SONGS[name];
  tempo = s.tempo; swing = s.swing;
  // Into the bank each box is showing, so grooves can fill banks for a song.
  units[0].load(s.p16); units[1].load(s.v9); units[2].load(s.sq); units[3].load(s.nv);
  if (s.sqLen) units[2].len = s.sqLen;
  if (s.nvLen) units[3].len = s.nvLen;
  units.forEach((u) => (u.mute = false));
  pushAll(); renderAll(); save();
}
$('songs').insertAdjacentHTML('beforeend', Object.keys(SONGS).map((n) => `<button class="chip" data-s="${n}">${n}</button>`).join(''));
$('songs').addEventListener('click', (e) => { const b = e.target.closest('button'); if (b) loadSong(b.dataset.s); });

// ---- state ----
const pushAll = () => { sendGlobal(); units.forEach((u) => u.push()); mixer.push(); song.push(); };
take = createTake({
  engine,
  initial: () => engine.capture(pushAll),
  restore: () => pushAll(),
  tempo: () => tempo,
  save,
});
const renderAll = () => { masterKnobs(); units.forEach((u) => u.render()); mixer.render(); };

let saved = null;
try { saved = JSON.parse(localStorage.getItem(STORE) || 'null'); } catch (e) { saved = null; }
if (saved) {
  tempo = saved.tempo || 120; swing = saved.swing || 0; mvol = saved.mvol ?? 0.85;
  units.forEach((u) => saved[u.key] && u.restore(saved[u.key]));
  mixer.restore(saved.mix);
  take.restore(saved.take);
  song.restore(saved.song);
  pushAll(); renderAll();
} else {
  loadSong('Acid house');
}

// ---- song document (File menu in the app, buttons in a browser) ----
const exporter = createExport({
  calls: () => { const t = take.forExport(); const c = engine.capture(pushAll); return t ? [...c, ...t.initial] : c; },
  take: () => { const t = take.forExport(); return t ? t.events : []; },
  songInfo: () => {
    const st = song.state();
    return { mode: st.mode, bars: st.order.reduce((t, i) => t + (st.sections[i] ? st.sections[i].bars : 0), 0), tempo };
  },
  docName: () => (doc ? doc.name() : 'Untitled'),
});
doc = createDoc({
  snapshot, apply: applyState, defaults: () => clone(DEFAULTS),
  stop: () => { if (playing) stop(); }, togglePlay, showView,
  exportAudio: () => exporter.open(),
  flush,
});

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

// For debugging and tests in the browser console.
window.pulsar = { engine, snapshot };
