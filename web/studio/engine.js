// The UI's handle on the Rust engine.
//
// Two backends with one interface:
// - in a browser, the engine is WebAssembly in an AudioWorklet;
// - in the Mac app (Tauri), it runs natively on Core Audio, reached through
//   the `engine_calls` command and `pulsar://status` events.
// Both take the same call names and report the same step and meter messages.
//
// Mirrors the engine's ids (crates/pulsar-engine/src/lib.rs). Calls made
// before the engine is ready are queued and sent once it is, so units can
// push their state as soon as they're built.

export const UNIT = { p16: 0, v9: 1, sq: 2, nv: 3, ob: 4, mod: 5, mod2: 6, global: 255 };
// Orbit-1 synth ids (P.gate = 4 is its step gate length).
// outs: sockets 1..outs (pulsar_engine::modular::OUTS); the meter report has
// their voltages, then two playheads, then the scope.
export const MOD = { knob: 50, input: 80, step: 100, channel: 170, time: 250, seed: 251, outs: 44 };
export const OB = {
  range: 10, tune: 11, lfoRate: 12, lfoWave: 13, vib: 14, pw: 15, pwmSrc: 16, pulse: 17, saw: 18, sub: 19, subMode: 20,
  noise: 21, cut: 22, res: 23, env: 24, vcfLfo: 25, kbd: 26, A: 27, D: 28, S: 29, R: 30, vca: 31, porta: 32, portaMode: 33, vol: 34,
  arp: 35, arpRate: 36, arpOct: 37, hold: 38, tr: 39,
};
export const P = { level: 0, mute: 1, length: 2, accent: 3, arp: 3, gate: 4, tempo: 0, swing: 1, master: 2 };
export const SQ = { cut: 10, res: 11, env: 12, dec: 13, acc: 14, dist: 15, vol: 16, square: 17, tune: 18 };
// Mixer strip ids (per unit) and pedal ids (global unit).
export const MIX = { pan: 40, eqLow: 41, eqMid: 42, eqHigh: 43, sendEcho: 44, sendHall: 45, solo: 46 };
export const FX = {
  echoOn: 10, echoSteps: 11, echoFeedback: 12, echoTone: 13, echoWow: 14, echoReturn: 15,
  hallOn: 20, hallSize: 21, hallDamp: 22, hallReturn: 23,
  glueOn: 30, glueSquash: 31, glueRelease: 32, wallOn: 40, wallCeiling: 41,
};

export const NV = {
  lfoRate: 10, lfoDelay: 11, dcoLfo: 12, pwm: 13, saw: 14, pulse: 15, sub: 16, noise: 17, hpf: 18, cut: 19, res: 20,
  env: 21, vcfLfo: 22, kbd: 23, vca: 24, level: 25, A: 26, D: 27, S: 28, R: 29, chorus: 30,
};

// Call names by number, for scheduled calls. Same order as
// pulsar_engine::calls::NAMES; append only.
export const CALL_NAMES = [
  'set_param', 'set_drum_voice', 'set_drum_step', 'set_length', 'select_bank', 'set_mode',
  'set_section', 'set_song_length', 'set_song_entry', 'trigger_section', 'drum_trigger',
  'set_bass_step', 'bass_audition', 'set_chord_step', 'chord_note_on', 'chord_note_off', 'start', 'stop',
  'set_orbit_step', 'orbit_key_on', 'orbit_key_off',
];

const TAURI = typeof window !== 'undefined' && window.__TAURI__ && window.__TAURI__.core ? window.__TAURI__ : null;

export class Engine {
  constructor() {
    this.native = !!TAURI;
    /** Called with (name, args) for every call sent while set (take recording). */
    this.tap = null;
    // The last step report: song position `pos` at time `t` (engine.now()).
    this.raw = null;
    this.lat = 0;
    this.sending = Promise.resolve();
    this.ctx = null;
    this.node = null;
    this.ready = false;
    this.queue = [];
    this.out = [];
    this.onStep = () => {};
    this.onMeters = () => {};
    this.onStatus = () => {};
  }

  /** Start the engine: native in the Mac app, otherwise the wasm worklet. */
  async boot() {
    return this.native ? this.bootNative() : this.bootWorklet();
  }

  async bootNative() {
    let info;
    try {
      info = await TAURI.core.invoke('engine_info');
    } catch (e) {
      this.onStatus(false, 'Audio output failed: ' + e);
      return;
    }
    await TAURI.event.listen('pulsar://status', (ev) => this.status(ev.payload, performance.now() / 1000));
    this.lat = (info.bufferFrames || 512) / info.sampleRate;
    this.ready = true;
    if (this.queue.length) this.send(this.queue.splice(0));
    const buf = info.bufferFrames ? ` · ${info.bufferFrames}-frame buffer` : '';
    this.onStatus(true, `Native engine on ${info.device} · ${info.sampleRate} Hz${buf}`);
  }

