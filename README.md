# Pulsar

A studio of Roland-inspired hardware clones for the Mac, synthesised in Rust.
It is a **Mac app** (Tauri): the studio UI in a native window, the engine
running natively on Core Audio. (It began as a browser rack with the engine
in WebAssembly; that version was retired on 14 December 2026.)

**[Tutorials](docs/tutorials.md)**: thirty-two of them, from a first 808 beat to whole tracks

**[Your first cables](docs/first-cables.html)** · [Markdown edition](docs/first-cables.md) — four independent patches from an empty case, with audio comparisons and help tracing silence.

**[Modular workshop](docs/modular-workshop.html)** · [Markdown edition](docs/modular-workshop.md) — learn to write a reply to a riff, arrange [Undertow](songs/Undertow.pulsar.json) and perform [Undertow Hour](songs/Undertow%20Hour.pulsar.json) with the case and Pulsar-16.

More docs: [design and roadmap](docs/design.md) · [modular case](docs/modular.md) · [future development](docs/future-dev.md) ·
[AGENTS.md](AGENTS.md) (how to build, test and change the code safely)

Open [the offline guide](docs/tutorials.html) in a browser alongside the Mac app. After editing a guide in Markdown, run `python3 tools/tutorials.py` with Python-Markdown installed to refresh the offline pages.

## Pulsar Native — SwiftUI migration

The [SwiftUI roadmap](docs/swiftui-roadmap.md) tracks the migration to native windows, including song compatibility and arrangement editing.

On macOS 14 or later with Xcode, Swift 6, Rust and Node.js installed, run `app/squelch/build.sh` and then `open "target/Pulsar Native.app"`. The build runs the offline checks at 44.1 and 48 kHz and renders previews of the launcher, instruments and an expanded Modular rack in `target/`. Choose **Help → Pulsar Native Tutorials** for the illustrated [native guide](docs/native/guide.md), including a practice recording. Press **⌘O** to open a version 1 song, **⇧⌘S** to save a copy and **⌘S** to save edits. Use **⌘8** to edit sections, arrange the song and cue sections live. Press **⌘2** for Vector-9, **⌘4** for Nova-6 or **⌘5** for Orbit-1. Press **⌘7** to mix all seven channels, edit inserts and master effects, and monitor loudness. Native plays all six instruments and preserves recorded takes for the full studio. Choose **File → Return to Local Session** to resume your previous local patterns.

## What's in the rack

| Unit | Style | Engine |
|---|---|---|
| Pulsar-16 | 808-style drums | `kits::KIT_808` played by `drums::Hit` |
| Vector-9 | 909-style drums | `kits::KIT_909` played by `drums::Hit` |
| Squelch-03 | 303-style bass | `voice303::Voice303` |
| Nova-6 | Juno-style chords | `juno::Juno` (6 voices) + `chorus::Chorus` |
| Orbit-1 | SH-101-style monosynth | `orbit::Orbit` |
| Modular | Patchable teaching case | `pulsar_engine::modular` |

