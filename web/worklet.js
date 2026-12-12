// Pulsar engine AudioWorklet.
//
// Receives the compiled engine as bytes in processorOptions, instantiates it
// synchronously (allowed off the main thread), and calls the Rust `process`
// export once per 128-frame render quantum. The UI talks to it over the port:
//   main → worklet: {t:'param', id, v} | {t:'step', i, s:[note,oct,acc,slide,gate]} | {t:'len', n} | {t:'start'} | {t:'stop'}
//   worklet → main: {t:'ready'} | {t:'error', msg} | {t:'step', i}

class PulsarEngine extends AudioWorkletProcessor {
  constructor(options) {
    super();
    this.ok = false;
    this.last = -2;
    try {
      const mod = new WebAssembly.Module(options.processorOptions.wasm);
      this.e = new WebAssembly.Instance(mod, {}).exports;
      this.e.init(sampleRate);
      this.bindOut();
      this.ok = true;
      this.port.postMessage({ t: 'ready' });
    } catch (err) {
      this.port.postMessage({ t: 'error', msg: String(err && err.message || err) });
    }
    this.port.onmessage = (ev) => this.onMessage(ev.data);
  }

  bindOut() {
    this.buf = this.e.memory.buffer;
    this.out = new Float32Array(this.buf, this.e.out_ptr(), 128);
  }

  onMessage(m) {
    if (!this.ok) return;
    const e = this.e;
    switch (m.t) {
      case 'param': e.set_param(m.id, m.v); break;
      case 'step': e.set_step(m.i, m.s[0], m.s[1], m.s[2], m.s[3], m.s[4]); break;
      case 'len': e.set_length(m.n); break;
      case 'start': e.start(); break;
      case 'stop': e.stop(); break;
    }
  }

  process(_inputs, outputs) {
    if (!this.ok) return true;
    const out = outputs[0];
    const frames = out[0].length;
    this.e.process(frames);
    if (this.e.memory.buffer !== this.buf) this.bindOut();
    for (let c = 0; c < out.length; c++) out[c].set(frames === 128 ? this.out : this.out.subarray(0, frames));
    const s = this.e.current_step();
    if (s !== this.last) {
      this.last = s;
      this.port.postMessage({ t: 'step', i: s });
    }
    return true;
  }
}

registerProcessor('pulsar-engine', PulsarEngine);
