// Nova-6: the Juno-style chord synth. Chord sets, chord/hold/rest steps,
// arpeggiator, Juno-style slider panel and live play from the computer
// keyboard. The engine does the voices, chorus and sequencing.

import { UNIT, P, NV } from '../engine.js';
import { knob, fader, pct, shell, clamp, banked, restoreBanks, BANKS, playable, hasKeys, typing, restoreSynth, num } from '../ui.js';

const THEME = { pn: 'linear-gradient(180deg,#4a2540,#3a1c33 35%,#2c1527)', tx: '#f6ecf2', sub: '#d6b3c8', led: '#ff6fae', btn: '#24101f',
  key1: '#efe3ea', key1b: '#d6c3cf', key2: '#a85a86', key2b: '#874568', k1: '#9a8a94', k2: '#2a1a26', kp: '#ff6fae' };

export const SETS = {
  'Deep house': [['Cm9', [48, 55, 58, 62, 63]], ['Fm9', [53, 56, 60, 63, 67]], ['Abmaj7', [56, 60, 63, 67]], ['Gm7', [55, 58, 62, 65]],
    ['Ebmaj9', [51, 55, 58, 62, 65]], ['Bbsus2', [46, 58, 60, 65]], ['Dbmaj7', [49, 56, 60, 65]], ['Gsus4', [55, 60, 62, 67]]],
  'Detroit stabs': ['C', 'D#', 'F', 'G', 'G#', 'A#', 'D', 'A'].map((n, i) => [n + 'm11', [0, 7, 10, 14, 17].map((x) => x + [48, 51, 53, 55, 56, 58, 50, 45][i])]),
  'Garage organ': [['Fmaj7', [53, 57, 60, 64]], ['Em7', [52, 55, 59, 62]], ['Dm9', [50, 57, 60, 64, 65]], ['Cmaj9', [48, 52, 55, 59, 62]],
    ['Am9', [45, 52, 55, 59, 60]], ['G6', [55, 59, 62, 64]], ['Bbmaj7', [46, 57, 58, 62, 65]], ['E7#9', [52, 56, 62, 67]]],
  'Pop chords': [['C', [48, 55, 60, 64]], ['G', [43, 55, 59, 62]], ['Am', [45, 57, 60, 64]], ['F', [41, 57, 60, 65]],
    ['Dm', [50, 57, 62, 65]], ['Em', [52, 55, 59, 64]], ['Bb', [46, 58, 62, 65]], ['Gsus4', [43, 55, 60, 62]]],
};

export const PATCHES = {
  'House stab': { saw: 1, pulse: 0, pwm: 0, sub: 0.35, noise: 0, dcoLfo: 0, lfoRate: 0.5, lfoDelay: 0, hpf: 0.15, cut: 0.42, res: 0.25, env: 0.55, vcfLfo: 0, kbd: 0.5, vca: 'env', level: 0.8, A: 0, D: 0.3, S: 0, R: 0.18, chorus: 1 },
  'Soft pad': { saw: 1, pulse: 1, pwm: 0.5, sub: 0.2, noise: 0, dcoLfo: 0, lfoRate: 0.3, lfoDelay: 0.3, hpf: 0.1, cut: 0.36, res: 0.15, env: 0.2, vcfLfo: 0.05, kbd: 0.4, vca: 'env', level: 0.7, A: 0.55, D: 0.5, S: 0.8, R: 0.6, chorus: 2 },
  'PWM strings': { saw: 0, pulse: 1, pwm: 0.75, sub: 0, noise: 0, dcoLfo: 0.03, lfoRate: 0.35, lfoDelay: 0.4, hpf: 0.25, cut: 0.6, res: 0.1, env: 0.15, vcfLfo: 0, kbd: 0.6, vca: 'env', level: 0.75, A: 0.35, D: 0.4, S: 0.9, R: 0.45, chorus: 2 },
  'Brass': { saw: 1, pulse: 0, pwm: 0, sub: 0.3, noise: 0, dcoLfo: 0, lfoRate: 0.5, lfoDelay: 0.5, hpf: 0.1, cut: 0.24, res: 0.2, env: 0.7, vcfLfo: 0, kbd: 0.5, vca: 'env', level: 0.8, A: 0.12, D: 0.45, S: 0.55, R: 0.25, chorus: 1 },
  'Hoover-ish': { saw: 1, pulse: 1, pwm: 0.9, sub: 0.6, noise: 0, dcoLfo: 0.12, lfoRate: 0.6, lfoDelay: 0.2, hpf: 0, cut: 0.7, res: 0.3, env: 0.2, vcfLfo: 0, kbd: 0.3, vca: 'env', level: 0.7, A: 0.08, D: 0.4, S: 1, R: 0.4, chorus: 3 },
  'Organ': { saw: 0, pulse: 1, pwm: 0, sub: 0.7, noise: 0, dcoLfo: 0, lfoRate: 0.5, lfoDelay: 0, hpf: 0.2, cut: 0.55, res: 0, env: 0, vcfLfo: 0, kbd: 0.5, vca: 'gate', level: 0.7, A: 0, D: 0.3, S: 1, R: 0.1, chorus: 3 },
};

