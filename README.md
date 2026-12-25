# Pulsar Studio

Pulsar Native is a Mac music studio with six instruments, a mixer and a song arranger. SwiftUI runs the interface. Rust runs the instruments, clock and effects on Core Audio.

Start with the [illustrated guide](docs/native/guide.md) or choose **Help → Pulsar Native Tutorials**. The [SwiftUI roadmap](docs/swiftui-roadmap.md) tracks remaining work.

Choose **Help → Whole Tracks — Learn by Listening** to [play four recordings](docs/native/whole-tracks.html), jump to musical cues and download each arrangement for editing.

## Build

Use macOS 14 or later, Xcode with Swift 6 and a Rust toolchain. From the repository root run

```sh
app/squelch/build.sh
open "target/Pulsar Native.app"
```

The build signs the app locally, runs offline audio checks at 44.1 and 48 kHz, checks song compatibility against the examples in [songs](songs/) and renders panel previews in `target/`. Run the Rust tests and lints separately.

```sh
cargo test --release
cargo clippy --release --workspace --all-targets -- -D warnings
```

### Native checks

Run from the repository root after building. The default build runs the offline suites and captures panel images. Each suite reports a pass or a failure. Failed expectations include the source line and leave the remaining suites running. The process exits with 1 for a failed suite or 2 for an unknown selection.

```sh
native="target/Pulsar Native.app/Contents/MacOS/PulsarNative"
"$native" --check all
"$native" --check session
"$native" --check save
"$native" --check takes
"$native" --check export --songs songs
"$native" --check modular
"$native" --check songs --songs songs
"$native" --check snapshots --snapshot target/squelch-panel.png
```

Other selections include `windows`, `rack-layout`, `clock`, `arrangement`, `vector`, `nova`, `orbit`, `squelch`, `mixer` and `glass-harbour`. The optional `large-save` and `live-save` checks write a temporary 115 MB song. Only `live-save` opens the real audio output, with a silent clock and no triggered notes.

## Getting started

Use **⌘0** for Studio, **⌘1–5** for the drum machines and synths, **⌘6** for Modular, **⌘7** for Mixer and **⌘8** for Song. Space starts and stops playback. Closing an instrument window leaves it playing.

Click **Record** in Studio to [capture a performance](docs/native/guide.md#record-a-performance). Press **Stop**, then **Start** to replay the take. **Play Take** switches recorded moves on or off.

Choose **File → Export Audio…** (**⇧⌘E**) to [make a stereo WAV](docs/native/guide.md#export-a-stereo-wav) from the recorded take, song order, panel patterns or a set number of bars in the current mode. Export runs in the background.

## What's in the rack

| Unit | Style | Engine |
|---|---|---|
| Pulsar-16 | 808-style drums | `kits::KIT_808` played by `drums::Hit` |
| Vector-9 | 909-style drums | `kits::KIT_909` played by `drums::Hit` |
| Squelch-03 | 303-style bass | `voice303::Voice303` |
| Nova-6 | Juno-style chords | `juno::Juno` (6 voices) + `chorus::Chorus` |
| Orbit-1 | SH-101-style monosynth | `orbit::Orbit` |
| Modular | Patchable teaching case | `pulsar_engine::modular` |

Try [Seven Steps](songs/Seven%20Steps.pulsar.json) or [Roadside](songs/Roadside.pulsar.json). The [Modular lessons](docs/native/guide.md#modular-1-hear-one-cable) explain how to patch a voice. The [sample lesson](docs/native/guide.md#play-a-recording) shows how to trigger your own recording.

## Song files

Open a version 1 `.pulsar.json` file with **⌘O**. Use **⇧⌘S** to save a variation or **⌘S** to update the original. Choose **File → Return to Local Session** to resume your previous local patterns. The 128 MiB song limit includes embedded recordings.

**Moving from the previous app?** Save any work held only in its local session as a song in that app first. Native keeps its own local session. It reads and replays version 1 takes. Separate stem export is still pending. The previous interface is available in Git history at `65afebe`. The [older tutorials](docs/tutorials.md) describe that version.

## How it fits together

- `app/squelch/` contains the SwiftUI windows, shared Studio state, song reader and writer, offline checks and build script. `Squelch.h` and `src/lib.rs` connect Swift to Rust.
- `crates/pulsar-dsp` provides voices and effects. `pulsar-seq` runs the clock and patterns. `pulsar-engine` handles the instruments, mixer, arrangement and timed calls. `pulsar-native` hosts Core Audio and offline rendering.
- `tools/render/` contains the offline renderer and engine integration tests. Run `cargo run -p pulsar-render --release -- acid.wav 16` for a 16-second demo.
- The native guides live in `docs/native/guide.md` and `docs/native/whole-tracks.md`. The listening guide also includes lessons 28–31 from `docs/tutorials.md`. After editing, run `python3 tools/tutorials.py` with Python-Markdown installed, then rebuild the app.

### How the kits are tuned

The 808-style and 909-style kits are tables of `DrumSpec` in `kits.rs`, tuned
from published analyses of the original circuits (TR-808 service notes; Gordon
Reid's *Synth Secrets*; Werner, Abel and Smith's CCRMA papers on the 808 bass
drum and cymbal). The key differences they capture:

- 808: bridged-T resonators that ring and decay on their own, so pitches barely
  sweep. Kick ~56 Hz, snare ~238/476 Hz, toms 90/135/185 Hz, cowbell 540/800 Hz
  through ~2.64 kHz, cymbal metal split into ~3.4 kHz and ~7 kHz bands.
- 909: a hard-swept, waveshaped kick (~330 → ~55 Hz) with click and drive; a
  180/330 Hz snare with brighter noise; hats, crash and ride synthesised and
  crushed to 6 bits at ~30 kHz to echo the original's 6-bit cymbal samples.

## Engine rules

- No allocation, locks, I/O or logging in the audio path.
- Every processor: `new()` (const), `prepare(sample_rate)`, then `tick()` per sample.
- UI parameters arrive normalised 0..1 and are smoothed inside the engine.
- The clock lives in the engine; the UI never schedules notes.
- NaN and infinity never get in: `Call::parse` rejects them, `set_param`
  ignores them and `math::clamp` maps NaN to the low end. One NaN in a filter
  or delay line would silence the whole output for good.
- Large buffers (tape echo, reverb) are initialised in place (`init_at`).
  Use `pulsar_render::new_engine()`, which builds one on the heap
  the same way (the engine is about 1.4 MB, too big for a thread's stack).

## Performance

16 s of the full groove through the mixer, echo and reverb renders in about
1.7 s natively on a two-core 2.1 GHz Xeon cloud VM (about 11% of real time).
Run `cargo run -p pulsar-render --release -- acid.wav 16` to see the figure on
your own machine.

## Design

See [design notes](docs/design.md) and [future development](docs/future-dev.md).
