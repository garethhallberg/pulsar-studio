# Pulsar

A studio of Roland-inspired hardware clones for the Mac, synthesised in Rust.
The engine compiles to WebAssembly and runs in the browser's AudioWorklet
today; the same crates are meant to drive a native Mac app later.

Live rack: [Pulsar Studio Rack](https://claude.ai/artifact/T1AA48MdSvFNx8sQFXT4tM) ·
engine spike: [Pulsar Engine Test](https://claude.ai/artifact/Gvnp6Ptjj81LV8wM5UmxfV)

## What's in the rack

| Unit | Style | Engine |
|---|---|---|
| Pulsar-16 | 808-style drums | `kits::KIT_808` played by `drums::Hit` |
| Vector-9 | 909-style drums | `kits::KIT_909` played by `drums::Hit` |
| Squelch-03 | 303-style bass | `voice303::Voice303` |
| Nova-6 | Juno-style chords | `juno::Juno` (6 voices) + `chorus::Chorus` |

All four run on one sample-accurate clock inside the engine. Each loops its own
pattern length (1–16 in the UI, up to 64 in the engine), so lines of different
lengths phase against each other.

## Layout

```
crates/
  pulsar-dsp/     no_std DSP: PolyBLEP oscillators, ZDF ladder, state-variable
                  filter, envelopes (decay, amp, ADSR), noise, smoothing;
                  drum synthesis (drums.rs) and the kit tables (kits.rs);
                  the 303-style voice; the Juno-style polysynth and chorus
  pulsar-seq/     no_std sequencing: clock with swing; note, drum and chord
                  patterns; arpeggiator modes
  pulsar-engine/  no_std engine: the four units, the master, and the flat
                  parameter/step API the UI drives
  pulsar-wasm/    extern "C" exports over the engine for the AudioWorklet
tools/
  render/         offline renderer to WAV, plus the engine integration tests
  bundle.py       copies web/ into dist/ for serving or publishing
web/
  studio/         the rack: index.html, studio.css, app.js, engine.js (worklet
                  client), ui.js (knobs, faders, unit shell), songs.js,
                  units/{drums,bass,nova}.js, worklet.js, engine.wasm
  engine-test/    the original spike page (frozen, with its own wasm)
```

## Build

```sh
rustup target add wasm32-unknown-unknown   # once
cargo test --release                       # 19 tests across clock, patterns, every drum voice, bass, chords, mixing
./build-wasm.sh                            # → web/studio/engine.wasm (~68 KB, no imports)
python3 tools/bundle.py                    # → dist/
cd dist/studio && python3 -m http.server   # an AudioWorklet needs http, not file://
```

Listen offline (renders the "Acid house" groove, stereo):

```sh
cargo run -p pulsar-render --release -- acid.wav 16
```

If `rustup target add` can't download, put the Rust library source in the
sysroot and run `BUILD_STD=1 ./build-wasm.sh`, which builds `core` from source.

## How it fits together

- **Engine API** (`pulsar-engine`): `set_param(unit, id, value)`,
  `set_drum_step`, `set_drum_voice`, `drum_trigger`, `set_bass_step`,
  `bass_audition`, `set_chord_step`, `chord_note_on/off`, `start`, `stop`,
  `current_step`. Unit and parameter ids are in `lib.rs` and mirrored in
  `web/studio/engine.js`.
- **Worklet**: receives the wasm bytes, instantiates them, calls
  `process(128)` per render quantum and copies left/right out of linear memory.
  UI messages are `{f: '<export>', a: [args]}`, checked against a whitelist.
  It posts the global step back; each unit shows `step % its length`.
- **UI**: one module per box. Each unit pushes its full state to the engine on
  load and sends single changes as they happen. State is kept in
  `localStorage` under `pulsarStudio`.

## Engine rules

- No allocation, locks, I/O or logging in the audio path.
- Every processor: `new()` (const), `prepare(sample_rate)`, then `tick()` per sample.
- UI parameters arrive normalised 0..1 and are smoothed inside the engine.
- The clock lives in the engine; the UI never schedules notes.

## Performance

16 s of the full four-unit groove renders in about 0.73 s natively on a slow
two-core cloud VM (about 4.6% of real time). Expect a fraction of that on an
M1 Pro.

## Design

See `pulsar-studio-design.md` in the Music Studio project for the plan:
rack, mixer and song views; stompbox pedals; sections-based song mode; take
recording and mixdown; the desktop app.
