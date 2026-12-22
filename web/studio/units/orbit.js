// Orbit-1: the SH-101-style monosynth. One oscillator (saw, pulse, sub and
// noise on sliders), a resonant filter, ADSR, an LFO and portamento, with a
// sequencer of up to 64 steps shown 16 at a time. Steps hold a note, an
// octave, an accent and a tie (the note runs into the next one). Played live
// from the computer keyboard when its panel has the keys, with the SH-101's
// arpeggiator (and Hold) and key transpose: keys then shift the pattern
// instead of playing.

import { UNIT, P, OB } from '../engine.js';
import { knob, fader, shell, NN, clamp, banked, restoreBanks, BANKS, playable, hasKeys, typing, merge, restoreSynth, num, noteStep } from '../ui.js';

const THEME = { pn: 'linear-gradient(180deg,#4a4d52,#3a3d41 35%,#2f3236)', tx: '#f2f2ee', sub: '#b9bcc0', led: '#ff5a3a', btn: '#2a2c30',
  key1: '#e2ddd0', key1b: '#c6c0b0', key2: '#3c7fc9', key2b: '#2d65a3', k1: '#a7abb0', k2: '#2a2c30', kp: '#ff5a3a' };

const MAX = 64, PAGE = 16;
// Arp settings, with the engine's values: mode 0 off, 1 up, 2 down, 3 up and down, 4 random.
const ARP = [
  ['mode', 'Arp', [['Off', 0], ['Up', 1], ['U&D', 3], ['Down', 2], ['Rnd', 4]]],
  ['rate', 'Rate', [['1/4', 0], ['1/8', 1], ['1/16', 2], ['1/32', 3]]],
  ['oct', 'Oct', [['1', 1], ['2', 2], ['3', 3]]],
];
const ARP_IDS = { mode: 'arp', rate: 'arpRate', oct: 'arpOct', hold: 'hold', tr: 'tr' };
const arpDefaults = () => ({ mode: 0, rate: 2, oct: 1, hold: 0, tr: 0 });
const rest = () => ({ n: 0, o: 0, a: false, s: false, g: false });

/** Sounds, all aimed at leads and melodies except the last two. */
const BASE = {
  range: 1, tune: 0, lfoRate: 0.45, lfoWave: 0, vib: 0.12, pw: 0.3, pwmSrc: 1, pulse: 0, saw: 0.8, sub: 0.3, subMode: 0, noise: 0,
  cut: 0.55, res: 0.35, env: 0.4, vcfLfo: 0, kbd: 0.5, A: 0.05, D: 0.45, S: 0.6, R: 0.3, vca: 0, porta: 0.25, portaMode: 2,
};
export const PATCHES = {
  'Classic lead': { ...BASE },
  'Square lead': { ...BASE, saw: 0, pulse: 0.9, pw: 0.25, pwmSrc: 0, sub: 0.2, cut: 0.6, res: 0.25, env: 0.3, vib: 0.16, lfoRate: 0.5 },
  'PWM lead': { ...BASE, saw: 0.3, pulse: 1, pw: 0.65, pwmSrc: 1, lfoRate: 0.35, cut: 0.65, res: 0.2, env: 0.25, A: 0.25, R: 0.45, vib: 0.08 },
  'Acid lead': { ...BASE, saw: 1, sub: 0, cut: 0.3, res: 0.75, env: 0.65, D: 0.3, S: 0.15, porta: 0.2, vib: 0 },
  'Sub bass': { ...BASE, range: 0, saw: 0.4, sub: 1, subMode: 1, cut: 0.35, res: 0.2, env: 0.3, D: 0.3, S: 0.5, vib: 0, porta: 0.1 },
  'Noise sweep': { ...BASE, saw: 0, sub: 0, noise: 1, cut: 0.2, res: 0.85, env: 0.9, A: 0, D: 0.7, S: 0, R: 0.5, lfoWave: 2, lfoRate: 0.7, vcfLfo: 0.35, vib: 0, kbd: 1 },
};

