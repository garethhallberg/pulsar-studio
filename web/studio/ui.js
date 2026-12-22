// Shared UI pieces: knobs, faders, the unit shell with level, mute, length
// and clear, and small helpers.

export const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
export const pct = (v) => Math.round(v * 100) + '%';
export const NN = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B', 'C'];
export const BANKS = 8;
export const BANK_NAMES = 'ABCDEFGH';

// ---- reading song files ----
// A song file can come from anyone, so nothing in it is trusted: restore()
// takes only the fields a unit already has, of the same type, and anything
// that ends up in HTML is escaped.

/** Text made safe to put in HTML. */
export const esc = (t) => String(t).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

/**
 * Copy from `src` into `target` only the keys `target` already has (or
 * `keys`), and only plain values of the same type; numbers must be finite.
 */
export function merge(target, src, keys = Object.keys(target)) {
  if (!src || typeof src !== 'object') return target;
  for (const k of keys) {
    const v = src[k];
    if (v === null || typeof v === 'object' || typeof v !== typeof target[k]) continue;
    if (typeof v === 'number' && !Number.isFinite(v)) continue;
    target[k] = v;
  }
  return target;
}

/** A finite number within lo..hi, or `d`. */
export const num = (v, d, lo, hi) => (typeof v === 'number' && Number.isFinite(v) ? clamp(v, lo, hi) : d);

// Normalised knobs share a range. Switches and tuning keep their own units.
export function restoreSynth(p, source, switches = {}) {
  for (const key of Object.keys(p)) {
    const v = source?.[key];
    if (key === 'wave') {
      if (v === 'square' || v === 'sawtooth') p.wave = v;
    } else if (key === 'vca' && typeof p.vca === 'string') {
      if (v === 'env' || v === 'gate') p.vca = v;
    } else if (typeof p[key] === 'number') {
      if (key === 'tune') p[key] = num(v, p[key], -12, 12);
      else if (Object.hasOwn(switches, key)) p[key] = Math.round(num(v, p[key], 0, switches[key]));
      else p[key] = num(v, p[key], 0, 1);
    }
  }
}

/** A sequencer step from a file: note 0..12, octave -1..1, the rest flags. */
export const noteStep = (x) => {
  const o = x && typeof x === 'object' ? x : {};
  return { n: clamp(o.n | 0, 0, 12), o: clamp(o.o | 0, -1, 1), a: !!o.a, s: !!o.s, g: !!o.g };
};

/**
 * Give a unit eight pattern banks. `make()` builds an empty bank (an object
 * with `len` and the unit's pattern field). `u.len` and `u[field]` read and
 * write the bank being edited, so the rest of the unit's code is unchanged.
 */
export function banked(u, field, make) {
  u.banks = Array.from({ length: BANKS }, make);
  u.bank = 0;
  u.playBank = null;
  u.makeBank = make;
  Object.defineProperty(u, 'len', { get: () => u.banks[u.bank].len, set: (v) => { u.banks[u.bank].len = v; } });
  Object.defineProperty(u, field, { get: () => u.banks[u.bank][field], set: (v) => { u.banks[u.bank][field] = v; } });
}

/** Restore banks from saved state; old saves with one pattern become bank A. */
export function restoreBanks(u, s, field, fix) {
  const list = Array.isArray(s.banks) ? s.banks : s[field] ? [{ [field]: s[field], len: s.len }] : [];
  u.banks = Array.from({ length: BANKS }, (_, i) => {
    const b = u.makeBank(), o = list[i];
    if (o && typeof o === 'object') { fix(b, o[field]); b.len = clamp((o.len | 0) || 16, 1, u.maxLen || 16); }
    return b;
  });
  u.bank = Math.min(BANKS - 1, Math.max(0, s.bank | 0));
}

// One clipboard per kind of unit (drums, bass, chords).
const clip = {};

