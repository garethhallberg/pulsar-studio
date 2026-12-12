// Drum machine units: Pulsar-16 (808-style) and Vector-9 (909-style).
// Sound comes from the engine; this module is panel, patterns and state.

import { UNIT, P } from '../engine.js';
import { knob, pct, shell } from '../ui.js';

const mk = (id, n, lv = 0.7) => ({ id, n, lv, tu: 0.5, dc: 0.5 });

// Voice order must match the kit tables in crates/pulsar-dsp/src/kits.rs.
const KITS = {
  p16: {
    name: 'PULSAR-16', sub: '808-style analogue rhythm unit',
    voices: [mk('BD', 'Bass drum', 0.9), mk('SD', 'Snare'), mk('LT', 'Low tom'), mk('MT', 'Mid tom'), mk('HT', 'Hi tom'), mk('RS', 'Rimshot', 0.6),
      mk('CP', 'Clap'), mk('CB', 'Cowbell', 0.5), mk('CY', 'Cymbal', 0.45), mk('OH', 'Open hat', 0.45), mk('CH', 'Closed hat', 0.5), mk('AC', 'Accent', 0.6)],
    theme: { pn: 'linear-gradient(180deg,#333336,#2a2a2c 30%,#1d1d1f)', tx: '#efe6cf', sub: '#a49d8c', led: '#b8ff3a', btn: '#3a3a3d', key1: '#d9d4c7', key1b: '#bdb7a8', key2: '#8f8b83', key2b: '#76726b' },
  },
  v9: {
    name: 'VECTOR-9', sub: '909-style hybrid rhythm unit',
    voices: [mk('BD', 'Bass drum', 0.95), mk('SD', 'Snare'), mk('LT', 'Low tom'), mk('MT', 'Mid tom'), mk('HT', 'Hi tom'), mk('RS', 'Rimshot', 0.55),
      mk('CP', 'Clap'), mk('CH', 'Closed hat', 0.5), mk('OH', 'Open hat', 0.45), mk('CR', 'Crash', 0.4), mk('RD', 'Ride', 0.4), mk('AC', 'Accent', 0.6)],
    theme: { pn: 'linear-gradient(180deg,#56606b,#434c56 35%,#353c44)', tx: '#eef3f7', sub: '#b5c0ca', led: '#3cf2ff', btn: '#2e353c', key1: '#e9edf0', key1b: '#c9d0d6', key2: '#2a3036', key2b: '#1c2126', kt2: '#cfd8df', k1: '#7a8590', k2: '#20262c' },
  },
};