const ARP = ['up', 'down', 'up-down', 'random'];
const SEC = [['LFO', [['Rate', 'lfoRate'], ['Delay', 'lfoDelay']]], ['DCO', [['LFO', 'dcoLfo'], ['PWM', 'pwm'], ['Sub', 'sub'], ['Noise', 'noise']], [['saw', 'Saw'], ['pulse', 'Pulse']]],
  ['HPF', [['Freq', 'hpf']]], ['VCF', [['Freq', 'cut'], ['Res', 'res'], ['Env', 'env'], ['LFO', 'vcfLfo'], ['Kybd', 'kbd']]], ['VCA', [['Level', 'level']], [['vca', 'Env']]],
  ['ENV', [['A', 'A'], ['D', 'D'], ['S', 'S'], ['R', 'R']]], ['Chorus', [], [['ch', '']]]];

export function novaUnit(engine, save) {
  const id = UNIT.nv;
  const u = {
    key: 'nv', kind: 'chords', name: 'NOVA-6', sub: 'Juno-style chord synth · 6 voices', vol: 0.6, mute: false, sel: 0, cur: -1,
    set: 'Deep house', mode: 'chord', arp: 'up', gate: 0.5, patch: 'House stab', p: { ...PATCHES['House stab'] },
  };
  banked(u, 'steps', () => ({ steps: Array(16).fill(-1), len: 16 }));
  u.filled = (b) => u.banks[b].steps.some((c) => c >= 0);
  const chords = () => SETS[u.set] || SETS['Deep house'];
  const active = () => {
    const a = []; let prev = -1;
    for (let k = 0; k < u.len * 2; k++) { const s = k % u.len, c = u.steps[s], x = c >= 0 ? c : c === -2 ? prev : -1; if (k >= u.len) a[s] = x; prev = x; }
    return a;
  };

  // ---- engine sync ----
  u.onLevel = () => engine.param(id, P.level, u.vol);
  u.onMute = () => engine.param(id, P.mute, u.mute ? 1 : 0);
  u.onLength = () => { engine.call('set_length', id, u.bank, u.len); u.renderSteps(); };
  u.onBank = () => { engine.call('select_bank', id, u.bank); u.sel = Math.min(u.sel, u.len - 1); };
  const sendStep = (i, b = u.bank) => {
    const c = u.banks[b].steps[i];
    if (c >= 0) { const n = chords()[c][1].slice(0, 6); const a = [...n, 0, 0, 0, 0, 0, 0].slice(0, 6); engine.call('set_chord_step', b, i, 2, n.length, ...a); }
    else engine.call('set_chord_step', b, i, c === -2 ? 1 : 0, 0, 0, 0, 0, 0, 0, 0);
  };
  u.pushBank = (b) => { engine.call('set_length', id, b, u.banks[b].len); for (let i = 0; i < 16; i++) sendStep(i, b); };
  const pushAllSteps = () => { for (let b = 0; b < BANKS; b++) for (let i = 0; i < 16; i++) sendStep(i, b); };
  const sendSeq = () => { engine.param(id, P.arp, u.mode === 'chord' ? 0 : ARP.indexOf(u.arp) + 1); engine.param(id, P.gate, u.gate); };
  const sendParam = (k) => {
    const p = u.p;
    if (k === 'vca') engine.param(id, NV.vca, p.vca === 'gate' ? 1 : 0);
    else engine.param(id, NV[k], p[k]);
  };
  const sendAllParams = () => Object.keys(NV).forEach(sendParam);
  u.push = () => { u.onLevel(); u.onMute(); sendSeq(); sendAllParams(); for (let b = 0; b < BANKS; b++) u.pushBank(b); u.onBank(); };
  const audChord = (i, len = 0.5) => {
    if (u.playing()) return;
    const notes = chords()[i][1];
    notes.forEach((n) => engine.call('chord_note_on', n, 0.8));
    setTimeout(() => notes.forEach((n) => engine.call('chord_note_off', n)), len * 1000);
  };

  // ---- panel ----
  const q = shell(u, THEME, save);
  q('body').innerHTML = `<div class="nvg"><div>
    <p class="lab">Chord set</p><div class="tog" data-r="sets" style="margin:0 0 10px"></div>
    <p class="lab" data-r="nl"></p><div class="pads" data-r="pads"></div><div class="tog" data-r="ntog"></div>
    <div class="tog" style="align-items:center"><button class="sm" data-r="mode"></button><button class="sm" data-r="arp"></button><div class="knobs" data-r="gk"></div></div>
    <p class="hint">Play live on a computer keyboard when this panel shows <b>⌨ Keys</b> (click it to take them): <kbd>A</kbd>–<kbd>K</kbd> are the notes, <kbd>Z</kbd> / <kbd>X</kbd> shift octave (<span data-r="oct">0</span>).</p>
   </div><div>
    <p class="lab">Patch</p><div class="tog" data-r="patches" style="margin:0 0 10px"></div>
    <div class="secs" data-r="secs"></div>
   </div></div><div class="steps" data-r="steps"></div>`;

  u.renderSteps = () => {
    const a = active(), ch = chords();
    q('steps').innerHTML = u.steps.map((c, i) => {
      const nx = u.steps[(i + 1) % u.len], held = i < u.len && a[i] >= 0 && nx === -2;
      const txt = c >= 0 ? ch[c][0] : c === -2 && a[i] >= 0 ? '—' : '·';
      return `<button class="st${a[i] >= 0 ? ' on' : ' rest'}${held ? ' sl' : ''}${i === u.sel ? ' sel' : ''}${i >= u.len ? ' off' : ''}" data-i="${i}" aria-label="Step ${i + 1}: ${c >= 0 ? ch[c][0] : c === -2 ? 'hold' : 'rest'}"><i></i><b>${txt}</b><span>${i + 1}</span></button>`;
    }).join('');
  };
  u.renderSeq = () => {
    const c = u.steps[u.sel], ch = chords();
    q('sets').innerHTML = Object.keys(SETS).map((n) => `<button class="sm" data-set="${n}" aria-pressed="${n === u.set}">${n}</button>`).join('');
    q('nl').textContent = `Step ${u.sel + 1} · tap a chord pad to place it`;
    q('pads').innerHTML = ch.map(([n], i) => `<button data-c="${i}" class="${c === i ? 'cur' : ''}"><small>${i + 1}</small>${n}</button>`).join('');
    q('ntog').innerHTML = `<button class="sm" data-t="rest" aria-pressed="${c === -1}">Rest</button><button class="sm" data-t="hold" aria-pressed="${c === -2}">Hold previous</button>` +
      `<button class="sm" data-t="prev" aria-label="Previous step">‹</button><button class="sm" data-t="next" aria-label="Next step">›</button>`;
    q('mode').textContent = 'Mode: ' + (u.mode === 'chord' ? 'chords' : 'arpeggio');
    q('arp').textContent = 'Arp: ' + u.arp;
    q('arp').disabled = u.mode === 'chord';
    q('arp').style.opacity = u.mode === 'chord' ? 0.5 : 1;
    const g = q('gk'); g.innerHTML = '';
    knob(g, 'Gate', () => u.gate, (v) => { u.gate = v; sendSeq(); }, pct, 0.05, 1, save);
  };
  u.renderSynth = () => {
    const p = u.p;
    q('patches').innerHTML = Object.keys(PATCHES).map((n) => `<button class="sm" data-p="${n}" aria-pressed="${n === u.patch}">${n}</button>`).join('');
    const h = q('secs'); h.innerHTML = '';
    SEC.forEach(([name, fs, sw]) => {
      const d = document.createElement('div');
      d.className = 'sec';
      d.innerHTML = `<h3>${name}</h3><div class="row"></div>`;
      const r = d.lastChild;
      fs.forEach(([l, k]) => fader(r, l, () => p[k], (v) => { p[k] = v; sendParam(k); }, (v) => Math.round(v * 10), save));
      if (sw) {
        const s = document.createElement('div');
        s.className = 'sw';
        s.innerHTML = sw.map(([k, l]) => k === 'vca' ? `<button class="sm" data-sw="vca">${p.vca === 'gate' ? 'Gate' : 'Env'}</button>`
          : k === 'ch' ? ['Off', 'I', 'II', 'I+II'].map((t, i) => `<button class="sm" data-sw="ch" data-v="${i}" aria-pressed="${p.chorus === i}">${t}</button>`).join('')
            : `<button class="sm" data-sw="${k}" aria-pressed="${!!p[k]}">${l}</button>`).join('');
        if (name === 'Chorus') s.style.cssText = 'display:grid;grid-template-columns:1fr 1fr;margin:0';
        r.appendChild(s);
      }
      h.appendChild(d);
    });
  };
  u.render = () => { u.renderSteps(); u.renderSeq(); u.renderSynth(); u.drawMute(); u.drawLen(); u.drawBanks(); };
  u.show = (n) => {
    const s = n < 0 || u.playBank !== u.bank ? -1 : n % u.len;
    if (s === u.cur) return;
    u.cur = s;
    q('steps').querySelectorAll('.now').forEach((e) => e.classList.remove('now'));
    if (s >= 0) q('steps').children[s]?.classList.add('now');
  };

  q('steps').addEventListener('click', (e) => { const b = e.target.closest('.st'); if (!b) return; u.sel = +b.dataset.i; u.renderSteps(); u.renderSeq(); if (u.steps[u.sel] >= 0) audChord(u.steps[u.sel]); });
  q('pads').addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    const i = +b.dataset.c;
    u.steps[u.sel] = i; sendStep(u.sel); audChord(i);
    u.sel = (u.sel + 1) % u.len; save(); u.renderSteps(); u.renderSeq(); u.drawBanks();
  });
  q('ntog').addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    const t = b.dataset.t;
    if (t === 'rest' || t === 'hold') { u.steps[u.sel] = t === 'rest' ? -1 : -2; sendStep(u.sel); }
    if (t === 'prev') u.sel = (u.sel + u.len - 1) % u.len;
    if (t === 'next' || t === 'rest' || t === 'hold') u.sel = (u.sel + 1) % u.len;
    save(); u.renderSteps(); u.renderSeq(); u.drawBanks();
  });
  q('sets').addEventListener('click', (e) => { const b = e.target.closest('button'); if (!b) return; u.set = b.dataset.set; pushAllSteps(); save(); u.renderSteps(); u.renderSeq(); });
  q('mode').addEventListener('click', () => { u.mode = u.mode === 'chord' ? 'arp' : 'chord'; sendSeq(); save(); u.renderSeq(); });
  q('arp').addEventListener('click', () => { u.arp = ARP[(ARP.indexOf(u.arp) + 1) % 4]; sendSeq(); save(); u.renderSeq(); });
  q('patches').addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    u.patch = b.dataset.p; Object.assign(u.p, PATCHES[u.patch]); sendAllParams(); save(); u.renderSynth(); audChord(0, 0.6);
  });
  q('secs').addEventListener('click', (e) => {
    const b = e.target.closest('[data-sw]');
    if (!b) return;
    const k = b.dataset.sw, p = u.p;
    if (k === 'vca') p.vca = p.vca === 'gate' ? 'env' : 'gate';
    else if (k === 'ch') p.chorus = +b.dataset.v;
    else p[k] = p[k] ? 0 : 1;
    if (!p.saw && !p.pulse) { p.saw = 1; sendParam('saw'); }
    sendParam(k === 'ch' ? 'chorus' : k); save(); u.renderSynth();
  });

  // ---- live keys ----
  const KEYS = 'awsedftgyhujk', held = {};
  let oct = 0;
  document.addEventListener('keydown', (e) => {
    if (e.metaKey || e.ctrlKey || e.altKey || e.repeat || !hasKeys(u) || typing(e)) return;
    const k = e.key.toLowerCase();
    if (k === 'z' || k === 'x') { oct = clamp(oct + (k === 'x' ? 1 : -1), -2, 2); q('oct').textContent = (oct > 0 ? '+' : '') + oct; return; }
    const i = KEYS.indexOf(k);
    if (i < 0 || held[k] != null) return;
    held[k] = 60 + oct * 12 + i;
    engine.call('chord_note_on', held[k], 0.8);
    e.preventDefault();
  });
  const up = (k) => { if (held[k] != null) { engine.call('chord_note_off', held[k]); delete held[k]; } };
  document.addEventListener('keyup', (e) => up(e.key.toLowerCase()));
  window.addEventListener('blur', () => Object.keys(held).forEach(up));
  u.releaseKeys = () => Object.keys(held).forEach(up);
  playable(u);

  u.onClear = () => { u.steps.fill(-1); u.steps.forEach((_, i) => sendStep(i)); u.renderSteps(); u.renderSeq(); u.drawBanks(); };
  const tok = (x) => (x === '-' ? -1 : x === '=' ? -2 : clamp((+x || 1) - 1, 0, 7));
  u.load = (o) => {
    u.steps.fill(-1);
    if (!o) return;
    u.set = o.set; u.patch = o.patch; Object.assign(u.p, PATCHES[o.patch]);
    u.mode = o.mode || 'chord'; u.arp = o.arp || 'up'; u.gate = o.gate ?? 0.5;
    o.steps.trim().split(/\s+/).slice(0, 16).forEach((x, i) => (u.steps[i] = tok(x)));
    u.len = 16;
  };
  u.state = () => ({ banks: u.banks, bank: u.bank, p: u.p, set: u.set, mode: u.mode, arp: u.arp, gate: u.gate, patch: u.patch, vol: u.vol, mute: u.mute });
  u.restore = (s) => {
    restoreBanks(u, s, 'steps', (b, steps) => { if (Array.isArray(steps) && steps.length === 16) b.steps = steps.map((x) => (Number.isInteger(x) ? clamp(x, -2, 7) : -1)); });
    restoreSynth(u.p, s.p, { chorus: 3, saw: 1, pulse: 1 });
    if (Object.hasOwn(SETS, s.set)) u.set = s.set;
    if (s.mode === 'chord' || s.mode === 'arp') u.mode = s.mode;
    if (ARP.includes(s.arp)) u.arp = s.arp;
    if (Object.hasOwn(PATCHES, s.patch)) u.patch = s.patch;
    u.gate = num(s.gate, u.gate, 0.05, 1); u.vol = num(s.vol, u.vol, 0, 1); u.mute = !!s.mute;
  };
  return u;
}