/** Drag-up/down rotary knob with arrow-key control. Calls save() after changes. */
/** A knob. `step` > 0 makes it click between whole steps (keys move a step). */
export function knob(host, label, get, set, fmt, min, max, save, step = 0) {
  const w = document.createElement('div');
  w.className = 'kn';
  w.innerHTML = `<div class="knob" role="slider" tabindex="0"></div><output></output><span></span>`;
  const k = w.firstChild, o = w.children[1];
  w.children[2].textContent = label;
  k.setAttribute('aria-label', label);
  k.setAttribute('aria-valuemin', min);
  k.setAttribute('aria-valuemax', max);
  const upd = () => {
    const v = get();
    k.style.setProperty('--a', (-135 + 270 * (v - min) / (max - min)) + 'deg');
    o.textContent = fmt(v);
    k.setAttribute('aria-valuenow', v);
    k.setAttribute('aria-valuetext', fmt(v));
  };
  const put = (v) => {
    const s = step > 0 ? min + Math.round((v - min) / step) * step : v;
    if (step > 0 && s === get()) return;
    set(clamp(s, min, max)); upd(); save && save();
  };
  let y0 = 0, v0 = 0;
  k.addEventListener('pointerdown', (e) => { k.setPointerCapture(e.pointerId); y0 = e.clientY; v0 = get(); });
  k.addEventListener('pointermove', (e) => { if (k.hasPointerCapture(e.pointerId)) put(v0 + (y0 - e.clientY) / 160 * (max - min)); });
  k.addEventListener('keydown', (e) => {
    const s = step > 0 ? step : (max - min) / 50;
    if (e.key === 'ArrowUp' || e.key === 'ArrowRight') { put(get() + s); e.preventDefault(); }
    if (e.key === 'ArrowDown' || e.key === 'ArrowLeft') { put(get() - s); e.preventDefault(); }
  });
  host.appendChild(w);
  upd();
  return upd;
}

/** Vertical slider, Juno style: click or drag to set. */
export function fader(host, label, get, set, fmt, save, min = 0, max = 1) {
  const w = document.createElement('div');
  w.className = 'fd';
  w.innerHTML = `<output></output><div class="ft" role="slider" tabindex="0"><i></i></div><span></span>`;
  const o = w.children[0], k = w.children[1];
  w.children[2].textContent = label;
  k.setAttribute('aria-label', label);
  k.setAttribute('aria-valuemin', min);
  k.setAttribute('aria-valuemax', max);
  const upd = () => {
    const v = get();
    k.style.setProperty('--p', (v - min) / (max - min));
    o.textContent = fmt(v);
    k.setAttribute('aria-valuenow', v);
    k.setAttribute('aria-valuetext', fmt(v));
  };
  const put = (v) => { set(clamp(v, min, max)); upd(); save && save(); };
  const at = (e) => { const r = k.getBoundingClientRect(); put(min + (1 - (e.clientY - r.top - 8) / (r.height - 16)) * (max - min)); };
  k.addEventListener('pointerdown', (e) => { k.setPointerCapture(e.pointerId); at(e); });
  k.addEventListener('pointermove', (e) => { if (k.hasPointerCapture(e.pointerId)) at(e); });
  k.addEventListener('keydown', (e) => {
    const s = (max - min) / 50;
    if (e.key === 'ArrowUp' || e.key === 'ArrowRight') { put(get() + s); e.preventDefault(); }
    if (e.key === 'ArrowDown' || e.key === 'ArrowLeft') { put(get() - s); e.preventDefault(); }
  });
  host.appendChild(w);
  upd();
  return upd;
}

/**
 * The rack unit frame: ears, header with name, level knob, pattern length,
 * mute and clear. `u` provides name, sub, vol, mute, len and onLevel/onMute/
 * onLength/onClear hooks. Returns q(ref) to find parts of the body.
 */
