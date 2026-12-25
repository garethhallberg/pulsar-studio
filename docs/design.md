# Pulsar Studio — design and roadmap

A studio of Roland-inspired hardware clones, synthesised live and locked to one master clock. It is a **Mac app** (Tauri, engine on Core Audio). The browser version was retired on 14 December 2026 (Gareth: he no longer cares about it).

**Core studio and generative synthesis complete · 15 December 2026.** See the [future-development backlog](future-dev.md) for further enhancements and Mac checks.

The docs live in the repo's `docs/` folder: this design and roadmap, [modular.md](modular.md) for the modular case, and [tutorials.md](tutorials.md). `AGENTS.md` at the top of the repo has the working rules for anyone (person or AI) changing the code.

## Where it stands

The [SwiftUI roadmap](swiftui-roadmap.md) tracks the migration to native windows. The native instruments, song editor and mixer are on main. Keep the original UI available for comparison while we test Modular and check the remaining workflows.

**0.1.3 stability and reliability.** Synth controls are bounded at restore and in the engine. Calls reject values that overflow when narrowed to an audio parameter. Tape echo reserves space for stereo spread and modulation. Flat EQ clears its history and unpatched voice controls keep smoothing. Stopping Live turns the last queued pad into the starting cue. Stem exports are staged beside the chosen folder and published together. Only mix exports report loudness.

**Pulsar Native 0.2.9.** `app/squelch` builds a separate SwiftUI experiment for macOS 14 and later. A single application delegate owns the observable Studio model. Each window receives it through the environment. The Studio model owns the Rust host connection, transport, the instrument banks and the shared audio controls. A window can close without stopping the host. The drum voice selection is local to its panel. The current prototype still keeps the selected bass step on Studio.

**Vector-9 (⌘2).** The two drum windows share a grid and send edits to separate Rust units. Each kit owns eight patterns, its own clipboard, voice settings, level and mute. Import and export use each kit’s voice IDs in engine order. New Vector-9 banks start empty to keep existing local sessions unchanged. The Song editor enables Vector-9 in sections, fills and Live cues. Modular receives its triggers through Vector-9 and Song + V9.

**Nova-6 (⌘4).** The panel shares the existing six-voice synth and arpeggiator. Files keep chord indices, rests and holds. The bridge resolves the four sets into MIDI notes for all banks whenever the set changes. Live keys and stopped chord previews release on focus loss or document changes. The display bridge packs six bank positions as base-nine digits to keep one atomic snapshot. The engine’s public bank packing and saved calls are unchanged.

**Orbit-1 (⌘5).** Each of eight banks keeps 64 steps, including notes beyond its active length. Four pages share the step editor and the playhead follows the engine. Live keys feed the existing monophonic voice and arpeggiator. Stop resets the arpeggiator’s clock state immediately so a key pressed in the same audio block can sound. Key transpose changes the pattern offset without overwriting notes. Releasing focus clears the latched set. The UI unwraps the 18-bit step counter for long sessions.

Native Modular groups panels by function in the Modules picker. Header colours follow the panel wherever it moves. The yellow envelope controls share a pink VCA panel and the first blue LFO shares cyan Studio CV. Leads keep their own colours. The family switch covers every module so a new panel needs an explicit assignment.

