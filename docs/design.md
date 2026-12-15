# Pulsar Studio — design and roadmap

A studio of Roland-inspired hardware clones, synthesised live and locked to one master clock. It is a **Mac app** (Tauri, engine on Core Audio). The browser version was retired on 14 December 2026 (Gareth: he no longer cares about it).

Last updated: 14 December 2026 (code review; docs moved into the repo)

The docs live in the repo's `docs/` folder: this design and roadmap, [modular.md](modular.md) for the modular case, and [tutorials.md](tutorials.md). `AGENTS.md` at the top of the repo has the working rules for anyone (person or AI) changing the code.

## Where it stands

Code: github.com/garethhallberg/pulsar-studio (local `~/pulsar-studio`). Mac app in `app/src-tauri`, built on Gareth's Mac with `cargo tauri dev` / `cargo tauri build`.

| Box | Style | What it does |
|---|---|---|
| Pulsar-16 | TR-808 | 11 voices + accent, 16 steps, level/tune/decay per voice |
| Vector-9 | TR-909 | 11 voices + accent (kick with click and drive, crash, ride) |
| Squelch-03 | TB-303 | Mono bass: saw/square, resonant filter, env mod, accent, slide, drive; keyboard step editor; randomise |
| Nova-6 | Juno-60/106 | 6-voice poly: saw, PWM pulse, sub, noise, HPF, VCF, ADSR, chorus I/II/I+II; chord sets, hold, arpeggiator, live play on A–K |
| Orbit-1 | SH-101 | Mono: saw/pulse/sub/noise mixer, PWM, LFO (incl. random), VCF, ADSR/gate, portamento; up to 64 steps with ties; live play |
| Modular | Patchable case | Up to four oscillators, envelopes and VCAs, three filters, LFOs, mixers and slew limiters, eight-step banks, Euclidean rhythm, Studio In from all five boxes and two outputs |

The case includes eight clocked modulation outputs, patchable clocks and resets, a scope and a Solo button shared with the mixer. It uses fixed module slots and one sample of delay per cable. It runs on the native audio thread with the rest of the rack. See [the case notes](modular.md) for the signal conventions and remaining work.

Shared: master clock (tempo, swing, start/stop), per-box level and mute, eight pattern banks per box, Rack | Mixer | Song | Modular views, five grooves (load into the banks on show), autosave in the web view's storage. Laid out for the 16" MacBook Pro.

## Modular roadmap