// Slider sections, after the original's panel: [title, faders [label, key], switches [key, labels]].
const SEC = [
  ['Mod', [['Rate', 'lfoRate']], ['lfoWave', ['Tri', 'Sq', 'Rand', 'Noise']]],
  ['VCO', [['Vib', 'vib'], ['PW', 'pw']], ['pwmSrc', ['Man', 'LFO', 'Env']]],
  ['Range', [], ['range', ["16'", "8'", "4'", "2'"]]],
  ['Source', [['Pulse', 'pulse'], ['Saw', 'saw'], ['Sub', 'sub'], ['Noise', 'noise']], ['subMode', ['−1 oct', '−2 oct', '−2 thin']]],
  ['VCF', [['Freq', 'cut'], ['Res', 'res'], ['Env', 'env'], ['Mod', 'vcfLfo'], ['Kybd', 'kbd']]],
  ['Env', [['A', 'A'], ['D', 'D'], ['S', 'S'], ['R', 'R']], ['vca', ['Env', 'Gate']]],
  ['Porta', [['Time', 'porta']], ['portaMode', ['Off', 'On', 'Auto']]],
];

export function orbitUnit(engine, save) {
  const id = UNIT.ob;
  const u = {
    key: 'ob', kind: 'mono', name: 'ORBIT-1', sub: 'SH-101-style monosynth · up to 64 steps', vol: 0.6, mute: false, sel: 0, cur: -1,
    maxLen: MAX, page: 0, follow: true, gate: 0.5, patch: 'Classic lead', p: { ...PATCHES['Classic lead'] },
    arp: arpDefaults(), keyTr: false,
  };
  banked(u, 'notes', () => ({ notes: Array.from({ length: MAX }, rest), len: 16 }));
  u.filled = (b) => u.banks[b].notes.some((st) => st.g);
  const pages = () => Math.ceil(u.len / PAGE);

  // ---- engine sync ----
  u.onLevel = () => engine.param(id, P.level, u.vol);
  u.onMute = () => engine.param(id, P.mute, u.mute ? 1 : 0);
  u.onLength = () => { engine.call('set_length', id, u.bank, u.len); u.sel = Math.min(u.sel, u.len - 1); u.page = Math.min(u.page, pages() - 1); u.renderSteps(); u.renderEd(); };
  u.onBank = () => { engine.call('select_bank', id, u.bank); u.sel = Math.min(u.sel, u.len - 1); u.page = Math.floor(u.sel / PAGE); };
  const sendStep = (i, b = u.bank) => { const s = u.banks[b].notes[i]; engine.call('set_orbit_step', b, i, s.n, s.o, s.a ? 1 : 0, s.s ? 1 : 0, s.g ? 1 : 0); };
  u.pushBank = (b) => { engine.call('set_length', id, b, u.banks[b].len); for (let i = 0; i < MAX; i++) sendStep(i, b); };
  const sendParam = (k) => engine.param(id, OB[k], u.p[k]);
  const sendArp = (k) => engine.param(id, OB[ARP_IDS[k]], u.arp[k]);
  const sendAll = () => { Object.keys(OB).forEach((k) => { if (k in u.p) sendParam(k); }); engine.param(id, OB.vol, 0.8); engine.param(id, P.gate, u.gate); };
  u.push = () => { u.onLevel(); u.onMute(); sendAll(); Object.keys(ARP_IDS).forEach(sendArp); for (let b = 0; b < BANKS; b++) u.pushBank(b); u.onBank(); };

  // Audition a note when stopped (a short key press).
  const play = (note, ms = 260) => {
    if (u.playing()) return;
    engine.call('orbit_key_on', note, 0.9);
    setTimeout(() => engine.call('orbit_key_off', note), ms);
  };
  const midi = (st) => 60 + 12 * st.o + st.n;

  // ---- panel ----
  const q = shell(u, THEME, save);
  q('body').innerHTML = `<div class="obg"><div>
      <p class="lab" data-r="sl"></p><div class="kb" data-r="kb"></div><div class="tog" data-r="tog"></div>
      <div class="tog obpg"><span class="lab">Page</span><span data-r="pages"></span><button class="sm" data-r="follow"></button></div>
      <div class="knobs" data-r="sk"></div>
      <div class="sec obarp" data-r="arp"></div>
      <p class="hint">With <b>⌨ Keys</b> on this panel (click it to take them), <kbd>A</kbd>–<kbd>K</kbd> play Orbit-1 live and <kbd>Z</kbd> / <kbd>X</kbd> shift octave (<span data-r="oct">0</span>). With the arp on, held keys are arpeggiated in time; with <b>Key transpose</b> on, keys shift the pattern from C instead of playing.</p>
    </div><div>
      <p class="lab">Patch</p><div class="tog" data-r="patches" style="margin:0 0 10px"></div>
      <div class="secs" data-r="secs"></div>
    </div></div>
    <div class="steps" data-r="steps"></div>`;

  u.renderSteps = () => {
    const first = u.page * PAGE;
    q('steps').innerHTML = u.notes.slice(first, first + PAGE).map((st, k) => {
      const i = first + k;
      const lab = st.g ? NN[st.n] + (st.o > 0 ? ' up' : st.o < 0 ? ' down' : '') + (st.a ? ' accent' : '') + (st.s ? ' tie' : '') : 'rest';
      return `<button class="st${st.g ? ' on' : ' rest'}${st.g && st.s ? ' sl' : ''}${i === u.sel ? ' sel' : ''}${i >= u.len ? ' off' : ''}" data-i="${i}" aria-label="Step ${i + 1}: ${lab}">` +
        `<em><span>${st.o > 0 ? '▲' : st.o < 0 ? '▼' : ''}</span><span>${st.a ? 'A' : ''}</span></em><i></i><b>${st.g ? NN[st.n] : '·'}</b><span>${i + 1}</span></button>`;
    }).join('');
    q('pages').innerHTML = Array.from({ length: 4 }, (_, p) =>
      `<button class="sm" data-p="${p}" aria-pressed="${p === u.page}" ${p < pages() ? '' : 'disabled'} aria-label="Steps ${p * PAGE + 1} to ${p * PAGE + PAGE}">${p * PAGE + 1}–${p * PAGE + PAGE}</button>`).join('');
    q('follow').textContent = 'Follow: ' + (u.follow ? 'on' : 'off');
    q('follow').setAttribute('aria-pressed', u.follow);
    u.cur = -2;
  };
  u.renderEd = () => {
    const st = u.notes[u.sel];
    q('sl').textContent = `Step ${u.sel + 1} of ${u.len} · tap a key to set its note`;
    const W = [0, 2, 4, 5, 7, 9, 11, 12], B = [[1, 0], [3, 1], [6, 3], [8, 4], [10, 5]];
    q('kb').innerHTML = W.map((n) => `<button class="w${st.g && st.n === n ? ' cur' : ''}" data-n="${n}" aria-label="${NN[n]}${n === 12 ? ' high' : ''}">${NN[n]}</button>`).join('') +
      B.map(([n, w]) => `<button class="b${st.g && st.n === n ? ' cur' : ''}" data-n="${n}" style="left:calc(${(w + 1) / 8 * 100}% - 4.25%)" aria-label="${NN[n]}"></button>`).join('');
    const T = [['g', 'Rest', !st.g], ['dn', 'Oct down', st.o < 0], ['up', 'Oct up', st.o > 0], ['a', 'Accent', st.a], ['s', 'Tie', st.s]];
    q('tog').innerHTML = T.map(([k, l, on]) => `<button class="sm" data-t="${k}" aria-pressed="${on}">${l}</button>`).join('') +
      `<button class="sm" data-t="prev" aria-label="Previous step">‹</button><button class="sm" data-t="next" aria-label="Next step">›</button>`;
  };
  u.renderSynth = () => {
    const p = u.p;
    q('patches').innerHTML = Object.keys(PATCHES).map((n) => `<button class="sm" data-p="${n}" aria-pressed="${n === u.patch}">${n}</button>`).join('');
    const kh = q('sk'); kh.innerHTML = '';
    knob(kh, 'Gate', () => u.gate, (v) => { u.gate = v; engine.param(id, P.gate, v); }, (v) => Math.round(v * 100) + '%', 0.05, 1, save);
    knob(kh, 'Tune', () => p.tune, (v) => { p.tune = Math.round(v); sendParam('tune'); }, (v) => (v > 0 ? '+' : '') + Math.round(v), -12, 12, save);
    const h = q('secs'); h.innerHTML = '';
    SEC.forEach(([name, fs, sw]) => {
      const d = document.createElement('div');
      d.className = 'sec';
      d.innerHTML = `<h3>${name}</h3><div class="row"></div>`;
      const r = d.lastChild;
      fs.forEach(([l, k]) => fader(r, l, () => p[k], (v) => { p[k] = v; sendParam(k); }, (v) => Math.round(v * 10), save));
      if (sw) {
        const [k, labels] = sw;
        const s = document.createElement('div');
        s.className = 'sw';
        s.innerHTML = labels.map((t, i) => `<button class="sm" data-sw="${k}" data-v="${i}" aria-pressed="${p[k] === i}">${t}</button>`).join('');
        r.appendChild(s);
      }
      h.appendChild(d);
    });
  };
  u.renderArp = () => {
    const a = u.arp, tr = (a.tr > 0 ? '+' : '') + a.tr;
    q('arp').innerHTML = '<h3>Arp &amp; transpose</h3>' + ARP.map(([k, lab, opts]) => `<div class="tog"><span class="lab">${lab}</span>` +
      opts.map(([t, v]) => `<button class="sm" data-a="${k}" data-v="${v}" aria-pressed="${a[k] === v}">${t}</button>`).join('') + '</div>').join('') +
      `<div class="tog"><button class="sm" data-a="hold" aria-pressed="${!!a.hold}">Hold</button>` +
      `<button class="sm" data-a="keytr" aria-pressed="${u.keyTr}">Key transpose</button></div>` +
      `<div class="tog"><span class="lab">Transpose</span><button class="sm" data-a="trdn" aria-label="Transpose down">−</button>` +
      `<b class="obtr" aria-live="polite">${tr}</b><button class="sm" data-a="trup" aria-label="Transpose up">+</button>` +
      `<button class="sm" data-a="tr0" ${a.tr ? '' : 'disabled'} aria-label="No transpose">0</button></div>`;
  };
  const setArp = (k, v) => { u.arp[k] = v; sendArp(k); save(); u.renderArp(); };
  const setTr = (v) => setArp('tr', clamp(Math.round(v), -24, 24));
  u.render = () => { u.renderSteps(); u.renderEd(); u.renderSynth(); u.renderArp(); u.drawMute(); u.drawLen(); u.drawBanks(); };
  u.show = (n) => {
    const s = n < 0 || u.playBank !== u.bank ? -1 : n % u.len;
    if (s === u.cur) return;
    u.cur = s;
    if (s >= 0 && u.follow && Math.floor(s / PAGE) !== u.page) { u.page = Math.floor(s / PAGE); u.renderSteps(); u.cur = s; }
    q('steps').querySelectorAll('.now').forEach((e) => e.classList.remove('now'));
    if (s >= 0 && Math.floor(s / PAGE) === u.page) q('steps').children[s % PAGE]?.classList.add('now');
  };

  const select = (i) => { u.sel = (i + u.len) % u.len; u.page = Math.floor(u.sel / PAGE); };
  q('steps').addEventListener('click', (e) => {
    const b = e.target.closest('.st');
    if (!b) return;
    select(+b.dataset.i);
    u.renderSteps(); u.renderEd();
    const st = u.notes[u.sel];
    if (st.g) play(midi(st));
  });
  q('pages').addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b || b.disabled) return;
    u.page = +b.dataset.p;
    u.follow = false;
    u.renderSteps();
  });
  q('follow').addEventListener('click', () => { u.follow = !u.follow; u.renderSteps(); });
  q('kb').addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    const st = u.notes[u.sel];
    st.n = +b.dataset.n; st.g = true;
    sendStep(u.sel); save(); play(midi(st));
    select(u.sel + 1);
    u.renderSteps(); u.renderEd(); u.drawBanks();
  });
  q('tog').addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    const st = u.notes[u.sel], t = b.dataset.t;
    if (t === 'g') st.g = !st.g;
    if (t === 'dn') { st.o = st.o < 0 ? 0 : -1; st.g = true; }
    if (t === 'up') { st.o = st.o > 0 ? 0 : 1; st.g = true; }
    if (t === 'a') st.a = !st.a;
    if (t === 's') st.s = !st.s;
    if (t === 'prev') select(u.sel - 1);
    if (t === 'next') select(u.sel + 1);
    if (['g', 'dn', 'up', 'a', 's'].includes(t)) { sendStep(u.sel); if ((t === 'dn' || t === 'up') && st.g) play(midi(st)); }
    save(); u.renderSteps(); u.renderEd(); u.drawBanks();
  });
  q('patches').addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    u.patch = b.dataset.p;
    Object.assign(u.p, PATCHES[u.patch]);
    sendAll(); save(); u.renderSynth(); play(60, 500);
  });
  q('arp').addEventListener('click', (e) => {
    const b = e.target.closest('[data-a]');
    if (!b || b.disabled) return;
    const k = b.dataset.a;
    if (k === 'hold') setArp('hold', u.arp.hold ? 0 : 1);
    else if (k === 'trdn') setTr(u.arp.tr - 1);
    else if (k === 'trup') setTr(u.arp.tr + 1);
    else if (k === 'tr0') setTr(0);
    else if (k === 'keytr') { u.keyTr = !u.keyTr; u.releaseKeys(); save(); u.renderArp(); }
    else { setArp(k, +b.dataset.v); }
  });
  q('secs').addEventListener('click', (e) => {
    const b = e.target.closest('[data-sw]');
    if (!b) return;
    u.p[b.dataset.sw] = +b.dataset.v;
    sendParam(b.dataset.sw); save(); u.renderSynth();
  });

  // ---- live keys (when this panel has them) ----
  const KEYS = 'awsedftgyhujk', held = {};
  let oct = 0;
  document.addEventListener('keydown', (e) => {
    if (e.metaKey || e.ctrlKey || e.altKey || e.repeat || !hasKeys(u) || typing(e)) return;
    const k = e.key.toLowerCase();
    if (k === 'z' || k === 'x') { oct = clamp(oct + (k === 'x' ? 1 : -1), -2, 2); q('oct').textContent = (oct > 0 ? '+' : '') + oct; return; }
    const i = KEYS.indexOf(k);
    if (i < 0 || held[k] != null) return;
    e.preventDefault();
    if (u.keyTr) { setTr(oct * 12 + i); return; } // C (the A key, octave 0) = no transpose
    held[k] = 60 + oct * 12 + i;
    engine.call('orbit_key_on', held[k], 0.85);
  });
  const up = (k) => { if (held[k] != null) { engine.call('orbit_key_off', held[k]); delete held[k]; } };
  document.addEventListener('keyup', (e) => up(e.key.toLowerCase()));
  window.addEventListener('blur', () => Object.keys(held).forEach(up));
  u.releaseKeys = () => Object.keys(held).forEach(up);
  playable(u);

  // ---- state ----
  u.onClear = () => { u.notes.forEach((st, i) => { Object.assign(st, rest()); sendStep(i); }); u.renderSteps(); u.renderEd(); u.drawBanks(); };
  /** Load a line like "C Ca^ - D#t ..." (a = accent, t = tie, ^/v = octave, - = rest). */
  u.load = (str) => {
    u.notes.forEach((st) => Object.assign(st, rest()));
    const toks = (str || '').trim().split(/\s+/).filter(Boolean);
    toks.forEach((tk, i) => {
      const m = /^([A-G]#?)([\^v]?)(a?)(t?)$/.exec(tk);
      if (m && i < MAX) Object.assign(u.notes[i], { n: NN.indexOf(m[1]), o: m[2] === '^' ? 1 : m[2] === 'v' ? -1 : 0, a: !!m[3], s: !!m[4], g: true });
    });
    u.len = clamp(toks.length || 16, 1, MAX);
  };
  u.state = () => ({ banks: u.banks, bank: u.bank, p: u.p, patch: u.patch, gate: u.gate, vol: u.vol, mute: u.mute, arp: u.arp, keyTr: u.keyTr });
  u.restore = (s) => {
    restoreBanks(u, s, 'notes', (b, notes) => {
      if (Array.isArray(notes)) b.notes = Array.from({ length: MAX }, (_, i) => noteStep(notes[i]));
    });
    restoreSynth(u.p, s.p, { range: 3, lfoWave: 3, pwmSrc: 2, subMode: 2, portaMode: 2, vca: 1 });
    if (Object.hasOwn(PATCHES, s.patch)) u.patch = s.patch;
    u.gate = num(s.gate, u.gate, 0.05, 1);
    u.vol = num(s.vol, u.vol, 0, 1); u.mute = !!s.mute;
    const a = merge(arpDefaults(), s.arp);
    u.arp = { mode: [0, 1, 2, 3, 4].includes(a.mode) ? a.mode : 0, rate: clamp(a.rate | 0, 0, 3), oct: clamp(a.oct | 0, 1, 3), hold: a.hold ? 1 : 0, tr: clamp(a.tr | 0, -24, 24) };
    u.keyTr = !!s.keyTr;
    u.page = Math.floor(Math.min(u.sel, u.len - 1) / PAGE);
  };
  u.playing = () => false; // replaced by the app
  return u;
}