The [six native Modular lessons](native/guide.md#modular-1-hear-one-cable) start with one oscillator and finish with two mixer outputs. Help includes offline comparisons of pitch, gating and filter movement. The native Modular trial (⌘6) uses the existing case and two mixer strips. The shared Studio saves typed input-to-output connections, knobs, mute and module order locally. Each window keeps its own transient drag state. The rack and leads scroll together in one coordinate space. Moving a module changes only the layout. The first patch follows Squelch and starts muted to preserve the existing mix.

The rack exposes the engine’s 51 inputs and 73 outputs in a scrollable grid. Optional modules append to the five starter panels. Restoring a layout checks module uniqueness, socket ownership and setting ranges. The scope reads min/max pairs published by the status consumer, excluding master loudness. The native file picker passes a selected recording to an Audio Toolbox decoder off the UI thread. Each slot stores a local copy in Application Support and passes 24 kHz mono PCM to the existing host. Playback and loop boundaries stay in Rust. The app icon is drawn from SwiftUI paths at build time.

The C bridge translates control changes into existing engine calls. Rust publishes the step, six sounding banks, order position, section, bar and tempo in one atomic value. A single display task reads it during playback. The build checks the shared clock with a seven-step bass pattern and 16-step drums, bank changes, mute, audition and separate drum playback. The local session has its own preferences domain. Opening a document keeps that session separate.

**Mixer (⌘7).** The seven strips use engine unit order, ending with two independent Modular outputs. Channel faders and mute buttons edit the same values as the instrument panels. The Modular panel mute still controls both outputs. The saved mix includes pan, three EQ bands, sends, solo, ducking, drive, ordered Squeeze inserts, Echo, Hall, Glue and Wall. Session changes send every setting, then edits send only changed parameters. The status consumer copies the audio meters and five loudness values into a compact display buffer, skipping the case report. The scope keeps its own bounds.

**Native song files.** The File menu opens version 1 songs and saves atomic copies. Native compares edited controls with the imported state and applies only the changes to the source document. This preserves unsupported instruments, arrangements, mixer settings, takes, future fields and the original case layout. The optional nativeRack field holds SwiftUI panel order and columns. The full studio may drop that extension when it rewrites a song. Legacy single patterns load into bank A. Embedded PCM is decoded from the document. File paths in song data have no authority. An explicit save checks the original bytes before replacing a file. The recovery copy in Application Support reopens without a writable destination. Studio and the Song window (⌘8) share Pattern, Song and Live playback. The bridge loads six bank and fill slots per section, padding older songs with silent slots. Rust schedules the order, section tempos, mutes, fills and Live cues. All six instruments play. The mixer plays saved settings. Take replay remains pending.

**Native arranger.** The Song window separates editing a section from cueing it live. Repeated blocks refer to one section. Removing a block changes only the order. Deleting a section removes its occurrences and remaps the cue and remaining references. Save replaces a changed order and matches imported sections by their original index to retain unknown settings. Local arrangements use separate defaults. Structural edits to a playing Song stop transport before changing the order. The engine continues to schedule musical changes.

SwiftUI is the chosen direction for the Mac interface. Keep the full Tauri studio available until existing songs round-trip safely and reproduce the same audio. Compare performance, reliability and accessibility under the same musical load before retiring it.

Pulsar Native has its own [illustrated tutorials](native/guide.md) under Help. The build bundles the generated HTML, four panel screenshots and the passing car recording. Run `python3 tools/tutorials.py` after editing the Markdown. When controls change, review the offline snapshots in `target/` and refresh the matching images in `docs/native/`.

The full studio’s Help menu opens the three offline HTML guides in the default browser. The app bundles their practice audio and song files with the same relative paths.

The Mac app takes its version from `app/src-tauri/Cargo.toml`. Bump it there for each release so the bundle, About box and window title agree.

Code: github.com/garethhallberg/pulsar-studio (local `~/pulsar-studio`). Mac app in `app/src-tauri`, built on Gareth's Mac with `cargo tauri dev` / `cargo tauri build`.

| Box | Style | What it does |
|---|---|---|
| Pulsar-16 | TR-808 | 11 voices + accent, 16 steps, level/tune/decay per voice |
| Vector-9 | TR-909 | 11 voices + accent (kick with click and drive, crash, ride) |
| Squelch-03 | TB-303 | Mono bass: saw/square, resonant filter, env mod, accent, slide, drive; keyboard step editor; randomise |
| Nova-6 | Juno-60/106 | 6-voice poly: saw, PWM pulse, sub, noise, HPF, VCF, ADSR, chorus I/II/I+II; chord sets, hold, arpeggiator, live play on A–K |
| Orbit-1 | SH-101 | Mono: saw/pulse/sub/noise mixer, PWM, LFO (incl. random), VCF, ADSR/gate, portamento; up to 64 steps with ties; live play |
| Modular | Patchable case | Up to four oscillators, envelopes and VCAs, three filters, LFOs, mixers and slew limiters, eight-step banks, Euclidean rhythm, Studio In from all five boxes and two outputs |

The case includes eight clocked modulation outputs, patchable clocks and resets, a scope and a Solo button shared with the mixer. It uses fixed module slots and one sample of delay per cable. It runs on the native audio thread with the rest of the rack. See [the case notes](modular.md) for the signal conventions and patching lessons.

Shared: master clock (tempo, swing, start/stop), per-box level and mute, eight pattern banks per box, Rack | Mixer | Song | Modular views, five grooves (load into the banks on show), autosave in the web view's storage. Laid out for the 16" MacBook Pro.

## Modular roadmap

**Configurable case.** The six starting rails include a dedicated row of voltage and gate utilities. Layout, folds and zoom travel with each song. A panel keeps its socket identity when it moves, so the audio path and recorded calls stay the same. The library uses preallocated processor slots. My patches stores reusable case snapshots locally, including all eight sequence banks. See [the layout format](modular.md#make-room-in-the-case).

**Two-output case.** Studio In drops triggers while a section leaves the case out. Panel Solo and Mute control both outputs while the Mixer keeps independent switches. Tutorial 19 starts from a cleared song order for its seven sections and 80 bars.

**Phase 3 complete.** Noise, Sample & Hold, Quantiser and Slew Limiter are playable in Steps, Tuned and Glide. The Quantiser lists the notes in the selected key and scale alongside its live pitch display. The Slew Limiter shows its live output voltage and direction so you can follow a slide while the Quantiser displays the destination note. Tutorials 20–23 cover the four modules. [The Machine Composes](../songs/The%20Machine%20Composes.pulsar.json) uses seeded noise for pitch and six banks of gates for a second voice that answers the first. Logic, Sequential Switch and Voltage A/B complete the case. Tutorials 24–27 use Crossbeat, Phrases, Drift and Berlin. See the [build order and lessons](modular.md#generative-synthesis-roadmap).

## Direction (13 December 2026)

**Mac first.** Pulsar has outgrown the phone. It is designed for a 16" Mac screen and runs as a native Mac app; the phone layout is no longer a constraint and the cloud song library is dropped.

- **App shell: Tauri 2** (Gareth's choice over a Swift shell): Rust throughout, the existing HTML/JS UI in the system web view, native menus, file dialogs and a signed `.app`.
- **Audio: native.** The Rust engine runs on Core Audio via `cpal` (crate `pulsar-native`), asking for 256-frame buffers (~5 ms at 48 kHz) against 20–40 ms in the browser. UI calls go through a lock-free queue; step, bank, song and meter reports come back the same way.
- **One backend.** `engine.js` sends calls to the native engine through `window.__TAURI__`. (Until 14 December 2026 it could also run the engine as WebAssembly in an AudioWorklet; that path, `pulsar-wasm` and `engine.wasm` are gone.)
- **Songs are files.** `.pulsar.json` in `~/Music/Pulsar/`, with New / Open / Save / Save As / Recent in a real File menu.
- **Mixdown moves earlier:** native makes WAV rendering a simple file write in the same engine.
- Building: Claude writes and tests the Rust here (device-free `Renderer` tests, call replay); Gareth runs the Tauri builds on his Mac.

## Scope (12 December 2026)

Pulsar is a self-contained studio on the Mac: custom software that replaces the need for a DAW without becoming one. It keeps the groovebox feel (jam first, arrange with sections) and borrows only the DAW features that earn their place. It does not need to talk to Gareth's hardware (TR-8, T-8, 303 clone); hardware integration is optional, not a goal.

**Studio features.** Offline stereo WAV mixdown includes the effects tail, with 24-bit or dithered 16-bit output. A take captures live notes, section changes, pattern switches, mutes, pedal switches and knob moves for replay and export.

**Not borrowed:** audio tracks and recording, piano roll, arrangement timeline editing beyond sections, third-party plugin hosting.

## Principles

- Original names and designs "in the style of" Roland classics; no Roland names, logos or panel livery.
- Character, not circuit accuracy: musical approximations, not rivals to Roland's ACB modelling.
- Each stage builds on the last.
- Keep the sound engine `no_std` and device-free (`pulsar-engine`), with the host in `pulsar-native`.

## Decisions (12 December 2026)

### Views
Four separate views — **Rack**, **Mixer**, **Song**, **Modular** — with the transport always visible.

### Mixer with pedals
Seven strips serve the five instruments and two modular outputs. Each has three-band EQ, pan, level, mute, solo, a meter and post-fader sends to Tape Echo and Hall. Glue compression and Wall limiting sit on the master.

### Song mode: sections
- A **section** is a named scene: length in bars, a bank per box, mute states, pedal on/off states.
- The **song** is an ordered list of sections, drawn as a colour-blocked timeline. Editing a section changes every instance of it.
- **Live mode:** trigger sections at the bar line; **Record** captures a performance as a song list.
- **Fills: automatic** — each section plays its fill bank on its last bar.
- **Tempo per section: supported** (not expected to be used much at first).
- **Odd-length patterns: yes, Steve Reich in mind.** Patterns of any length (1–64 steps) loop freely and by default carry on across section boundaries, so they phase against each other.
- One-off tweaks (e.g. mute bass in one bar) via a copy of the section.

As built (13 December 2026): three play modes — **Pattern** (each box loops its panel bank; changes wait for the bar line), **Song** (sections in order, looping; switching to Song mid-play starts from the top at the next bar) and **Live** (pads cue a section for the next bar; Record appends each section played to the order). Up to 16 sections and 64 song entries. A section's bank can be "—" to sit a box out; fill is a bank or none; mutes and Echo/Hall are per section and sit on top of the mixer's own settings. Bar lines are every 16 global steps. Grooves load into whichever bank each box is showing.

### Banks
8 banks per box (A–H). Each bank has its own length. Synth settings (bass knobs, Nova patch and chord set) are per box, not per bank.

### Squelch-03 voice revision · 15 December 2026

The bass voice now has its own ladder. Other instruments keep their original filters. Existing songs, takes and parameter IDs stay compatible. Older bass lines will sound different when replayed or exported.

- **Filter.** [Tim Stinchcombe’s analysis, pp. 34–35](https://www.timstinchcombe.co.uk/synth/Moog_ladder_tf.pdf#page=34) gives the small-signal denominator for a four-stage diode ladder with the first capacitor halved. In dimensionless frequency it is `8s⁴ + 32s³ + 40s² + 16s + 1`. At `s = j/√2` the denominator is −17. Four unequal trapezoidal stages place that phase crossing at the requested frequency. A fixed two-step Newton solve includes soft saturation in the feedback path. Feedback tops out at 16.5.
- **Accent.** [Robin Whittle’s circuit description](https://www.firstpr.com.au/rwi/dfish/303-unique.html) explains how the second track of the resonance control changes the accent sweep. The model uses an ideal diode, 47 kΩ source, 100 kΩ pot, 100 kΩ load and 1 µF capacitor. A separate 47 kΩ and 33 nF path gives the amplifier a short extra push. The filter and amp share the fast decaying accent signal.
- **Timing.** [Whittle’s manual, pp. 4–6](https://notebook.zoeblade.com/Downloads/Documentation/RWI/Devil_Fish_owners_manual.pdf#page=4) informed the envelope times. Slides cover about 95% of the pitch interval in 60 ms. Tied notes keep their envelopes running.
- **Voicing.** [Maffez’s TD-3 circuit notes, pp. 4 and 17](https://maffez.com/wp-content/uploads/2020/04/TD3MODS_VERSION1_999.pdf#page=4) describe the related filter and accent circuitry, tempo-dependent glide and separate distortion. Pulsar uses fixed-time glide and its own Drive curve. A 150 Hz low-pass branch of the filtered signal restores bass as resonance rises. The oscillator, ladder and Drive run at twice the output rate before low-pass filtering and decimation.

The cutoff mapping, resonance taper, bass compensation and saturation are listening and measurement choices for Pulsar. The model has not been calibrated against a particular hardware unit.

### Orbit-1
- One oscillator with saw, pulse, sub (three modes) and noise blended on sliders.
- PWM from LFO, envelope or manual; LFO with random/sample-and-hold.
- ADSR plus gate mode; portamento (off / on / auto).
- Variable-length sequencer (up to 64 steps) with rests, ties and live transpose; latchable arpeggiator.

### Dynamics and mastering · 16 December 2026

Recordings and exports should be measured, not guessed. The plan is in [mastering.md](mastering.md): first a BS.1770 loudness meter (momentary, short-term, integrated, true peak) live and in the export summary, and a look-ahead true-peak limiter in place of Wall with an export loudness target (*As mixed*, −14, −11, −8 LUFS or custom); then a better Glue and a per-channel compressor pedal with kick ducking.

Built 16 December 2026: the meter (Mixer master strip, export summary), Wall as a look-ahead true-peak limiter (−1 dBTP default), the export loudness target, and the new Glue (stepped attack and ratio, soft knee, auto release, Kick-safe detector high-pass, parallel Mix). Tutorial 32 is the routine. Duck (kick-keyed, Depth and Time on every strip) followed the same evening. Duck now also accepts case gates. See [Dynamics and mastering](mastering.md).

**Strip routing.** Drive → four Squeeze slots → EQ → Duck, fader and pan → sends and master. Parameter 49 selects the Duck source. Drive uses 400 and 401 packs the slot order in two-bit pairs, first slot in the low bits. Each processor keeps six ids from 402 onwards (enabled, sustain, attack, release, mix, level) wherever it moves. The meter report adds four reductions per strip after Wall and before the case. Old songs default to empty boards, zero drive and kick keys.

**Export.** Dry and mastered stems render in strip order to a fresh folder. The engine keeps playing all the parts for Studio In and Duck. Dry stems bypass Wall and need no latency trim. A render exceeding one hour fails before writing a shortened WAV.

**Playback position.** A narrow strip stays visible across views as the player scrolls. It uses the engine’s packed section position and the same latency-adjusted sixteenth step as the rack lights. Song shows the current part and next section, Live shows the queued pad and Pattern counts bars from Start.

**Native playback.** The UI sends the full take with Start. The renderer feeds the timed queue in blocks and passes replaced vectors to the status thread for disposal. Hiding the window only suppresses painting. The output thread checks the default device, rate, channels and stream errors every 750 ms. Reopening transfers the renderer and queues. A rate change prepares the processors again, which can reset the case and effect tails.

### Native Rust engine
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
  tools/            # render (offline WAV + integration tests), tutorials.py, test_songfile.mjs
  songs/            # .pulsar.json examples, also test fixtures
  docs/             # design (this file), modular plans, tutorials
```

Engineering notes:
- Render in 128-frame blocks; no heap allocation, locks or logging on the audio thread.
- Parameter smoothing in the engine (no zipper noise); voice pools preallocated.
- Run the engine, song-file and Mac tests listed in [the build guide](../README.md#build).

## Persistence

1. **Autosave:** debounced JSON on every change in the web view's local storage, so the current state survives restarts.
2. **Song files:** `.pulsar.json` in `~/Music/Pulsar/`, versioned with migrations; File menu with New / Open / Save / Save As / Recent; diffable, so songs can live in the repo as examples and test fixtures.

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

## Completed milestones

0. **Spike — done 12 December 2026.** Squelch-03 voice and clock in Rust → WebAssembly (12 KB, no imports) → AudioWorklet, live as [Pulsar Engine Test](https://claude.ai/artifact/Gvnp6Ptjj81LV8wM5UmxfV). 11 tests. Code packaged as the repo's first commit.
1. **Groundwork refactor — done 12 December 2026.** All four boxes and the clock run in the Rust engine; the UI is one JS module per box; per-box pattern length; "Phase (Reich)" groove; 19 tests. Gareth pushes from his Mac (the folder bridge cannot push).
2. **Mixer — done 12 December 2026.** Strips (3-band EQ, pan, fader, mute, solo, two sends, meters); Tape Echo and Hall send pedals; Glue compressor and Wall limiter on the master. 808 and 909 kits retuned from circuit research. 13 December: 909 kick "clipped" fixed — tones now start at a zero crossing and a retrigger fades the old hit over 2 ms (commit de127fb); Gareth: "sounds a lot better".
3. **Banks, sections, song view, live mode.**
   - **Pass 1 — done 13 December 2026:** banks A–H with copy/paste and playing-bank LEDs; engine `song` module (Pattern/Song/Live, sections with bars, banks, fills, mutes, pedals, tempo); Song view with timeline, live pads with record, section cards; old saves migrate into bank A. Commit c7dac61.
4. **Mac app — complete (13 December 2026).**
   - **Step 1 — done:** `pulsar-native` (engine on Core Audio via cpal; tests; `replay` example confirms all 3,484 boot calls from the UI parse and play) and the Tauri 2 shell in `app/src-tauri` (window, `engine_info` / `engine_calls` commands, `pulsar://status` events, app icon). Commit 9a1d71a.
   - **Step 2 — done 13 December 2026:** menu bar (File: New, Open, Open Recent, Close, Save, Save As, Show Songs Folder; Edit; Transport; View with Rack/Mixer/Song on ⌘1–3 and full screen; Window); songs in `~/Music/Pulsar` as versioned `.pulsar.json` (`songfile.js`; lists of plain values on one line, ~40 KB a song), atomic saves, ask-before-losing-changes on New/Open/Close/Quit, window title with "Edited"; `songs/` has the five grooves; Node tests for the format. App layout hides the web page's intro and notes and shows the song name in the transport. Commit 8ca77c3.
   - **Step 3 — done 13 December 2026:** File › Export Audio… (⌘E): the song once through, or N bars of the current mode; 24-bit or dithered 16-bit, 48/44.1 kHz; ends exactly at the end of the last bar (`Engine::stop_at`), echo/reverb tails ring out until silent (≤10 s) and are trimmed; saved to `~/Music/Pulsar/Exports` with progress, a summary (length, tail, peak) and Show in Finder. The UI captures the studio as engine calls (`engine.capture`) and `pulsar_native::mixdown` plays them into a fresh engine. ~13× real time on the slow cloud VM. Commit 5edb764.
   - **First Mac build — 13 December 2026.** Gareth ran `cargo tauri dev` and `cargo tauri build`. The release build failed until Cargo's release strip was turned off (a non-Apple `strip` on PATH corrupted proc-macro dylibs), commit db6afc1; then "all seems good".
   - **Take recording — done 13 December 2026** (moved ahead of the SH-101: the genre tutorials showed exports missing filter rides and live leads). ● Rec / Play take / Clear in the transport; records performance calls (knob, fader and pedal moves, patch switches, mutes/solos, bank and section changes, live Nova-6 notes, drum taps) at exact song positions; playback restores the start settings and feeds the engine's timed queue (`pulsar_engine::timed`, 1024 entries, sample-exact; positions in 16th steps on the unswung grid); saved in song files; included in exports. Checked with the real wasm engine: recorded mute/unmute replay at the same song position within test sampling. Commit 8cd8ad2. Panels don't animate during playback (they snap back on Stop). Tutorials 10–12 updated.
5. **SH-101-style box — done 13 December 2026: Orbit-1.** Gareth chose the name Orbit-1, patterns up to 64 steps in pages of 16, the computer keyboard playing whichever synth was clicked last (a ⌨ Keys badge), and leads and melodies as the focus. Voice `pulsar_dsp::orbit` (one phase for saw, pulse and divided sub; noise; ladder VCF with env/LFO/kybd; ADSR or gate VCA; LFO tri/square/random/noise; PWM from manual/LFO/env; range 16'–2'; portamento off/on/auto). Engine: fifth unit (id 4), sections with five banks (old four-bank form still parses), playing banks packed 4 bits per unit, five mixer strips. Six patches: Classic lead, Square lead, PWM lead, Acid lead, Sub bass, Noise sweep. Commit 9122748. Arpeggiator (up/down/U&D/random, 1/4–1/32, 1–3 octaves; replaces the pattern while keys are down, free-runs when stopped), Hold, and key transpose (±24, keys set it when Key transpose is on) added the same evening as params 35–39, commit e259bd6.
5a. **Code review — done 13 December 2026** (commit 5107c80). Fixed: song files could inject script into the page (now every restore takes only known fields of the right type, names are escaped, the Mac app has a CSP, and its file commands only touch files chosen in a panel or Open Recent); one NaN parameter silenced all output until reload (rejected at every entry point); takes didn't record Orbit-1's live keys; Don't Save on quit kept the edits looking saved; Dock Quit/logout skipped the unsaved-changes question. Hostile-input tests added.

5b. **Pulsar Modular** — first playable case, Conductor-8 and the oscilloscope 14 December 2026 (see [modular.md](modular.md)). **Studio In and Output 2 — done 14 December 2026:** sockets 25–44 carry Squelch-03 pitch/gate/accent/slide, Nova-6 pitch/gate, Pulsar-16 and Vector-9 BD/SD/CP/CH/OH/accent triggers, and bar and section pulses; Output 2 has its own mixer strip (engine strip 6, unit id 6, seven strips). New wirings Bass double and Kick pulse. The browser version (wasm engine, worklet, serve/bundle tools) was retired the same day. Tutorial 19 (a whole track: Vector-9, Squelch-03, Nova-6 and the case through Studio In) and its **Track** wiring added the same day.
6. **Generative case complete — 15 December 2026.** Configurable rails and reusable patches, seeded pitch generation, logic, switching, voltage shaping and [tutorials 1–27](tutorials.md). Further enhancements live in [Future development](future-dev.md).

## Platform

Native Mac app (Tauri) with the engine on Core Audio. No browser version (retired 14 December 2026).

What native fixes compared with the browser: output latency (~5 ms instead of 20–40 ms, which matters for live play on Nova and take recording), real files and menus, and no AudioWorklet or wasm build in the app. Still not goals: DAW plugin (AU/VST), MIDI clock sync with hardware.

## Whole-track studies

[Tutorials 28–31](tutorials.md#tutorial-28-one-more-turn-how-a-groove-evolves) pair four arrangements with playable songs. Each file opens in Song mode with the take left free. One More Turn keeps a single acid line throughout, Ghost Circuit splits a drum pattern with logic, Glass Harbour switches pitch sources and Night Crossing places replies between generated notes.

The [modular workshop](modular-workshop.md) uses the same case and banks in two arrangements. Undertow runs for 96 bars. Undertow Hour uses 60 of the 64 order slots, each lasting 24 bars at 96 BPM, so the player can follow the minutes by part number. Both leave the take free for performance. The offline guides share one generator.

[Your first cables](first-cables.md) introduces the case with four independent patches built by hand from New Song and Blank. The four-second mono WAVs in `docs/audio/` compare two bars rendered separately at 120 BPM through the native engine, one bar per setting. The offline guides play them locally.

## Sample players · 19 December 2026

Sample A and B play speech, field recordings and other clips on rail 6. [Roadside](../songs/Roadside.pulsar.json) combines two original synthesised practice sounds, a car on a divided clock and a wind loop. [Trigger a passing car](first-cables.md#trigger-a-passing-car) rebuilds it by hand.

The Mac web view decodes the entire selected recording at import, so source files are capped at 128 MiB. Each player defaults to the full recording up to 15 minutes. Only the selected portion travels with the song and patch as bounded mono PCM. Autosave and the patch shelf use IndexedDB because long clips exceed localStorage. Older sessions migrate on the first successful write. The native renderer swaps buffers at block boundaries and sends the old vectors back to the status thread for disposal. The engine borrows both slices per block, including for mixdown and stems. See [sample playback](modular.md#sample-playback).

**Saved layouts.** The original four-panel utility row on rail 6 gains both players when an unversioned layout is read. Version 2 remembers deliberate removals. The Samples button reveals both players in custom layouts, including after Show wired, without restoring the entire case.