**Configurable case.** The original five rails remain the default. Layout, folds and zoom travel with each song. A panel keeps its socket identity when it moves, so the audio path and recorded calls stay the same. The library uses preallocated processor slots. My patches stores reusable case snapshots locally, including all eight sequence banks. See [the layout format](modular.md#make-room-in-the-case).

**Two-output case.** Studio In drops triggers while a section leaves the case out. Panel Solo and Mute control both outputs while the Mixer keeps independent switches. Tutorial 19 starts from a cleared song order for its seven sections and 80 bars.

**Phase 3 brings generative synthesis.** Noise, Sample & Hold, Quantiser and Slew Limiter are playable in Steps, Tuned and Glide. The Quantiser lists the notes in the selected key and scale alongside its live pitch display. The Slew Limiter shows its live output voltage and direction so you can follow a slide while the Quantiser displays the destination note. Tutorials 20–23 cover the four modules. [The Machine Composes](../songs/The%20Machine%20Composes.pulsar.json) uses seeded noise for pitch and six banks of gates for a second voice that answers the first. The next modules are logic, sequential switching and dedicated voltage controls. See the [build order and lessons](modular.md#generative-synthesis-roadmap).

## Direction (13 December 2026)

**Mac first.** Pulsar has outgrown the phone. It is designed for a 16" Mac screen and runs as a native Mac app; the phone layout is no longer a constraint and the cloud song library is dropped. The browser/artifact version keeps working from the same code but is secondary.

- **App shell: Tauri 2** (Gareth's choice over a Swift shell): Rust throughout, the existing HTML/JS UI in the system web view, native menus, file dialogs and a signed `.app`.
- **Audio: native.** The Rust engine runs on Core Audio via `cpal` (crate `pulsar-native`), asking for 256-frame buffers (~5 ms at 48 kHz) against 20–40 ms in the browser. UI calls go through a lock-free queue; step, bank, song and meter reports come back the same way.
- **One backend.** `engine.js` sends calls to the native engine through `window.__TAURI__`. (Until 14 December 2026 it could also run the engine as WebAssembly in an AudioWorklet; that path, `pulsar-wasm` and `engine.wasm` are gone.)
- **Songs are files.** `.pulsar.json` in `~/Music/Pulsar/`, with New / Open / Save / Save As / Recent in a real File menu.
- **Mixdown moves earlier:** native makes WAV rendering a simple file write in the same engine.
- Building: Claude writes and tests the Rust here (device-free `Renderer` tests, call replay); Gareth runs the Tauri builds on his Mac.

## Scope (12 December 2026)

Pulsar is a self-contained studio on the Mac: custom software that replaces the need for a DAW without becoming one. It keeps the groovebox feel (jam first, arrange with sections) and borrows only the DAW features that earn their place. It does not need to talk to Gareth's hardware (TR-8, T-8, 303 clone); hardware integration is optional, not a goal.

**Borrowed from DAWs:**
- **Mixdown:** render the song or a recorded take to a stereo WAV, offline and faster than real time, including the effects tails; optional stems per channel; loudness target with a true-peak limiter; 24-bit or 16-bit with dither.
- **Take recording:** press Record and everything performed is captured (section changes, pattern switches, mutes, pedal stomps, knob moves) as a take that can be replayed, trimmed and mixed down. This replaces automation lanes and arrangement editing with something that feels like playing.
- **Undo and redo** across everything.
- **Loudness metering** (LUFS) on the master.
- **Version history** for songs (snapshots that can be compared and restored).

**Not borrowed:** audio tracks and recording, piano roll, arrangement timeline editing beyond sections, third-party plugin hosting.

## Principles

- Original names and designs "in the style of" Roland classics; no Roland names, logos or panel livery.
- Character, not circuit accuracy: musical approximations, not rivals to Roland's ACB modelling.
- Each stage builds on the last.
- Keep the sound engine `no_std` and device-free (`pulsar-engine`), with the host in `pulsar-native`.

## Decisions (12 December 2026)

### Views
Three separate views — **Rack**, **Mixer**, **Song** — with the transport always visible.

### Mixer with pedals
Each box plugs into a channel strip:

```
box → input drive → [insert pedals ×4] → 3-band EQ → pan → fader ─┬→ master bus
                                                  └→ send A / send B (post-fader)
send A → [delay pedal] ─┐
send B → [reverb pedal] ┴→ master bus → [master pedals] → limiter → out
```

- "Global pedals" means both: **send pedals** (delay, reverb — shared, cheap on CPU) and **master pedals** (compressor, tape saturation, bitcrusher).
- Mute, solo and a meter on every channel.
- **Look: classic compact stompboxes** — 2–3 knobs, footswitch, bypass LED, own colour each; original designs.
- Bypass crossfades rather than rewiring, so mid-song stomps never click.
- First pedal set: overdrive, fuzz, compressor, phaser, flanger, chorus, tremolo, auto-wah, bitcrusher, ring mod, tape delay (the Space Echo idea lives here as a pedal), spring and hall reverb.

### Song mode: sections
- A **section** is a named scene: length in bars, a bank per box, mute states, pedal on/off states.
- The **song** is an ordered list of sections, drawn as a colour-blocked timeline. Editing a section changes every instance of it.
- **Live mode:** trigger sections at the bar line; **Record** captures a performance as a song list.
- **Fills: automatic** — each section plays its fill bank on its last bar.
- **Tempo per section: supported** (not expected to be used much at first).
- **Odd-length patterns: yes, Steve Reich in mind.** Patterns of any length (1–64 steps) loop freely and by default carry on across section boundaries, so they phase against each other. Per-box option to restart at each section.
- One-off tweaks (e.g. mute bass in one bar) via a copy of the section; per-instance overrides later if needed.

As built (13 December 2026): three play modes — **Pattern** (each box loops its panel bank; changes wait for the bar line), **Song** (sections in order, looping; switching to Song mid-play starts from the top at the next bar) and **Live** (pads cue a section for the next bar; Record appends each section played to the order). Up to 16 sections and 64 song entries. A section's bank can be "—" to sit a box out; fill is a bank or none; mutes and Echo/Hall are per section and sit on top of the mixer's own settings. Bar lines are every 16 global steps. Grooves load into whichever bank each box is showing. Per-box "restart at section" option not built yet.

### Banks
8 banks per box (A–H) to start; may grow to 16. Each bank has its own length. Synth settings (bass knobs, Nova patch and chord set) are per box, not per bank.

### SH-101-style box (to build after mixer and song mode)
- One oscillator with saw, pulse, sub (three modes) and noise blended on sliders.
- PWM from LFO, envelope or manual; LFO with random/sample-and-hold.
- ADSR plus gate mode; portamento (off / on / auto).
- Variable-length sequencer (up to 64 steps) with rests, ties and live transpose; latchable arpeggiator.

### Engine: Rust, native and WebAssembly
- All DSP (voices, filters, envelopes, pedals, mixer) and the sequencer clock are written in Rust (`pulsar-dsp`, `pulsar-seq`, `pulsar-engine`, all `no_std`, no allocation in the audio path).
- **Mac app:** `pulsar-native` runs the engine on Core Audio via `cpal`. Calls are parsed on the UI side into small `Copy` values and applied on the audio thread; `Renderer` is the device-free core used by tests and the `replay` example.
- The JavaScript side is UI and state only: it sends parameter changes and pattern edits; the engine sends back playhead positions, playing banks, song position and meter levels.
- WAV export: the same engine renders the song offline, faster than real time.

Workspace layout:

```
pulsar-studio/
  crates/
    pulsar-dsp/     # pure DSP: oscillators, filters, envelopes, voices, pedals, mixer pieces
    pulsar-seq/     # clock, patterns, arpeggiator
    pulsar-engine/  # the units, banks, mixer, sections and song/live modes
    pulsar-native/  # the engine on Core Audio (cpal), call queue and status reports
  app/src-tauri/    # the Mac app (own Cargo workspace)
  web/studio/       # the app's UI
  tools/            # render (offline WAV + integration tests), bundle.py, serve.py
  songs/            # .pulsar.json examples, also test fixtures
  docs/             # design (this file), modular plans, tutorials
```

Engineering notes:
- Render in 128-frame blocks; no heap allocation, locks or logging on the audio thread.
- Parameter smoothing in the engine (no zipper noise); voice pools preallocated.
- Tests in plain `cargo test --release` (81 as of 14 December 2026, including hostile-input fuzzing), `node tools/test_songfile.mjs` (18), the app's own (3), plus offline renders checked by measurement.

## Persistence

1. **Autosave:** debounced JSON on every change in the web view's local storage, so the current state survives restarts.
2. **Song files:** `.pulsar.json` in `~/Music/Pulsar/`, versioned with migrations; File menu with New / Open / Save / Save As / Recent; diffable, so songs can live in the repo as examples and test fixtures. In the browser version: download and import.

(The cloud song library via the artifact `db` capability is dropped with the move to Mac-first.)

Draft format:

```json
{ "format": "pulsar-song", "version": 1,
  "name": "…", "tempo": 124, "swing": 0.12,
  "units": { "p16": { "settings": {}, "banks": { "A": {} } } },
  "mixer": { "channels": {}, "sends": {}, "master": {} },
  "sections": { "drop": { "bars": 8, "tempo": null, "banks": { "p16": "B" }, "fill": { "p16": "H" }, "mutes": {}, "pedals": {} } },
  "song": [ "intro", "groove", "groove", "break", "drop", "drop", "outro" ] }
```

## Build order

0. **Spike — done 12 December 2026.** Squelch-03 voice and clock in Rust → WebAssembly (12 KB, no imports) → AudioWorklet, live as [Pulsar Engine Test](https://claude.ai/artifact/Gvnp6Ptjj81LV8wM5UmxfV). 11 tests. Code packaged as the repo's first commit.
1. **Groundwork refactor — done 12 December 2026.** All four boxes and the clock run in the Rust engine; the UI is one JS module per box; per-box pattern length; "Phase (Reich)" groove; 19 tests. Gareth pushes from his Mac (the folder bridge cannot push).
2. **Mixer — done 12 December 2026.** Strips (3-band EQ, pan, fader, mute, solo, two sends, meters); Tape Echo and Hall send pedals; Glue compressor and Wall limiter on the master. 808 and 909 kits retuned from circuit research. 13 December: 909 kick "clipped" fixed — tones now start at a zero crossing and a retrigger fades the old hit over 2 ms (commit de127fb); Gareth: "sounds a lot better".
3. **Banks, sections, song view, live mode.**
   - **Pass 1 — done 13 December 2026:** banks A–H with copy/paste and playing-bank LEDs; engine `song` module (Pattern/Song/Live, sections with bars, banks, fills, mutes, pedals, tempo); Song view with timeline, live pads with record, section cards; old saves migrate into bank A. Commit c7dac61.
4. **Mac app — in progress (13 December 2026).**
   - **Step 1 — done:** `pulsar-native` (engine on Core Audio via cpal; tests; `replay` example confirms all 3,484 boot calls from the UI parse and play) and the Tauri 2 shell in `app/src-tauri` (window, `engine_info` / `engine_calls` commands, `pulsar://status` events, app icon). `engine.js` picks native or browser audio. Commit 9a1d71a. Awaiting Gareth's first build on the Mac.
   - **Step 2 — done 13 December 2026:** menu bar (File: New, Open, Open Recent, Close, Save, Save As, Show Songs Folder; Edit; Transport; View with Rack/Mixer/Song on ⌘1–3 and full screen; Window); songs in `~/Music/Pulsar` as versioned `.pulsar.json` (`songfile.js`; lists of plain values on one line, ~40 KB a song), atomic saves, ask-before-losing-changes on New/Open/Close/Quit, window title with "Edited"; `songs/` has the five grooves; Node tests for the format. App layout hides the web page's intro and notes and shows the song name in the transport. Browser version: Save file / Open file buttons. Commit 8ca77c3. Built and tested here against a Tauri stand-in; awaiting Gareth's first Mac build.
   - **Step 3 — done 13 December 2026:** File › Export Audio… (⌘E): the song once through, or N bars of the current mode; 24-bit or dithered 16-bit, 48/44.1 kHz; ends exactly at the end of the last bar (`Engine::stop_at`), echo/reverb tails ring out until silent (≤10 s) and are trimmed; saved to `~/Music/Pulsar/Exports` with progress, a summary (length, tail, peak) and Show in Finder. The UI captures the studio as engine calls (`engine.capture`) and `pulsar_native::mixdown` plays them into a fresh engine. ~13× real time on the slow cloud VM. Commit 5edb764. Still awaiting Gareth's first Mac build.
   - **First Mac build — 13 December 2026.** Gareth ran `cargo tauri dev` and `cargo tauri build`. The release build failed until Cargo's release strip was turned off (a non-Apple `strip` on PATH corrupted proc-macro dylibs), commit db6afc1; then "all seems good".
   - **Take recording — done 13 December 2026** (moved ahead of the SH-101: the genre tutorials showed exports missing filter rides and live leads). ● Rec / Play take / Clear in the transport; records performance calls (knob, fader and pedal moves, patch switches, mutes/solos, bank and section changes, live Nova-6 notes, drum taps) at exact song positions; playback restores the start settings and feeds the engine's timed queue (`pulsar_engine::timed`, 1024 entries, sample-exact; positions in 16th steps on the unswung grid); saved in song files; included in exports. Checked with the real wasm engine: recorded mute/unmute replay at the same song position within test sampling. Commit 8cd8ad2. Panels don't animate during playback (they snap back on Stop) — possible follow-up. Tutorials 10–12 updated.
5. **SH-101-style box — done 13 December 2026: Orbit-1.** Gareth chose the name Orbit-1, patterns up to 64 steps in pages of 16, the computer keyboard playing whichever synth was clicked last (a ⌨ Keys badge), and leads and melodies as the focus. Voice `pulsar_dsp::orbit` (one phase for saw, pulse and divided sub; noise; ladder VCF with env/LFO/kybd; ADSR or gate VCA; LFO tri/square/random/noise; PWM from manual/LFO/env; range 16'–2'; portamento off/on/auto). Engine: fifth unit (id 4), sections with five banks (old four-bank form still parses), playing banks packed 4 bits per unit, five mixer strips. Six patches: Classic lead, Square lead, PWM lead, Acid lead, Sub bass, Noise sweep. Commit 9122748. Arpeggiator (up/down/U&D/random, 1/4–1/32, 1–3 octaves; replaces the pattern while keys are down, free-runs when stopped), Hold, and key transpose (±24, keys set it when Key transpose is on) added the same evening as params 35–39, commit e259bd6. Not yet built: per-box restart at section.
5a. **Code review — done 13 December 2026** (commit 5107c80). Fixed: song files could inject script into the page (now every restore takes only known fields of the right type, names are escaped, the Mac app has a CSP, and its file commands only touch files chosen in a panel or Open Recent); one NaN parameter silenced all output until reload (rejected at every entry point); takes didn't record Orbit-1's live keys; Don't Save on quit kept the edits looking saved; Dock Quit/logout skipped the unsaved-changes question. Hostile-input tests added. Gareth still to confirm on the Mac: the CSP (fonts, panels, file menu) and Dock › Quit. Left open: audio output device changes (headphones unplugged) probably leave the app silent until restart; minimising the window stops playback and take recording (takes are fed from requestAnimationFrame); exports over an hour stop at one hour without saying so.
5b. **Pulsar Modular** — first playable case, Conductor-8 and the oscilloscope 14 December 2026 (see [modular.md](modular.md)). **Studio In and Output 2 — done 14 December 2026:** sockets 25–44 carry Squelch-03 pitch/gate/accent/slide, Nova-6 pitch/gate, Pulsar-16 and Vector-9 BD/SD/CP/CH/OH/accent triggers, and bar and section pulses; Output 2 has its own mixer strip (engine strip 6, unit id 6, seven strips). New wirings Bass double and Kick pulse. The browser version (wasm engine, worklet, serve/bundle tools) was retired the same day. Tutorial 19 (a whole track: Vector-9, Squelch-03, Nova-6 and the case through Studio In) and its **Track** wiring added the same day.
6. **Full pedal set** and per-channel insert pedalboards with drag to reorder.
7. **Undo/redo and version history.** MIDI export (type 1) only if wanted later.
8. **Stems** per channel and a loudness target for mixdown; output device choice; bundled fonts; menu bar transport; knobs that follow take playback.

## Platform

Native Mac app (Tauri) with the engine on Core Audio. No browser version (retired 14 December 2026).

What native fixes compared with the browser: output latency (~5 ms instead of 20–40 ms, which matters for live play on Nova and take recording), real files and menus, and no AudioWorklet or wasm build in the app. Still not goals: DAW plugin (AU/VST), MIDI clock sync with hardware.

## Open questions

- Per-box tempo nudge for true Reich-style phasing (two boxes running the same pattern at slightly different rates)? Cheap with the clock in the engine.
- Per-box "restart at each section" option (decided, not yet built).
- Output device choice in the app (default output for now).
- Bundle the UI fonts with the app rather than loading Google Fonts.

## Box backlog

| Type | Candidates |
|---|---|
| Synths | MC-202-style |
| Rhythm | CR-78-style (preset rhythms), TR-606-style, 707/727-style Latin percussion |
| Effects | As pedals (see mixer) plus a Dimension-D-style chorus |
