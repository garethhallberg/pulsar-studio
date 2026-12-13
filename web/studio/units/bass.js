// Squelch-03: the 303-style bass line. Tap a step, then a key; toggles for
// rest, octave, accent and slide. Sound and sequencing run in the engine.

import { UNIT, P, SQ } from '../engine.js';
import { knob, pct, shell, NN, banked, restoreBanks, BANKS } from '../ui.js';

const THEME = { pn: 'linear-gradient(180deg,#24524f,#1b403e 35%,#143331)', tx: '#f4efe2', sub: '#a8c2bd', led: '#ffb21e', btn: '#123230',
  key1: '#e2ddd0', key1b: '#c6c0b0', key2: '#c9a46a', key2b: '#ae8a52', k1: '#9aa3a2', k2: '#2b3332', kp: '#ffb21e' };

const rest = () => ({ n: 0, o: 0, a: false, s: false, g: false });

export function bassUnit(engine, save) {
  const id = UNIT.sq;
  const u = {
    key: 'sq', kind: 'bass', name: 'SQUELCH-03', sub: '303-style acid bass line', vol: 0.7, mute: false, sel: 0, cur: -1,
    p: { wave: 'sawtooth', tune: 0, cut: 0.32, res: 0.7, env: 0.55, dec: 0.35, acc: 0.6, dist: 0.35 },
  };
  banked(u, 'notes', () => ({ notes: Array.from({ length: 16 }, rest), len: 16 }));
  u.filled = (b) => u.banks[b].notes.some((st) => st.g);

  // ---- engine sync ----
  u.onLevel = () => engine.param(id, P.level, u.vol);
  u.onMute = () => engine.param(id, P.mute, u.mute ? 1 : 0);
  u.onLength = () => { engine.call('set_length', id, u.bank, u.len); u.renderSteps(); };
  u.onBank = () => { engine.call('select_bank', id, u.bank); u.sel = Math.min(u.sel, u.len - 1); };
  const sendStep = (i, b = u.bank) => { const s = u.banks[b].notes[i]; engine.call('set_bass_step', b, i, s.n, s.o, s.a ? 1 : 0, s.s ? 1 : 0, s.g ? 1 : 0); };
  u.pushBank = (b) => { engine.call('set_length', id, b, u.banks[b].len); for (let i = 0; i < 16; i++) sendStep(i, b); };
  const sendParams = () => {
    const p = u.p;
    for (const k of ['cut', 'res', 'env', 'dec', 'acc', 'dist', 'tune']) engine.param(id, SQ[k], p[k]);
    engine.param(id, SQ.square, p.wave === 'square' ? 1 : 0);
    engine.param(id, SQ.vol, 0.8);
  };
  u.push = () => { u.onLevel(); u.onMute(); sendParams(); for (let b = 0; b < BANKS; b++) u.pushBank(b); u.onBank(); };
  const audition = (i) => {
    const s = u.notes[i];
    if (!s.g || u.playing()) return;
    engine.resume();
    engine.call('bass_audition', s.n, s.o, s.a ? 1 : 0);
  };

  // ---- panel ----
  const q = shell(u, THEME, save);
  q('body').innerHTML = `<div class="ed"><div><p class="lab" data-r="sl"></p><div class="kb" data-r="kb"></div><div class="tog" data-r="tog"></div></div>
    <div><p class="lab">Synth</p><div class="knobs" data-r="sk"></div><div class="tog"><button class="sm" data-r="wave"></button><button class="sm" data-r="rnd">Randomise line</button></div></div></div>
    <div class="steps" data-r="steps"></div>`;

  u.renderSteps = () => {
    q('steps').innerHTML = u.notes.map((st, i) => {
      const lab = st.g ? NN[st.n] + (st.o > 0 ? ' up' : st.o < 0 ? ' down' : '') + (st.a ? ' accent' : '') + (st.s ? ' slide' : '') : 'rest';
      return `<button class="st${st.g ? ' on' : ' rest'}${st.g && st.s ? ' sl' : ''}${i === u.sel ? ' sel' : ''}${i >= u.len ? ' off' : ''}" data-i="${i}" aria-label="Step ${i + 1}: ${lab}">` +
        `<em><span>${st.o > 0 ? '▲' : st.o < 0 ? '▼' : ''}</span><span>${st.a ? 'A' : ''}</span></em><i></i><b>${st.g ? NN[st.n] : '·'}</b><span>${i + 1}</span></button>`;
    }).join('');
  };
  u.renderEd = () => {
    const st = u.notes[u.sel];
    q('sl').textContent = `Step ${u.sel + 1} · tap a key to set its note`;
    const W = [0, 2, 4, 5, 7, 9, 11, 12], B = [[1, 0], [3, 1], [6, 3], [8, 4], [10, 5]];
    q('kb').innerHTML = W.map((n) => `<button class="w${st.g && st.n === n ? ' cur' : ''}" data-n="${n}" aria-label="${NN[n]}${n === 12 ? ' high' : ''}">${NN[n]}</button>`).join('') +
      B.map(([n, w]) => `<button class="b${st.g && st.n === n ? ' cur' : ''}" data-n="${n}" style="left:calc(${(w + 1) / 8 * 100}% - 4.25%)" aria-label="${NN[n]}"></button>`).join('');
    const T = [['g', 'Rest', !st.g], ['dn', 'Oct down', st.o < 0], ['up', 'Oct up', st.o > 0], ['a', 'Accent', st.a], ['s', 'Slide', st.s]];
    q('tog').innerHTML = T.map(([k, l, on]) => `<button class="sm" data-t="${k}" aria-pressed="${on}">${l}</button>`).join('') +
      `<button class="sm" data-t="prev" aria-label="Previous step">‹</button><button class="sm" data-t="next" aria-label="Next step">›</button>`;
  };
  u.renderSynth = () => {
    const h = q('sk'), p = u.p;
    h.innerHTML = '';
    const k = (label, key, fmt, min, max, round) => knob(h, label, () => p[key], (v) => { p[key] = round ? Math.round(v) : v; engine.param(id, SQ[key], p[key]); }, fmt, min, max, save);
    k('Tune', 'tune', (v) => (v > 0 ? '+' : '') + Math.round(v), -12, 12, true);
    k('Cutoff', 'cut', pct, 0, 1); k('Reso', 'res', pct, 0, 1); k('Env mod', 'env', pct, 0, 1);
    k('Decay', 'dec', pct, 0, 1); k('Accent', 'acc', pct, 0, 1); k('Drive', 'dist', pct, 0, 1);
    q('wave').textContent = 'Wave: ' + (p.wave === 'sawtooth' ? 'saw' : 'square');
  };
  u.render = () => { u.renderSteps(); u.renderEd(); u.renderSynth(); u.drawMute(); u.drawLen(); u.drawBanks(); };
  u.show = (n) => {
    const s = n < 0 || u.playBank !== u.bank ? -1 : n % u.len;
    if (s === u.cur) return;
    u.cur = s;
    q('steps').querySelectorAll('.now').forEach((e) => e.classList.remove('now'));
    if (s >= 0) q('steps').children[s]?.classList.add('now');
  };

  q('steps').addEventListener('click', (e) => { const b = e.target.closest('.st'); if (!b) return; u.sel = +b.dataset.i; u.renderSteps(); u.renderEd(); audition(u.sel); });
  q('kb').addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    const st = u.notes[u.sel];
    st.n = +b.dataset.n; st.g = true;
    sendStep(u.sel); save(); audition(u.sel);
    u.sel = (u.sel + 1) % u.len;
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
    if (t === 'prev') u.sel = (u.sel + u.len - 1) % u.len;
    if (t === 'next') u.sel = (u.sel + 1) % u.len;
    if (['g', 'dn', 'up', 'a', 's'].includes(t)) { sendStep(u.sel); if (t !== 'a' && t !== 's') audition(u.sel); }
    save(); u.renderSteps(); u.renderEd(); u.drawBanks();
  });
  q('wave').addEventListener('click', () => { u.p.wave = u.p.wave === 'sawtooth' ? 'square' : 'sawtooth'; engine.param(id, SQ.square, u.p.wave === 'square' ? 1 : 0); u.renderSynth(); save(); });
  q('rnd').addEventListener('click', () => {
    const sc = [0, 0, 3, 5, 7, 10, 12];
    u.notes.forEach((st, i) => { Object.assign(st, { g: Math.random() < 0.78, n: sc[Math.random() * sc.length | 0], o: Math.random() < 0.15 ? 1 : Math.random() < 0.1 ? -1 : 0, a: Math.random() < 0.28, s: Math.random() < 0.2 }); sendStep(i); });
    u.renderSteps(); u.renderEd(); u.drawBanks(); save();
  });

  u.onClear = () => { u.notes.forEach((st, i) => { Object.assign(st, rest()); sendStep(i); }); u.renderSteps(); u.renderEd(); u.drawBanks(); };
  u.load = (str) => {
    u.notes.forEach((st) => Object.assign(st, rest()));
    const toks = (str || '').trim().split(/\s+/).filter(Boolean);
    toks.forEach((tk, i) => {
      const m = /^([A-G]#?)([\^v]?)(a?)(s?)$/.exec(tk);
      if (m && i < 16) Object.assign(u.notes[i], { n: NN.indexOf(m[1]), o: m[2] === '^' ? 1 : m[2] === 'v' ? -1 : 0, a: !!m[3], s: !!m[4], g: true });
    });
    u.len = 16;
  };
  u.state = () => ({ banks: u.banks, bank: u.bank, p: u.p, vol: u.vol, mute: u.mute });
  u.restore = (s) => {
    restoreBanks(u, s, 'notes', (b, notes) => { if (Array.isArray(notes) && notes.length === 16) b.notes = notes.map((x) => ({ ...rest(), ...x })); });
    Object.assign(u.p, s.p || {});
    u.vol = s.vol ?? u.vol; u.mute = !!s.mute;
  };
  return u;
}