export function shell(u, theme, save) {
  const el = document.createElement('section');
  el.className = 'unit ' + u.key;
  el.setAttribute('aria-label', u.name);
  Object.entries(theme).forEach(([k, v]) => el.style.setProperty('--' + k, v));
  el.innerHTML = `<div class="ear"></div><div class="pn"><div class="hd"><div class="nm"><b></b><span></span></div>
    <div class="knobs" data-r="vol"></div>
    <div class="len" role="group" aria-label="Pattern length"><span>Length</span><button data-r="lenDown" aria-label="Shorter">−</button><output data-r="len"></output><button data-r="lenUp" aria-label="Longer">+</button></div>
    <button class="sm" data-r="mute" aria-pressed="false">Mute</button><button class="sm" data-r="clr">Clear</button></div>
    <div class="bk" role="group" aria-label="Pattern banks"><span>Bank</span><div class="bks" data-r="banks"></div><button class="sm" data-r="copy">Copy</button><button class="sm" data-r="paste">Paste</button></div>
    <div data-r="body"></div></div><div class="ear"></div>`;
  el.querySelector('.nm b').textContent = u.name;
  el.querySelector('.nm span').textContent = u.sub;
  document.getElementById('rack').appendChild(el);
  u.el = el;
  const q = (r) => el.querySelector(`[data-r="${r}"]`);
  u.updVol = knob(q('vol'), 'Level', () => u.vol, (v) => { u.vol = v; u.onLevel(); u.onVolChange && u.onVolChange(); }, pct, 0, 1, save);
  u.drawMute = () => { q('mute').setAttribute('aria-pressed', u.mute); el.classList.toggle('off', u.mute); };
  u.drawLen = () => { q('len').textContent = u.len + ' steps'; };
  q('mute').addEventListener('click', () => { u.mute = !u.mute; u.onMute(); u.drawMute(); u.onVolChange && u.onVolChange(); save(); });
  q('lenDown').addEventListener('click', () => { u.len = Math.max(1, u.len - 1); u.onLength(); u.drawLen(); save(); });
  q('lenUp').addEventListener('click', () => { u.len = Math.min(u.maxLen || 16, u.len + 1); u.onLength(); u.drawLen(); save(); });
  q('clr').addEventListener('click', () => { u.onClear(); save(); });

  // ---- banks ----
  u.drawBanks = () => {
    q('banks').innerHTML = [...BANK_NAMES].map((n, i) =>
      `<button data-b="${i}" aria-pressed="${i === u.bank}" class="${u.filled(i) ? 'has' : ''}${i === u.playBank ? ' play' : ''}" aria-label="Bank ${n}${u.filled(i) ? '' : ', empty'}">${n}</button>`).join('');
    q('paste').disabled = !clip[u.kind];
  };
  u.setPlayBank = (b) => {
    if (b === u.playBank) return;
    u.playBank = b;
    q('banks').querySelectorAll('button').forEach((x) => x.classList.toggle('play', +x.dataset.b === b));
    u.cur = -2; // redraw the playhead on the next step
  };
  q('banks').addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    u.bank = +b.dataset.b;
    u.onBank();
    u.render();
    save();
  });
  q('copy').addEventListener('click', () => {
    clip[u.kind] = JSON.parse(JSON.stringify(u.banks[u.bank]));
    document.querySelectorAll('.unit [data-r="paste"]').forEach((x) => x.dispatchEvent(new Event('clip')));
  });
  q('paste').addEventListener('clip', () => { q('paste').disabled = !clip[u.kind]; });
  q('paste').addEventListener('click', () => {
    if (!clip[u.kind]) return;
    u.banks[u.bank] = JSON.parse(JSON.stringify(clip[u.kind]));
    u.pushBank(u.bank);
    u.render();
    save();
  });
  return q;
}

// ---- computer keyboard: plays the synth touched last ----
const keyUnits = [];
let keyUnit = null;

/** Let the computer keyboard play `u`. The synth touched last gets the keys. */
export function playable(u) {
  keyUnits.push(u);
  const badge = document.createElement('span');
  badge.className = 'keysbadge';
  badge.textContent = '\u2328 Keys';
  badge.title = 'The computer keyboard (A to K) plays this synth. Click another synth to move it there.';
  u.el.querySelector('.nm').appendChild(badge);
  u.el.addEventListener('pointerdown', () => setKeyUnit(u), true);
  if (!keyUnit) setKeyUnit(u);
}

export function setKeyUnit(u) {
  if (keyUnit === u) return;
  const old = keyUnit;
  keyUnit = u;
  keyUnits.forEach((x) => x.el.classList.toggle('keys', x === u));
  if (old && old.releaseKeys) old.releaseKeys();
}

/** True if the computer keyboard should play `u` now. */
export const hasKeys = (u) => keyUnit === u;

/** True if a key press belongs to a text field rather than the synths. */
export const typing = (e) => {
  const t = e.target;
  return !!t && (t.isContentEditable || /^(INPUT|TEXTAREA|SELECT)$/.test(t.tagName));
};