export function drumUnit(key, engine, save) {
  const def = KITS[key];
  const id = UNIT[key];
  const u = {
    key, name: def.name, sub: def.sub, voices: def.voices.map((v) => ({ ...v })),
    pat: {}, sel: def.voices[0].id, vol: 0.8, mute: false, len: 16, cur: -1,
  };
  u.voices.forEach((v) => (u.pat[v.id] = Array(16).fill(false)));
  const row = (vid) => u.voices.findIndex((v) => v.id === vid); // AC is row 11, the engine's accent row

  // ---- engine sync ----
  u.onLevel = () => engine.param(id, P.level, u.vol);
  u.onMute = () => engine.param(id, P.mute, u.mute ? 1 : 0);
  u.onLength = () => { engine.param(id, P.length, u.len); u.renderSteps(); u.renderMx(); };
  const sendVoice = (v) => {
    const i = row(v.id);
    if (v.id === 'AC') engine.param(id, P.accent, v.lv);
    else engine.call('set_drum_voice', id, i, v.lv, v.tu, v.dc);
  };
  const sendStep = (vid, i) => engine.call('set_drum_step', id, row(vid), i, u.pat[vid][i] ? 1 : 0);
  u.push = () => {
    u.onLevel(); u.onMute(); engine.param(id, P.length, u.len);
    u.voices.forEach((v) => { sendVoice(v); for (let i = 0; i < 16; i++) sendStep(v.id, i); });
  };
  const hit = (vid, acc) => { if (vid !== 'AC') { engine.resume(); engine.call('drum_trigger', id, row(vid), acc ? 1 : 0); } };

  // ---- panel ----
  const q = shell(u, def.theme, save);
  q('body').innerHTML = `<div class="mid"><div class="selw"><p class="lab">Instrument select · tap to hear it</p><div class="inst" data-r="inst"></div></div>
    <div class="mx" data-r="mx" aria-label="All instruments, 16 steps"></div><div><p class="lab" data-r="vl"></p><div class="knobs" data-r="vk"></div></div></div>
    <div class="steps dr" data-r="steps"></div>`;

  u.renderInst = () => {
    q('inst').innerHTML = u.voices.map((v) => `<button data-v="${v.id}" aria-pressed="${v.id === u.sel}">${v.id}<small>${v.n}</small></button>`).join('');
  };
  u.renderKnobs = () => {
    const h = q('vk'), v = u.voices.find((x) => x.id === u.sel);
    h.innerHTML = '';
    q('vl').textContent = v.n + ' controls';
    const set = (k) => (x) => { v[k] = x; sendVoice(v); };
    knob(h, 'Level', () => v.lv, set('lv'), pct, 0, 1, save);
    if (v.id !== 'AC') {
      knob(h, 'Tune', () => v.tu, set('tu'), (x) => { const s = Math.round((x * 2 - 1) * 7); return (s > 0 ? '+' : '') + s + ' st'; }, 0, 1, save);
      knob(h, v.id === 'SD' ? 'Snappy' : 'Decay', () => v.dc, set('dc'), pct, 0, 1, save);
    }
  };
  u.renderSteps = () => {
    q('steps').innerHTML = u.pat[u.sel].map((on, i) =>
      `<button class="st${on ? ' on' : ''}${i >= u.len ? ' off' : ''}" data-i="${i}" aria-pressed="${on}" aria-label="${u.sel} step ${i + 1}"><i></i><span>${i + 1}</span></button>`).join('');
  };
  u.renderMx = () => {
    q('mx').innerHTML = u.voices.map((v) => `<button class="rl" data-v="${v.id}" aria-pressed="${v.id === u.sel}" aria-label="${v.n}">${v.id}</button>` +
      u.pat[v.id].map((on, i) => `<button class="c${on ? ' on' : ''}${i >= u.len ? ' off' : ''}" data-v="${v.id}" data-i="${i}" aria-pressed="${on}" aria-label="${v.n} step ${i + 1}"></button>`).join('')).join('');
  };
  u.render = () => { u.renderInst(); u.renderKnobs(); u.renderSteps(); u.renderMx(); u.drawMute(); u.drawLen(); };

  u.show = (n) => {
    const s = n < 0 ? -1 : n % u.len;
    if (s === u.cur) return;
    u.cur = s;
    q('mx').querySelectorAll('.now').forEach((e) => e.classList.remove('now'));
    q('steps').querySelectorAll('.now').forEach((e) => e.classList.remove('now'));
    if (s < 0) { q('inst').querySelectorAll('.hit').forEach((b) => b.classList.remove('hit')); return; }
    q('mx').querySelectorAll(`.c[data-i="${s}"]`).forEach((c) => c.classList.add('now'));
    q('steps').children[s]?.classList.add('now');
    q('inst').querySelectorAll('button').forEach((b) => b.classList.toggle('hit', b.dataset.v !== 'AC' && u.pat[b.dataset.v][s]));
  };

  const toggle = (vid, i) => {
    const a = u.pat[vid];
    a[i] = !a[i];
    sendStep(vid, i);
    save();
    u.renderSteps(); u.renderMx();
    if (a[i]) hit(vid, u.pat.AC[i]);
  };
  const select = (vid) => { u.sel = vid; u.renderInst(); u.renderKnobs(); u.renderSteps(); u.renderMx(); hit(vid, false); };

  q('inst').addEventListener('click', (e) => { const b = e.target.closest('button'); if (b) select(b.dataset.v); });
  q('mx').addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    if (b.classList.contains('rl')) select(b.dataset.v);
    else toggle(b.dataset.v, +b.dataset.i);
  });
  q('steps').addEventListener('click', (e) => { const b = e.target.closest('.st'); if (b) toggle(u.sel, +b.dataset.i); });

  u.onClear = () => { u.voices.forEach((v) => u.pat[v.id].fill(false)); u.push(); u.renderSteps(); u.renderMx(); };
  u.load = (p) => {
    u.voices.forEach((v) => u.pat[v.id].fill(false));
    Object.entries(p || {}).forEach(([k, s]) => { if (u.pat[k]) u.pat[k] = s.replace(/\s/g, '').padEnd(16, '.').slice(0, 16).split('').map((c) => c === 'x'); });
    u.len = 16;
  };
  u.state = () => ({ pat: u.pat, vol: u.vol, mute: u.mute, len: u.len, v: u.voices.map(({ lv, tu, dc }) => ({ lv, tu, dc })) });
  u.restore = (s) => {
    Object.entries(s.pat || {}).forEach(([k, a]) => { if (u.pat[k] && Array.isArray(a) && a.length === 16) u.pat[k] = a.map(Boolean); });
    u.vol = s.vol ?? u.vol; u.mute = !!s.mute; u.len = Math.min(16, Math.max(1, s.len || 16));
    (s.v || []).forEach((o, i) => u.voices[i] && Object.assign(u.voices[i], o));
  };
  return u;
}
