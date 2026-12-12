# Pulsar

A studio of Roland-inspired hardware clones for the Mac, synthesised in Rust.
The sound engine compiles to WebAssembly and runs in the browser's AudioWorklet
today; the same crates are meant to drive a native Mac app later.

This first cut is the **engine spike**: a 303-style acid bass voice and a
sample-accurate step clock, proven end to end in a claude.ai artifact.

Live test page: [Pulsar Engine Test](https://claude.ai/artifact/Gvnp6Ptjj81LV8wM5UmxfV)

## Layout

```
crates/
  pulsar-dsp/    no_std DSP: PolyBLEP oscillator, ZDF ladder filter, envelopes,
                 parameter smoothing, the 303-style voice
  pulsar-seq/    no_std sequencing: sample-accurate clock with swing, patterns
                 of 1–64 steps (odd lengths phase against each other)
  pulsar-wasm/   Engine (clock + pattern + voice) and its extern "C" exports
                 for the AudioWorklet; std on native, no_std on wasm32
tools/
  render/        offline renderer to WAV, plus the engine integration tests
  bundle.py      builds dist/ for publishing
web/
  index.html     test page: knobs, steps, A/B against the old JS voice,
                 live spectrum, CPU benchmark, diagnostics
  worklet.js     AudioWorkletProcessor that hosts the engine
  engine.wasm    build output (committed so the page works without a toolchain)
```

## Build

```sh
rustup target add wasm32-unknown-unknown   # once
cargo test --release                       # 11 tests: clock, swing, stability, clicks, rests, odd lengths…
./build-wasm.sh                            # → web/engine.wasm (~12 KB, no imports)
python3 tools/bundle.py                    # → dist/ (index.html with fallbacks, worklet.js, engine.wasm)
```

Listen offline:

```sh
cargo run -p pulsar-render --release -- acid.wav 16
```

Serve the page locally (an AudioWorklet needs http, not file://):

```sh
cd dist && python3 -m http.server 8000   # then open http://localhost:8000
```

If `rustup target add` can't download (restricted networks), put the Rust
library source in the sysroot and run `BUILD_STD=1 ./build-wasm.sh`, which
builds `core` from source.

## How the browser side works

1. The page fetches `engine.wasm` and compiles it (falls back to a copy
   embedded in the page).
2. It loads `worklet.js` with `audioWorklet.addModule` (falls back to a blob
   or data URL of an embedded copy).
3. The wasm bytes go to the worklet in `processorOptions`; the worklet
   instantiates them synchronously and calls `process(128)` for each render
   quantum, copying 128 floats out of linear memory at `out_ptr()`.
4. UI → engine messages: `param`, `step`, `len`, `start`, `stop`.
   Engine → UI: `ready`, `error`, `step` (playhead).

No wasm-bindgen: the exports are plain `extern "C"` functions, which keeps the
worklet free of glue code (the worklet scope lacks APIs that glue expects).

## Engine rules

- No allocation, locks, I/O or logging in the audio path.
- Every processor: `new()` (const), `prepare(sample_rate)`, then `tick()` per sample.
- UI parameters arrive normalised 0..1 and are smoothed inside the engine.
- The clock lives in the engine; the UI never schedules notes.

## Results from the spike (12 December 2026)

- Runs in the real artifact viewer: WebAssembly and the AudioWorklet both load
  from the artifact's own files.
- 16 s of audio renders in ~150–170 ms on a slow two-core cloud VM, native and
  wasm alike: about 1% of real time for one voice. Expect far less on an M1 Pro.
- The browser's built-in nodes benchmark about the same; the gain from Rust is
  control (our own filter, accent circuit and clock) and portability, at no cost.

## Design

See `pulsar-studio-design.md` in the Music Studio project for the full plan:
rack, mixer and song views; stompbox pedals; sections-based song mode; take
recording and mixdown; the desktop app.
