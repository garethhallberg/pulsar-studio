// The UI's handle on the Rust engine in the AudioWorklet.
//
// Mirrors the engine's ids (crates/pulsar-engine/src/lib.rs). Calls made
// before the engine is ready are queued and sent once it is, so units can
// push their state as soon as they're built.

export const UNIT = { p16: 0, v9: 1, sq: 2, nv: 3, global: 255 };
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

export class Engine {
  constructor() {
    this.ctx = null;
    this.node = null;
    this.ready = false;
    this.queue = [];
    this.out = [];
    this.onStep = () => {};
    this.onMeters = () => {};
    this.onStatus = () => {};
  }

  /** Load the wasm and worklet. Needs no user gesture; audio starts on resume(). */
  async boot() {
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
          if (this.queue.length) this.node.port.postMessage(this.queue.splice(0));
          this.onStatus(true, 'Rust engine running on the audio thread');
          resolve();
        } else if (m.t === 'error') {
          this.onStatus(false, 'Engine error: ' + m.msg);
          resolve();
        } else if (m.t === 'step') {
          this.onStep(m);
        } else if (m.t === 'meters') {
          this.onMeters(m.m);
        }
      };
    });
  }

  /** Calls are batched and sent once per task, so pushing a whole song is one message. */
  call(f, ...a) {
    const m = { f, a };
    if (!this.ready) { this.queue.push(m); return; }
    if (!this.out.length) queueMicrotask(() => this.node.port.postMessage(this.out.splice(0)));
    this.out.push(m);
  }

  param(unit, id, v) {
    this.call('set_param', unit, id, +v);
  }

  async resume() {
    if (this.ctx && this.ctx.state !== 'running') await this.ctx.resume();
  }

  /** Seconds of output latency, if the browser reports it. */
  latency() {
    return this.ctx ? (this.ctx.outputLatency || 0) + (this.ctx.baseLatency || 0) : 0;
  }
}
