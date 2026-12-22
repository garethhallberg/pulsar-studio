// The Mixer view: a channel strip per unit, the master section, and the
// pedalboard (two send pedals and two master pedals), with live meters.
// Fader and mute are the same values as each unit's Level knob and Mute
// button in the Rack view.

import { UNIT, P, MIX, FX } from './engine.js';
import { knob, fader, pct, clamp, merge, num } from './ui.js';

const ECHO_TIMES = [[1, '1/16'], [2, '1/8'], [3, '3/16'], [4, '1/4'], [6, '3/8'], [8, '1/2']];
// Glue's stepped controls, as pulsar_dsp::fx::GLUE_ATTACKS and GLUE_RATIOS.
const GLUE_ATTACKS = ['0.1 ms', '0.3 ms', '1 ms', '3 ms', '10 ms', '30 ms'];
const GLUE_RATIOS = ['2:1', '4:1', '10:1'];

const KEYS = [[0, 'Kicks'], [2, 'Sequencer'], [3, 'Euclidean'], [5, 'Orbit gate'],
  ...Array.from({ length: 8 }, (_, i) => [17 + i, 'Conductor ' + (i + 1)]),
  [26, 'Squelch gate'], [27, 'Accent'], [28, 'Slide'], [30, 'Nova gate'],
  ...['P16', 'V9'].flatMap((box, j) => ['BD', 'SD', 'CP', 'CH', 'OH', 'Acc'].map((n, i) => [31 + j * 6 + i, box + ' ' + n])),
  [43, 'Bar'], [44, 'Section'], [65, 'AND'], [66, 'OR'], [67, 'XOR'], [71, 'Switch B']];
const slot = () => ({ present: false, on: true, sustain: .4, attack: 4, release: .4, mix: 1, level: .5 });
const board = () => ({ drive: 0, key: 0, order: [0, 1, 2, 3], slots: Array.from({ length: 4 }, slot) });
const packed = order => order.reduce((bits, id, i) => bits | (id << (2 * i)), 0);
const defaults = () => ({
  strips: {
    p16: { ...board(), pan: 0.5, eq: [0.5, 0.5, 0.5], echo: 0, hall: 0.1, solo: false, duck: 0, duckTime: 0.35 },
    v9: { ...board(), pan: 0.5, eq: [0.5, 0.5, 0.5], echo: 0, hall: 0.08, solo: false, duck: 0, duckTime: 0.35 },
    sq: { ...board(), pan: 0.5, eq: [0.5, 0.5, 0.5], echo: 0.2, hall: 0, solo: false, duck: 0, duckTime: 0.35 },
    nv: { ...board(), pan: 0.5, eq: [0.5, 0.5, 0.5], echo: 0.15, hall: 0.35, solo: false, duck: 0, duckTime: 0.35 },
    mod: { ...board(), pan: 0.5, eq: [0.5, 0.5, 0.5], echo: 0, hall: 0, solo: false, duck: 0, duckTime: 0.35 },
    mod2: { ...board(), pan: 0.5, eq: [0.5, 0.5, 0.5], echo: 0, hall: 0.2, solo: false, duck: 0, duckTime: 0.35 },
    ob: { ...board(), pan: 0.5, eq: [0.5, 0.5, 0.5], echo: 0.25, hall: 0.3, solo: false, duck: 0, duckTime: 0.35 },
  },
  echo: { on: true, time: 2, feedback: 0.45, tone: 0.5, wow: 0.3, ret: 0.6 },
  hall: { on: true, size: 0.6, damp: 0.5, ret: 0.5 },
  glue: { on: true, squash: 0.35, release: 0.4, attack: 4, ratio: 1, hpf: true, mix: 1, auto: false },
  wall: { on: true, ceiling: -1 },
});