  /** A status message from either backend. `now` is when it arrived (native). */
  status(m, now) {
    if (m.t === 'step') {
      this.raw = m.n < 0 ? null : { pos: m.pos, t: this.native ? now : m.at, bpm: m.bpm };
      this.onStep(this.native ? { ...m, at: now } : m);
    }
    else if (m.t === 'meters') this.onMeters(m.m);
  }

  /** Send a batch of calls, in order. */
  send(batch) {
    // A NaN would become null in JSON and the native side would refuse the
    // whole batch, so calls with a bad number are dropped here, one by one.
    const ok = batch.filter((m) => m.a.every((x) => Number.isFinite(+x)));
    if (ok.length < batch.length) console.warn(`Dropped ${batch.length - ok.length} call(s) with a bad number`);
    if (!this.native) { this.node.port.postMessage(ok); return; }
    const b = ok.map((m) => [m.f, m.a.map(Number)]);
    // Chain the invokes so batches can't overtake each other.
    this.sending = this.sending.then(() => TAURI.core.invoke('engine_calls', { batch: b }))
      .then((bad) => { if (bad) console.warn(`Engine rejected ${bad} call(s)`); })
      .catch((e) => console.error('Engine call failed:', e));
  }

  /** Load the wasm and worklet. Needs no user gesture; audio starts on resume(). */
  async bootWorklet() {
    let bytes;
    try {
      const r = await fetch('engine.wasm');
      if (!r.ok) throw new Error('HTTP ' + r.status);
      bytes = await r.arrayBuffer();
      await WebAssembly.compile(bytes);
    } catch (e) {
      this.onStatus(false, 'Engine failed to load: ' + e.message);
      return;
    }
    try {
      this.ctx = new (window.AudioContext || window.webkitAudioContext)({ latencyHint: 'interactive' });
      await this.ctx.audioWorklet.addModule('worklet.js');
    } catch (e) {
      this.onStatus(false, 'Audio worklet failed: ' + e.message);
      return;
    }
    this.node = new AudioWorkletNode(this.ctx, 'pulsar-engine', {
      numberOfInputs: 0,
      outputChannelCount: [2],
      processorOptions: { wasm: bytes },
    });
    this.node.connect(this.ctx.destination);
    this.node.onprocessorerror = () => this.onStatus(false, 'Engine stopped with an error');
    await new Promise((resolve) => {
      this.node.port.onmessage = (ev) => {
        const m = ev.data;
        if (m.t === 'ready') {
          this.ready = true;
          if (this.queue.length) this.send(this.queue.splice(0));
          this.onStatus(true, 'Rust engine running on the audio thread');
          resolve();
        } else if (m.t === 'error') {
          this.onStatus(false, 'Engine error: ' + m.msg);
          resolve();
        } else {
          this.status(m);
        }
      };
    });
  }

  /** Calls are batched and sent once per task, so pushing a whole song is one message. */
  call(f, ...a) {
    if (this.tap) this.tap(f, a);
    const m = { f, a };
    if (!this.ready) { this.queue.push(m); return; }
    if (!this.out.length) queueMicrotask(() => this.send(this.out.splice(0)));
    this.out.push(m);
  }

  /**
   * Run `fn` and return the calls it makes as `[name, args]` instead of
   * sending them: the studio described as engine calls, for mixdown.
   */
  capture(fn) {
    const list = [];
    this.call = (f, ...a) => { list.push([f, a.map(Number)]); };
    try { fn(); } finally { delete this.call; }
    return list;
  }

  /**
   * Where the engine is now, in 16th steps since Start (unswung grid),
   * estimated from the last step report; -1 when stopped.
   */
  position() {
    const r = this.raw;
    if (!r || !(r.pos >= 0)) return -1;
    const ahead = (this.now() - r.t) * r.bpm / 15;
    return r.pos + Math.min(Math.max(ahead, 0), 4);
  }

  /** Apply call `f` with args `a` when the song reaches position `at`. */
  schedule(at, f, a) {
    const id = CALL_NAMES.indexOf(f);
    if (id < 0) return;
    const args = [...a.map(Number), ...Array(13).fill(0)].slice(0, 13);
    this.call('schedule', at, id, ...args);
  }

  param(unit, id, v) {
    this.call('set_param', unit, id, +v);
  }

  async resume() {
    if (this.ctx && this.ctx.state !== 'running') await this.ctx.resume();
  }

  /** The clock step times are measured on, in seconds. */
  now() {
    if (this.native) return performance.now() / 1000;
    return this.ctx ? this.ctx.currentTime : 0;
  }

  /** Seconds from a step being reported to it being heard. */
  latency() {
    if (this.native) return this.lat;
    return this.ctx ? (this.ctx.outputLatency || 0) + (this.ctx.baseLatency || 0) : 0;
  }
}
