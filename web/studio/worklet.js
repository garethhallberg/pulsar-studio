// Pulsar engine AudioWorklet: hosts the Rust engine (WebAssembly) on the
// audio thread.
//
// The engine arrives as bytes in processorOptions and is instantiated here,
// synchronously, off the main thread. Each render quantum calls the Rust
// `process` export and copies the left and right blocks out of linear memory.
//
// Messages from the UI are calls: {f: '<export name>', a: [args]}. Only the
// engine's own setter exports are allowed. Back to the UI go {t:'ready'},
// {t:'error', msg}, {t:'step', n, pb, sp, q, bpm} (the global step, -1 when
// stopped; the bank each unit plays, packed four bits each (15 = none); the song position;
// the queued live section; the clock's tempo) and
// {t:'meters', m} about 30 times a second (peaks per channel, master, and
// compressor/limiter gain reduction).

const CALLABLE = new Set([
  'set_param', 'set_drum_voice', 'set_drum_step', 'drum_trigger', 'set_bass_step', 'bass_audition',
  'set_chord_step', 'chord_note_on', 'chord_note_off', 'start', 'stop',
  'set_length', 'select_bank', 'set_mode', 'set_section', 'set_song_length', 'set_song_entry', 'trigger_section',
  'schedule', 'set_orbit_step', 'orbit_key_on', 'orbit_key_off',
]);

class PulsarEngine extends AudioWorkletProcessor {
  constructor(options) {
    super();
    this.ok = false;
    this.last = -2;
    this.blocks = 0;
    try {
      const mod = new WebAssembly.Module(options.processorOptions.wasm);
      this.e = new WebAssembly.Instance(mod, {}).exports;
      this.e.init(sampleRate);
      this.bind();
      this.ok = true;
      this.port.postMessage({ t: 'ready' });
    } catch (err) {
      this.port.postMessage({ t: 'error', msg: String((err && err.message) || err) });
    }
    this.port.onmessage = (ev) => {
      const batch = Array.isArray(ev.data) ? ev.data : [ev.data];
      for (const m of batch) this.call(m);
    };
  }

  bind() {
    this.buf = this.e.memory.buffer;
    this.l = new Float32Array(this.buf, this.e.out_l_ptr(), 128);
    this.r = new Float32Array(this.buf, this.e.out_r_ptr(), 128);
  }

  call(m) {
    if (!this.ok || !m || !CALLABLE.has(m.f)) return;
    this.e[m.f](...(m.a || []));
  }

  process(_inputs, outputs) {
    if (!this.ok) return true;
    const out = outputs[0];
    const n = out[0].length;
    const pos = this.e.position(); // song position at the start of this block
    this.e.process(n);
    if (this.e.memory.buffer !== this.buf) this.bind();
    out[0].set(n === 128 ? this.l : this.l.subarray(0, n));
    if (out[1]) out[1].set(n === 128 ? this.r : this.r.subarray(0, n));
    if (++this.blocks >= 12) {
      this.blocks = 0;
      const n = this.e.meter_count();
      const m = new Float32Array(this.e.memory.buffer, this.e.take_meters(), n).slice();
      this.port.postMessage({ t: 'meters', m });
    }
    const s = this.e.current_step();
    if (s !== this.last) {
      this.last = s;
      const e = this.e;
      this.port.postMessage({ t: 'step', n: s, at: currentTime, pos, pb: e.playing_banks() >>> 0, sp: e.song_position(), q: e.queued_section(), bpm: e.tempo() });
    }
    return true;
  }
}

registerProcessor('pulsar-engine', PulsarEngine);
