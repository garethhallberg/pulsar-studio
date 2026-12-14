// Takes: record a performance, play it back exactly, keep it with the song.
//
// While recording, every performance call the studio sends the engine (knob,
// fader and pedal moves, mutes, bank and section changes, live notes and
// drum hits) is stamped with the song position it reached the engine at.
// Playback starts from the settings the recording started from, then feeds
// the calls to the engine's timed queue a little ahead of the playhead, so
// they land on the exact sample. Pattern edits are not part of a take: they
// change the song itself.

import { UNIT, MOD } from './engine.js';

const PERF = new Set(['set_param', 'select_bank', 'set_mode', 'trigger_section', 'chord_note_on', 'chord_note_off', 'drum_trigger', 'orbit_key_on', 'orbit_key_off']);
// Modular sequencer cells share the parameter API with the patch controls.
const performanceCall = (f, a) => PERF.has(f) &&
  !(f === 'set_param' && a[0] === UNIT.mod && a[1] >= MOD.step && a[1] < MOD.step + 64);
/** Live notes: part of the performance, never of the starting settings. */
const NOTES = new Set(['chord_note_on', 'chord_note_off', 'drum_trigger', 'orbit_key_on', 'orbit_key_off']);
/** Note-on calls and the call that lets go of each. */
const OFF = { chord_note_on: 'chord_note_off', orbit_key_on: 'orbit_key_off' };
/** How far ahead of the playhead to queue take events, in 16th steps. */
const AHEAD = 8;
/** At most this many events per send, so the engine's queue never overflows. */
const BATCH = 256;

const fmt = (steps, bpm) => {
  const s = Math.max(0, steps) * 15 / (bpm || 120);
  return `${Math.floor(s / 60)}:${String(Math.floor(s % 60)).padStart(2, '0')}`;
};

/**
 * studio: { engine, initial() → [[name, args]], restore() (re-send the UI's
 * state to the engine), tempo(), save() }
 */
export function createTake(studio) {
  const { engine } = studio;
  const host = document.getElementById('take');
  // take: { initial: [[f, ...args]], events: [[pos, f, ...args]], end: pos } or null
  // (flat rows, so a song file shows one per line)
  let take = null, on = true, armed = false, recording = false, playing = false, next = 0;
  let rec = null;

  // ---- recording ----
  engine.tap = (f, a) => {
    if (!recording || !performanceCall(f, a)) return;
    const pos = engine.position();
    rec.events.push([Math.max(0, Math.round(pos * 1e4) / 1e4), f, ...a.map(Number)]);
  };

  /** Call before the transport starts. */
  function beforeStart() {
    if (armed) {
      rec = {
        initial: studio.initial().filter(([f, a]) => performanceCall(f, a) && !NOTES.has(f)).map(([f, a]) => [f, ...a]),
        events: [],
      };
      return;
    }
    if (take && on) {
      // Back to the settings the take started from.
      take.initial.forEach(([f, ...a]) => engine.call(f, ...a));
    }
  }
  /** Call right after the transport starts (after 'start' was sent). */
  function afterStart() {
    if (armed) { recording = true; armed = false; render(); return; }
    if (take && on) { playing = true; next = 0; feed(0); render(); }
  }
  /** Call after the transport stops. */
  function afterStop() {
    if (recording) {
      recording = false;
      // Let go of any live notes still held at the end.
      const held = new Map(); // "call note" → [off call, note]
      rec.events.forEach(([, f, n]) => {
        if (OFF[f]) held.set(`${OFF[f]} ${n}`, [OFF[f], n]);
        else held.delete(`${f} ${n}`);
      });
      const end = rec.events.length ? rec.events[rec.events.length - 1][0] : 0;
      held.forEach(([off, n]) => rec.events.push([end, off, n]));
      take = rec.events.length ? { initial: rec.initial, events: rec.events, end } : take;
      rec = null;
      on = true;
      studio.save();
    }
    if (playing) {
      playing = false;
      // The take moved things the panels don't show: put the panels' values back.
      studio.restore();
    }
    render();
  }

  /** Keep the engine's queue topped up while a take plays. */
  function feed(pos) {
    if (!playing || !take) return;
    const ev = take.events;
    let sent = 0;
    while (next < ev.length && ev[next][0] < pos + AHEAD && sent < BATCH) {
      const [at, f, ...a] = ev[next];
      engine.schedule(at, f, a);
      next++; sent++;
    }
  }
  function tick() {
    if (playing) feed(Math.max(0, engine.position()));
    if (recording && host) {
      const t = host.querySelector('[data-r=time]');
      if (t) t.textContent = `● ${fmt(engine.position(), studio.tempo())} · ${rec.events.length} moves`;
    }
  }

  // ---- panel ----
  function render() {
    if (!host) return;
    const info = recording ? '● recording'
      : armed ? 'Armed: press Start to record'
        : take ? `Take ${fmt(take.end, studio.tempo())} · ${take.events.length} moves`
          : 'No take';
    host.innerHTML = `<span class="lab">Take</span>
      <button class="sm rec" data-a="rec" aria-pressed="${armed || recording}" title="Record a take: arm, then press Start">● Rec</button>
      <button class="sm" data-a="on" aria-pressed="${!!take && on}" ${take ? '' : 'disabled'} title="Play the take back with the song">Play take</button>
      <button class="sm" data-a="clear" ${take && !recording ? '' : 'disabled'}>Clear</button>
      <span class="info" data-r="time">${info}</span>`;
  }
  host && host.addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b || b.disabled) return;
    const a = b.dataset.a;
    if (a === 'rec' && !recording) armed = !armed;
    if (a === 'on') { on = !on; studio.save(); }
    if (a === 'clear') { take = null; studio.save(); }
    render();
  });
  render();

  // ---- state (saved with the song) ----
  const state = () => (take ? { on, initial: take.initial, events: take.events, end: take.end } : null);
  function restoreState(s) {
    const okCall = (c) => Array.isArray(c) && PERF.has(c[0]) && c.slice(1).every(Number.isFinite);
    const okEv = (e) => Array.isArray(e) && Number.isFinite(e[0]) && e[0] >= 0 && PERF.has(e[1]) && e.slice(2).every(Number.isFinite);
    if (s && Array.isArray(s.events) && Array.isArray(s.initial) && s.events.every(okEv) && s.initial.every(okCall)) {
      const events = s.events.slice().sort((x, y) => x[0] - y[0]);
      take = { initial: s.initial, events, end: typeof s.end === 'number' ? s.end : (events.length ? events[events.length - 1][0] : 0) };
      on = s.on !== false;
    } else {
      take = null;
      on = true;
    }
    render();
  }

  return {
    beforeStart, afterStart, afterStop, tick, render,
    state, restore: restoreState,
    /** For export: the take's start settings and events, or null if off. */
    forExport: () => (take && on ? { initial: take.initial.map(([f, ...a]) => [f, a]), events: take.events.map(([p, f, ...a]) => [p, f, a]) } : null),
    busy: () => recording,
  };
}