On rail 6, Sample A and B play one-shots or loops from your own recordings. Try [Trigger a passing car](docs/first-cables.md#trigger-a-passing-car) or open [Roadside](songs/Roadside.pulsar.json). Each song can carry two mono clips of up to 15 minutes each.

Start with [Your first patch](docs/tutorials.md#tutorial-16-your-first-patch) or open [Seven Steps](songs/Seven%20Steps.pulsar.json) and choose Modular (⌘4). [Tutorial 17](docs/tutorials.md#tutorial-17-conducting-a-sequence) covers Conductor-8 and [Tutorial 18](docs/tutorials.md#tutorial-18-read-the-oscilloscope) covers the scope. [Tutorial 19](docs/tutorials.md#tutorial-19-a-whole-track-boxes-and-case-together) builds a whole track with the boxes and the case together. [Tutorials 20–23](docs/tutorials.md#tutorial-20-catch-a-voltage) turn noise into a melody with **Steps**, **Tuned** and **Glide**.

[Tutorials 24–27](docs/tutorials.md#tutorial-24-combine-rhythms-with-logic) use **Crossbeat**, **Phrases**, **Drift** and **Berlin** to combine gates, switch phrases and shape voltages on rail 6.

Choose **Modular → Edit layout** to move panels, add rails and duplicate voice modules. **Show wired** keeps just the connected modules and Output. Save a case separately from the song with **My patches**. See [Arrange your case](docs/tutorials.md#arrange-your-case).

Open [The Machine Composes](songs/The%20Machine%20Composes.pulsar.json) and press **Start** to hear two modular voices trade phrases over 16 bars. [Follow the patch](docs/tutorials.md#the-machine-composes) and try a different seed.

All six run on one sample-accurate clock inside the engine. Each loops its own
pattern length (1–16 steps in the UI, 1–64 for Orbit-1), so lines of different
lengths phase against each other.

### Squelch-03

The [bass voice](docs/design.md#squelch-03-voice-revision--15-december-2026) uses a four-pole diode ladder model. Reso also shapes how quickly the accent opens the filter. Try [Tutorial 3](docs/tutorials.md#tutorial-3-squelch-03-an-acid-bass-line) to hear repeated accents, then play [One More Turn](songs/One%20More%20Turn.pulsar.json) in the mix.

### Orbit-1

An SH-101-style monosynth for leads and melodies. One oscillator phase drives
the saw, the pulse and the sub (a flip-flop divider: one octave down, two down,
or two down at 25% width), mixed with noise on sliders, into the ladder filter
(cutoff, resonance, envelope, LFO, keyboard follow) and an amp that follows the
ADSR or the gate. The LFO is triangle, square, random (sample and hold) or
noise, for vibrato, filter movement and pulse-width modulation (PWM can also
follow the envelope). Range 16'/8'/4'/2'; portamento off, on, or auto (glides
only between tied or overlapping notes). Its sequencer runs up to 64 steps,
shown 16 at a time with page buttons that follow the playhead; a step holds a
note, an octave, an accent and a tie. Six patches: Classic lead, Square lead,
PWM lead, Acid lead, Sub bass and Noise sweep.

The computer keyboard plays whichever synth (Nova-6 or Orbit-1) was clicked
last; a **⌨ Keys** badge shows which. Orbit-1's live keys use last-note
priority, so overlapping notes glide in auto portamento.

**Arpeggiator, Hold and key transpose**, as on the SH-101:

- **Arp** (Up, Up and down, Down, Random; 1/4 to 1/32; 1–3 octaves) plays the
  keys held in time. With the transport running it takes over from the
  pattern while keys are down and waits for the clock; stopped, it runs on its
  own at the current tempo.
- **Hold** keeps released keys sounding (and arpeggiating) until a new key
  goes down with none held; turning it off lets go.
- **Transpose** (±24 semitones) shifts every pattern note. With **Key
  transpose** on, the keys set it instead of playing: C is no shift, G is +7.
  These are ordinary parameters (35–39), so takes record them and songs save them.

Adding a fifth box changed a few interfaces: sections carry five banks and
fills (the four-bank form still parses, with Orbit-1 sitting out), playing
banks are reported four bits per unit (15 = none), there are five mixer
strips, and songs saved before Orbit-1 open with it empty.

They feed a **mixer** (`pulsar-engine::mixer`): a strip per unit with 3-band EQ,
constant-power pan, fader, mute, solo, two post-fader sends and a peak meter;
two send pedals (**Tape Echo**, tempo-synced with wow, flutter and saturating
feedback; **Hall**, a Freeverb-style stereo reverb); and a master chain of
**Glue** (bus compressor: stepped attack and ratio, soft knee, auto release,
a kick-safe detector high-pass and a parallel Mix) and **Wall** (look-ahead
true-peak limiter, −1 dBTP by default). A BS.1770 / EBU R128 loudness meter
reads the master after Wall, Export Audio can master to a loudness target,
and every strip has **Duck** keyed by kicks or case gates, **Drive** and
four reorderable **Squeeze** inserts. Export a stereo mix or seven aligned
dry or mastered stems. See [docs/mastering.md](docs/mastering.md).

### Banks, sections and songs

Each unit has eight pattern banks, A–H, each with its own length. Copy and
Paste move a bank between slots (or between the two drum boxes). The engine's
`song` module decides which bank each unit plays, in one of three modes:

- **Pattern**: each unit loops the bank chosen on its panel; a change waits for
  the next bar line.
- **Song**: a list of **sections** plays in order and loops. A section has a
  length in bars, a bank per unit (or none, to sit out), an optional fill bank
  for its last bar, mutes, Echo/Hall on or off, and an optional tempo.
- **Live**: a section loops until another is cued; the switch happens at the
  next bar line. Record appends each section played to the song order.

Bar lines are every 16 steps of the global clock, and each unit's position is
the global step modulo its bank's length, so odd-length patterns keep phasing
across section changes.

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

## Layout

```
crates/
  pulsar-dsp/     no_std DSP: PolyBLEP oscillators, ZDF ladder, state-variable
                  filter, envelopes (decay, amp, ADSR), noise, smoothing;
                  drum synthesis (drums.rs) and the kit tables (kits.rs);
                  the 303-style voice; the Juno-style polysynth and chorus;
                  the SH-101-style monosynth (orbit.rs)
  pulsar-seq/     no_std sequencing: clock with swing; note, drum and chord
                  patterns; arpeggiator modes
  pulsar-engine/  no_std engine: the six units with 8 banks each, the mixer,
                  sections and song/live modes (song.rs), and the flat
                  parameter/step API the UI drives
  pulsar-native/  the engine on the system audio output (cpal → Core Audio):
                  call queue in, step/meter reports out; `Renderer` is the
                  device-free part, used by the tests and examples
app/
  src-tauri/      the Mac app: Tauri shell showing web/studio, with
                  `engine_calls` / `engine_info` commands and
                  `pulsar://status` events; own Cargo workspace
tools/
  render/         offline renderer to WAV, plus the engine integration tests
  test_songfile.mjs  Node tests for the song file format
web/
  studio/         the app's UI: index.html, studio.css, app.js, engine.js
                  (native engine client), ui.js (knobs, faders, unit shell, banks), mixer.js,
                  song.js (Song view), songs.js (grooves), songfile.js
                  (file format), doc.js (New/Open/Save, unsaved changes),
                  export.js (Export Audio), take.js (take recording),
                  units/{drums,bass,nova,orbit,modular,conductor}.js
songs/            example songs (.pulsar.json), checked by the songfile tests
docs/             design.md (decisions, roadmap), modular.md (case design), tutorials.md
AGENTS.md         working rules for changing the code
```

## The Mac app

Once:

```sh
xcode-select --install                        # Apple's command-line tools, if not already there
cargo install tauri-cli --version "^2" --locked
```

Run it while developing, or build the `.app` and a `.dmg`:

```sh
cd app/src-tauri
cargo tauri dev        # opens Pulsar Studio, serving web/studio straight from the repo
cargo tauri build      # → target/release/bundle/macos/Pulsar Studio.app and bundle/dmg/
```

`engine.js` sends the UI's calls to the native engine through
`window.__TAURI__`; the status line shows the output device, sample rate and
buffer size. The app asks Core Audio for 256-frame buffers (about 5 ms at 48 kHz).

The app has a proper menu bar:

| Menu | Items |
|---|---|
| File | New Song ⌘N, Open… ⌘O, Open Recent, Close ⌘W, Save ⌘S, Save As… ⇧⌘S, Export Audio… ⌘E, Show Songs Folder |
| Edit | Undo, Redo, Cut, Copy, Paste, Select All (for text fields) |
| Transport | Start / Stop (also Space) |
| View | Rack ⌘1, Mixer ⌘2, Song ⌘3, Modular ⌘4, Enter Full Screen |

Songs are saved in `~/Music/Pulsar`. New, Open, Close and Quit ask before
throwing away unsaved changes; the window title shows the song name and
"Edited" when there are changes. Saves are atomic (written beside the file,
then renamed over it).

## Takes

A take is a recorded performance: knob, fader and pedal moves, mutes and
solos, bank and section changes, live Nova-6 and Orbit-1 notes and drum hits, each at the
song position it happened. Press **● Rec** in the transport, then **Start**;
**Stop** ends the take. **Play take** replays it with the song, sample-exact;
**Clear** throws it away. The take is saved in the song file and included in
exports, so filter rides end up in the WAV.

How it works:

- `engine.js` taps every call the UI sends; while recording, performance
  calls are stamped with the engine's song position (`Engine::position`, 16th
  steps on the unswung grid, estimated from each step report's exact
  position, so swing and tempo changes don't throw it).
- Playback first restores the settings the recording started from, then
  keeps the engine's timed queue (`pulsar_engine::timed`, 1024 entries, no
  allocation) topped up 8 steps ahead; the engine applies each call on the
  sample where the song reaches its position. Stop puts the panels' values
  back.
- Calls are scheduled by number (`pulsar_engine::calls::NAMES`, the native
  `Msg::At`). Mixdown feeds the take to a
  fresh engine the same way.
- Pattern edits are never part of a take; they change the song itself.

## Export audio

File › Export Audio… (⌘E) renders to a WAV, offline and faster than real
time (about 13× real time on a slow 2-core cloud VM; much faster on an M1):

- **The song, once through** (Song mode with a song order), or **N bars** of
  whatever the current mode plays: Pattern mode loops the panel banks, Song
  mode plays from the top, Live mode loops the cued section.
- 24-bit, or 16-bit with triangular dither; 48 or 44.1 kHz.
- Ends exactly at the end of the last bar (the engine's `stop_at` stops the
  clock before the next downbeat plays), then lets the echo and reverb ring
  out until silent, up to 10 s, and trims to the last sound.
- Exports go to `~/Music/Pulsar/Exports`; the window reports length, tail
  and peak level and has Show in Finder.

How it works: the UI captures the studio as the same engine calls it sends
the live engine (`engine.capture`), and `pulsar_native::mixdown` plays them
into a fresh engine, so the live studio keeps running and the export
matches what you hear. The `replay` example does the same from the command
line: `cargo run --release -p pulsar-native --example replay -- calls.json out.wav 64`.

## Song files

A song is one `.pulsar.json` file holding the whole studio: tempo, swing,
master level, all eight banks and the settings of every box, the mixer and
pedals, and the sections and song order. The format is versioned
(`"format": "pulsar-song", "version": 1`); `web/studio/songfile.js` reads and
writes it, rejects foreign or newer files with a clear message, and has a
place for migrations. Lists of plain values (a row of steps) stay on one
line, so files diff well in git.

`songs/` has the five grooves and the tutorial songs. [Tutorials 28–31](docs/tutorials.md#tutorial-28-one-more-turn-how-a-groove-evolves) each include a complete arrangement. Start with [One More Turn](songs/One%20More%20Turn.pulsar.json) to hear how one acid riff can carry a whole track.

**A song file is untrusted data**, since songs get shared. Every `restore()`
takes only the fields a part already has, of the same type, through the
helpers in `ui.js` (`merge`, `num`, `noteStep`), and anything from a file
that reaches HTML goes through `esc`. In the Mac app the window has a
Content Security Policy, and the file commands only touch files chosen in an
Open, Save or Export panel or in Open Recent: the page never names a path
itself.

## Build

```sh
cargo test --release                       # 96 tests: clock, patterns, drum voices, bass, chords, Orbit-1 (incl. arp), mixer, pedals, banks, songs, modular case, native calls, mixdown, takes, hostile input
cargo clippy --release --workspace --all-targets
node tools/test_songfile.mjs               # song file format, every example in songs/ opens, untrusted-file helpers
(cd app/src-tauri && cargo test && cargo clippy --all-targets)
```

Listen offline (renders the "Acid house" groove, stereo):

```sh
cargo run -p pulsar-render --release -- acid.wav 16
```

## How it fits together

- **Engine API** (`pulsar-engine`): `set_param(unit, id, value)`,
  `set_drum_step`, `set_drum_voice`, `drum_trigger`, `set_bass_step`,
  `bass_audition`, `set_chord_step`, `chord_note_on/off`, `start`, `stop`,
  `current_step`. Unit and parameter ids are in `lib.rs` and mirrored in
  `web/studio/engine.js`.
- **Native host** (`pulsar-native`): parses each batch of UI calls into
  small `Copy` values, applies them on the audio thread and reports the
  step, song position and meters back as `pulsar://status` events; each unit
  shows `step % its length`.
- **UI**: one module per box, plus `mixer.js` for the Mixer view (strips,
  master, stompbox pedals, meters). Each unit pushes its full state to the
  engine on load and sends single changes as they happen. The engine reports
  meter peaks about 30 times a second. State is kept in `localStorage` under
  `pulsarStudio`.

Render every drum voice of both kits to `/tmp/voices/` for listening:

```sh
cargo run -p pulsar-render --release --example voices
```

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

See [the completed roadmap](docs/design.md) and [future development](docs/future-dev.md).