export function createMixer(engine, units, master, save) {
  const st = defaults();
  const host = document.getElementById('mixer');
  const byKey = Object.fromEntries(units.map((u) => [u.key, u]));
  const g = (id, v) => engine.param(UNIT.global, id, v);
  const s = (key, id, v) => engine.param(UNIT[key], id, v);

  // ---- engine sync ----
  const pushSlot = (key, id) => {
    const p = st.strips[key].slots[id];
    [+(p.present && p.on), p.sustain, p.attack, p.release, p.mix, p.level].forEach((v, j) => s(key, MIX.insert + id * 6 + j, v));
  };
  const pushStrip = (key) => {
    const x = st.strips[key];
    s(key, MIX.key, x.key);
    s(key, MIX.drive, x.drive);
    s(key, MIX.order, packed(x.order));
    x.slots.forEach((_, id) => pushSlot(key, id));
    s(key, MIX.pan, x.pan);
    x.eq.forEach((v, i) => s(key, MIX.eqLow + i, v));
    s(key, MIX.sendEcho, x.echo);
    s(key, MIX.sendHall, x.hall);
    s(key, MIX.solo, x.solo ? 1 : 0);
    s(key, MIX.duck, x.duck); s(key, MIX.duckTime, x.duckTime);
  };
  const pushFx = () => {
    const { echo, hall, glue, wall } = st;
    g(FX.echoOn, echo.on ? 1 : 0); g(FX.echoSteps, ECHO_TIMES[echo.time][0]); g(FX.echoFeedback, echo.feedback);
    g(FX.echoTone, echo.tone); g(FX.echoWow, echo.wow); g(FX.echoReturn, echo.ret);
    g(FX.hallOn, hall.on ? 1 : 0); g(FX.hallSize, hall.size); g(FX.hallDamp, hall.damp); g(FX.hallReturn, hall.ret);
    g(FX.glueOn, glue.on ? 1 : 0); g(FX.glueSquash, glue.squash); g(FX.glueRelease, glue.release);
    g(FX.glueAttack, glue.attack); g(FX.glueRatio, glue.ratio); g(FX.glueHpf, glue.hpf ? 1 : 0); g(FX.glueMix, glue.mix); g(FX.glueAuto, glue.auto ? 1 : 0);
    g(FX.wallOn, wall.on ? 1 : 0); g(FX.wallCeiling, wall.ceiling);
  };
  const push = () => { units.forEach((u) => pushStrip(u.key)); pushFx(); };

  // ---- panel ----
  const meters = {};
  const meterEl = (id) => { const m = document.createElement('div'); m.className = 'meter'; m.innerHTML = '<i></i><i></i>'; meters[id] = m; return m; };

  function strip(u) {
    const x = st.strips[u.key];
    const el = document.createElement('section');
    el.className = 'strip ' + u.key;
    el.setAttribute('aria-label', u.name + ' channel');
    el.style.setProperty('--led', getComputedStyle(u.el).getPropertyValue('--led'));
    el.innerHTML = `<h3></h3><button class="sm inserts">Inserts</button><div class="eqk"></div><div class="sendk"></div><div class="pank"></div><div class="duckk"></div>
      <div class="fadebay"></div><div class="ms"><button class="sm" data-k="mute">M</button><button class="sm" data-k="solo">S</button></div>`;
    el.querySelector('h3').textContent = u.name;
    const button = el.querySelector('.inserts');
    button.onclick = () => showBoard(selected === u.key ? null : u.key);
    button.dataset.strip = u.key;
    const eq = el.querySelector('.eqk'), sends = el.querySelector('.sendk'), pan = el.querySelector('.pank');
    const dbf = (v) => { const d = Math.round((v - 0.5) * 24); return (d > 0 ? '+' : '') + d + ' dB'; };
    ['High', 'Mid', 'Low'].forEach((n, j) => { const i = 2 - j; knob(eq, n, () => x.eq[i], (v) => { x.eq[i] = v; s(u.key, MIX.eqLow + i, v); }, dbf, 0, 1, save); });
    knob(sends, 'Echo', () => x.echo, (v) => { x.echo = v; s(u.key, MIX.sendEcho, v); }, pct, 0, 1, save);
    knob(sends, 'Hall', () => x.hall, (v) => { x.hall = v; s(u.key, MIX.sendHall, v); }, pct, 0, 1, save);
    knob(pan, 'Pan', () => x.pan, (v) => { x.pan = v; s(u.key, MIX.pan, v); },
      (v) => { const p = Math.round((v - 0.5) * 200); return p === 0 ? 'C' : (p < 0 ? 'L' + -p : 'R' + p); }, 0, 1, save);
    // Duck: the kick (Pulsar-16 or Vector-9) pushes this channel down, then
    // it recovers: the pumping bass and pads of acid house.
    const duck = el.querySelector('.duckk');
    duck.title = 'Each trigger pushes this channel down, then it comes back';
    knob(duck, 'Duck', () => x.duck, (v) => { x.duck = v; s(u.key, MIX.duck, v); }, (v) => (v < 0.01 ? 'Off' : '−' + Math.round(v * 24) + ' dB'), 0, 1, save);
    knob(duck, 'Time', () => x.duckTime, (v) => { x.duckTime = v; s(u.key, MIX.duckTime, v); }, (v) => Math.round(40 + v * 560) + ' ms', 0, 1, save);
    const source = document.createElement('select');
    source.setAttribute('aria-label', u.name + ' Duck source');
    KEYS.forEach(([id, name]) => source.add(new Option(name, id)));
    source.value = x.key;
    source.onchange = () => { x.key = +source.value; s(u.key, MIX.key, x.key); save(); };
    duck.append(source);
    const bay = el.querySelector('.fadebay');
    u.updFader = fader(bay, 'Level', () => u.vol, (v) => { u.vol = v; u.onLevel(); u.updVol && u.updVol(); }, pct, save);
    bay.appendChild(meterEl(u.key));
    const ms = el.querySelector('.ms');
    const draw = () => {
      ms.querySelector('[data-k=mute]').setAttribute('aria-pressed', u.mute);
      ms.querySelector('[data-k=solo]').setAttribute('aria-pressed', x.solo);
      el.classList.toggle('muted', u.mute);
      u.drawSolo?.();
    };
    u.isSolo = () => x.solo;
    u.toggleMute = () => { u.mute = !u.mute; u.onMute(); u.drawMute(); draw(); };
    u.toggleSolo = () => {
      x.solo = !x.solo;
      s(u.key, MIX.solo, x.solo ? 1 : 0);
      draw();
    };
    ms.addEventListener('click', (e) => {
      const b = e.target.closest('button');
      if (!b) return;
      if (b.dataset.k === 'mute') u.toggleMute();
      else u.toggleSolo();
      save();
    });
    u.onVolChange = () => { u.updFader && u.updFader(); draw(); };
    draw();
    return el;
  }

  function pedal({ name, sub, color, knobs, toggles = [], on, setOn, gr }) {
    const el = document.createElement('section');
    el.className = 'pedal';
    el.style.setProperty('--pc', color);
    el.innerHTML = `<div class="pk"></div>${toggles.length ? '<div class="ptog"></div>' : ''}<div class="plabel"><b></b><span></span></div><div class="pled"><i></i>${gr ? '<em class="gr"><b></b></em>' : ''}</div><button class="fsw" aria-pressed="false"></button>`;
    el.querySelector('.plabel b').textContent = name;
    el.querySelector('.plabel span').textContent = sub;
    const k = el.querySelector('.pk');
    const upds = knobs.map((d) => knob(k, d.label, d.get, d.set, d.fmt, d.min ?? 0, d.max ?? 1, save, d.step ?? 0));
    // Small switches under the knobs; a switch can change what a knob shows.
    toggles.forEach((t) => {
      const b = document.createElement('button');
      b.className = 'sm';
      b.textContent = t.label;
      b.title = t.title || '';
      const show = () => b.setAttribute('aria-pressed', t.get());
      b.addEventListener('click', () => { t.set(!t.get()); show(); upds.forEach((u) => u()); save(); });
      show();
      el.querySelector('.ptog').appendChild(b);
    });
    const foot = el.querySelector('.fsw');
    foot.setAttribute('aria-label', name + ' on/off');
    const draw = () => { foot.setAttribute('aria-pressed', on()); el.classList.toggle('bypassed', !on()); };
    foot.addEventListener('click', () => { setOn(!on()); draw(); save(); });
    draw();
    if (gr) meters[gr] = el.querySelector('.gr b');
    return el;
  }

  let selected = null;
  function showBoard(key) {
    selected = key;
    const row = host.querySelector('.inboard');
    row.replaceChildren();
    for (const b of host.querySelectorAll('.inserts')) {
      const k = b.dataset.strip;
      b.setAttribute('aria-pressed', k === key);
      b.textContent = 'Inserts · ' + st.strips[k].slots.filter(p => p.present).length;
    }
    row.hidden = !key;
    if (!key) return;
    const x = st.strips[key];
    const input = document.createElement('div');
    input.className = 'lab';
    input.textContent = byKey[key].name;
    knob(input, 'Drive', () => x.drive, v => { x.drive = v; s(key, MIX.drive, v); }, pct, 0, 1, save);
    row.append(input);
    x.order.forEach((id, i) => {
      const p = x.slots[id], base = MIX.insert + 6 * id;
      const cell = document.createElement('div');
      row.append(cell);
      const bar = document.createElement('div');
      bar.className = 'slotbar';
      bar.textContent = String(i + 1);
      cell.append(bar);
      const action = (label, title, fn, disabled = false) => {
        const b = document.createElement('button');
        b.className = 'sm';
        b.textContent = label;
        b.title = title;
        b.disabled = disabled;
        b.onclick = () => { fn(); showBoard(key); save(); };
        bar.append(b);
      };
      if (!p.present) {
        action('+ Squeeze', 'Add compressor', () => { p.present = true; pushSlot(key, id); });
        return;
      }
      const move = j => {
        [x.order[i], x.order[j]] = [x.order[j], x.order[i]];
        s(key, MIX.order, packed(x.order));
      };
      action('←', 'Move earlier', () => move(i - 1), i === 0);
      action('→', 'Move later', () => move(i + 1), i === 3);
      action('Remove', 'Clear slot', () => { x.slots[id] = slot(); s(key, base, 0); });
      const control = (field, index, label, fmt) => ({
        label, fmt, get: () => p[field], set: v => { p[field] = v; s(key, base + index, v); },
      });
      cell.append(pedal({
        name: 'SQUEEZE', sub: 'Channel compressor · 4:1', color: '#186d70', gr: 'slot' + id,
        on: () => p.on, setOn: v => { p.on = v; s(key, base, +v); },
        knobs: [
          control('sustain', 1, 'Sustain', v => '−' + Math.round(24 * v) + ' dB'),
          { ...control('attack', 2, 'Attack', v => GLUE_ATTACKS[Math.round(v)]), max: 5, step: 1 },
          control('release', 3, 'Release', v => Math.round(50 + 550 * v) + ' ms'),
          control('mix', 4, 'Mix', pct),
          control('level', 5, 'Level', v => (24 * v - 12).toFixed(1) + ' dB'),
        ],
      }));
    });
  }

  function render() {
    host.innerHTML = `<div class="board inboard" hidden></div><div class="mixwrap"><div class="strips"></div><section class="masterstrip" aria-label="Master"><h3>MASTER</h3><div class="fadebay"></div>
      <div class="loud" title="Loudness of the master after Wall (BS.1770 / EBU R128), measured since Start">
        <div class="lbar" aria-hidden="true"><i></i><b></b></div>
        <dl><dt>M</dt><dd data-l="m">—</dd><dt>S</dt><dd data-l="s">—</dd><dt>I</dt><dd data-l="i">—</dd><dt>TP</dt><dd data-l="tp">—</dd><dt>LRA</dt><dd data-l="lra">—</dd></dl>
        <small>LUFS · since Start</small>
      </div></section></div>
      <div class="board"><div class="pgroup"><p class="lab">Send pedals · each channel's Echo and Hall knobs feed these</p><div class="pedals" data-r="sends"></div></div>
      <div class="pgroup"><p class="lab">Master pedals · on the whole mix, in this order</p><div class="pedals" data-r="master"></div></div></div>`;
    const strips = host.querySelector('.strips');
    units.forEach((u) => strips.appendChild(strip(u)));
    showBoard(selected);
    const mb = host.querySelector('.masterstrip .fadebay');
    master.updFader = fader(mb, 'Master', master.get, (v) => { master.set(v); }, pct, save);
    mb.appendChild(meterEl('master'));

    const { echo, hall, glue, wall } = st;
    const sends = host.querySelector('[data-r=sends]'), mp = host.querySelector('[data-r=master]');
    sends.appendChild(pedal({
      name: 'TAPE ECHO', sub: 'Tempo-synced tape delay', color: '#3d6b45',
      on: () => echo.on, setOn: (v) => { echo.on = v; g(FX.echoOn, v ? 1 : 0); },
      knobs: [
        { label: 'Time', get: () => echo.time, set: (v) => { echo.time = Math.round(v); g(FX.echoSteps, ECHO_TIMES[echo.time][0]); }, fmt: (v) => ECHO_TIMES[Math.round(v)][1], min: 0, max: ECHO_TIMES.length - 1 },
        { label: 'Repeats', get: () => echo.feedback, set: (v) => { echo.feedback = v; g(FX.echoFeedback, v); }, fmt: pct },
        { label: 'Tone', get: () => echo.tone, set: (v) => { echo.tone = v; g(FX.echoTone, v); }, fmt: pct },
        { label: 'Wow', get: () => echo.wow, set: (v) => { echo.wow = v; g(FX.echoWow, v); }, fmt: pct },
        { label: 'Level', get: () => echo.ret, set: (v) => { echo.ret = v; g(FX.echoReturn, v); }, fmt: pct },
      ],
    }));
    sends.appendChild(pedal({
      name: 'HALL', sub: 'Stereo hall reverb', color: '#2f4f8f',
      on: () => hall.on, setOn: (v) => { hall.on = v; g(FX.hallOn, v ? 1 : 0); },
      knobs: [
        { label: 'Size', get: () => hall.size, set: (v) => { hall.size = v; g(FX.hallSize, v); }, fmt: pct },
        { label: 'Damp', get: () => hall.damp, set: (v) => { hall.damp = v; g(FX.hallDamp, v); }, fmt: pct },
        { label: 'Level', get: () => hall.ret, set: (v) => { hall.ret = v; g(FX.hallReturn, v); }, fmt: pct },
      ],
    }));
    mp.appendChild(pedal({
      name: 'GLUE', sub: 'Bus compressor', color: '#b8641e', gr: 'glue',
      on: () => glue.on, setOn: (v) => { glue.on = v; g(FX.glueOn, v ? 1 : 0); },
      knobs: [
        { label: 'Squash', get: () => glue.squash, set: (v) => { glue.squash = v; g(FX.glueSquash, v); }, fmt: (v) => '−' + Math.round(v * 24) + ' dB' },
        { label: 'Attack', get: () => glue.attack, set: (v) => { glue.attack = v; g(FX.glueAttack, v); }, fmt: (v) => GLUE_ATTACKS[Math.round(v)], min: 0, max: 5, step: 1 },
        { label: 'Ratio', get: () => glue.ratio, set: (v) => { glue.ratio = v; g(FX.glueRatio, v); }, fmt: (v) => GLUE_RATIOS[Math.round(v)], min: 0, max: 2, step: 1 },
        { label: 'Release', get: () => glue.release, set: (v) => { glue.release = v; g(FX.glueRelease, v); }, fmt: (v) => (glue.auto ? 'Auto' : Math.round(50 + v * 550) + ' ms') },
        { label: 'Mix', get: () => glue.mix, set: (v) => { glue.mix = v; g(FX.glueMix, v); }, fmt: pct },
      ],
      toggles: [
        { label: 'Kick-safe', title: "The detector ignores everything below 100 Hz, so the kick and bass don't pump the mix", get: () => glue.hpf, set: (v) => { glue.hpf = v; g(FX.glueHpf, v ? 1 : 0); } },
        { label: 'Auto release', title: 'Fast after single hits, slow under sustained loudness', get: () => glue.auto, set: (v) => { glue.auto = v; g(FX.glueAuto, v ? 1 : 0); } },
      ],
    }));
    mp.appendChild(pedal({
      name: 'WALL', sub: 'True-peak limiter', color: '#9a2b2b', gr: 'wall',
      on: () => wall.on, setOn: (v) => { wall.on = v; g(FX.wallOn, v ? 1 : 0); },
      knobs: [{ label: 'Ceiling', get: () => wall.ceiling, set: (v) => { wall.ceiling = v; g(FX.wallCeiling, v); }, fmt: (v) => v.toFixed(1) + ' dBTP', min: -12, max: 0 }],
    }));
  }

  // ---- meters ----
  const held = {};
  const toH = (p) => clamp((20 * Math.log10(Math.max(p, 1e-6)) + 60) / 63, 0, 1);
  // Loudness, last in the report: momentary, short-term, integrated (LUFS),
  // true peak (dBTP), range (LU). Numbers change 5 times a second so they
  // can be read; the bar follows every report.
  const LOUD = 5;
  const lfmt = (v) => (v <= -199 ? '—' : v.toFixed(1).replace('-', '−'));
  const lpos = (v) => clamp((v + 40) / 40, 0, 1) * 100 + '%'; // -40 .. 0 LUFS
  let lcount = 0;
  function showLoudness([mo, st, it, tp, lra]) {
    const box = host.querySelector('.loud');
    if (!box) return;
    box.querySelector('.lbar i').style.width = lpos(st);
    box.querySelector('.lbar b').style.left = lpos(mo);
    if (lcount++ % 6) return;
    const set = (k, v) => { box.querySelector(`[data-l=${k}]`).textContent = v; };
    set('m', lfmt(mo)); set('s', lfmt(st)); set('i', lfmt(it)); set('tp', lfmt(tp)); set('lra', it <= -199 ? '—' : lra.toFixed(1));
    box.classList.toggle('over', tp > -1);
  }
  engine.onMeters = (all) => {
    const m = all.slice(0, all.length - LOUD);
    const offset = units.length * 2 + 4;
    byKey.mod?.monitor(m, offset + units.length * 4);
    if (selected) st.strips[selected].slots.forEach((p, id) => {
      if (p.present) meters['slot' + id].style.width = clamp(m[offset + UNIT[selected] * 4 + id] / 12, 0, 1) * 100 + '%';
    });
    if (host.hidden) return;
    showLoudness(all.slice(all.length - LOUD));
    const set = (id, l, r) => {
      const el = meters[id];
      if (!el) return;
      const h = held[id] || (held[id] = [0, 0]);
      h[0] = Math.max(toH(l), h[0] * 0.86); h[1] = Math.max(toH(r), h[1] * 0.86);
      el.children[0].style.height = (h[0] * 100) + '%';
      el.children[1].style.height = (h[1] * 100) + '%';
      el.classList.toggle('clip', l >= 0.99 || r >= 0.99);
    };
    units.forEach((u, i) => set(u.key, m[i * 2], m[i * 2 + 1]));
    // After the strips' L/R pairs: master L/R, then glue and wall gain reduction.
    const M = units.length * 2;
    set('master', m[M], m[M + 1]);
    for (const [id, v] of [['glue', m[M + 2]], ['wall', m[M + 3]]]) if (meters[id]) meters[id].style.width = clamp(v / 12, 0, 1) * 100 + '%';
  };

  return {
    render, push,
    state: () => st,
    restore: (o) => {
      const fresh = defaults();
      for (const [k, x] of Object.entries(fresh.strips)) {
        const src = o?.strips?.[k];
        merge(x, src);
        x.eq = x.eq.map((d, i) => num(src?.eq?.[i], d, 0, 1));
        for (const field of ['drive', 'pan', 'echo', 'hall', 'duck', 'duckTime']) x[field] = clamp(x[field], 0, 1);
        if (!KEYS.some(([id]) => id === x.key)) x.key = 0;
        const order = src?.order;
        if (Array.isArray(order) && order.length === 4 && x.order.every(id => order.includes(id))) x.order = order.slice();
        x.slots.forEach((p, id) => {
          merge(p, src?.slots?.[id]);
          for (const field of ['sustain', 'release', 'mix', 'level']) p[field] = clamp(p[field], 0, 1);
          p.attack = clamp(Math.round(p.attack), 0, 5);
        });
        st.strips[k] = x;
      }
      if (!o) return;
      for (const k of ['echo', 'hall', 'glue', 'wall']) merge(st[k], o[k]);
      for (const k of ['feedback', 'tone', 'wow', 'ret']) st.echo[k] = clamp(st.echo[k], 0, 1);
      for (const k of ['size', 'damp', 'ret']) st.hall[k] = clamp(st.hall[k], 0, 1);
      for (const k of ['squash', 'release']) st.glue[k] = clamp(st.glue[k], 0, 1);
      st.wall.ceiling = clamp(st.wall.ceiling, -12, 0);
      // Stepped controls: whole positions only.
      st.glue.attack = clamp(Math.round(st.glue.attack), 0, GLUE_ATTACKS.length - 1);
      st.glue.ratio = clamp(Math.round(st.glue.ratio), 0, GLUE_RATIOS.length - 1);
      st.glue.mix = clamp(st.glue.mix, 0, 1);
      st.echo.time = clamp(Math.round(st.echo.time), 0, ECHO_TIMES.length - 1);
    },
    sync: () => { units.forEach((u) => { u.updFader && u.updFader(); u.onVolChange && u.onVolChange(); }); master.updFader && master.updFader(); },
    byKey,
  };
}
