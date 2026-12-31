# Pulsar Studio — design and roadmap

Pulsar Native is a SwiftUI Mac app with a Rust engine running on Core Audio. The [native guide](native/guide.md) covers the current controls.

## Where it stands

**0.6.0, 31 December 2026.** SwiftUI has been the sole interface since 25 December 2026. The previous JavaScript UI and Tauri shell remain in Git history at `65afebe`. The [SwiftUI roadmap](swiftui-roadmap.md) tracks outstanding work, including separate stems. The build checks version 1 files directly in Swift, including fields that the app preserves without playing.

**0.1.3 stability and reliability.** Synth controls are bounded at restore and in the engine. Calls reject values that overflow when narrowed to an audio parameter. Tape echo reserves space for stereo spread and modulation. Flat EQ clears its history and unpatched voice controls keep smoothing. Stopping Live turns the last queued pad into the starting cue. The retired app staged stem exports beside the chosen folder and reported loudness only for mix exports.

**0.2.10 housekeeping.** Instrument panels and window frames share their dimensions in `Desk`. The song overlay drops trailing items when the edited array shrinks relative to its imported value. This keeps removed rack panels out of the reopened song while preserving unseen slots in fixed-size arrays.

**Saving.** `SongSave.swift` captures the state, document identity and edit revision on the main actor. A background task encodes, checks for conflicting writes and atomically saves the snapshot. A later edit stays dirty and eligible for recovery. Section metadata follows its source even when sections are deleted during a write. File commands wait or remain disabled during the write. Quit waits for the result and checks for newer changes.

**0.3.0 stereo WAV export.** File → Export Audio (⇧⌘E) takes a snapshot of the session. A temporary Studio sends the same settings and embedded samples as a live connection. The bridge captures that synchronous call sequence on the calling thread. A worker then runs a separate Rust engine from the first downbeat. The live audio callback never waits on export. Only one export runs at a time.

Whole song follows the order once. Patterns uses the panel banks. Current mode plays a bar count in Pattern, Song or Live, including the selected Live cue. Section tempo changes keep the downbeat fixed. Manual tempo edits preserve the fraction of the step already played. Wall latency is trimmed even with the tail off. The renderer measures the stereo mix before quantisation and can aim for an integrated loudness target. Cancellation stops rendering, measurement or writing. The writer renames a temporary file only after the entire WAV has flushed. An overlong render is discarded. Individual stems remain separate work.

**0.3.1 performance recording.** Record starts playback from the first beat. Studio captures the opening controls with the same sync used for the host, then collects accepted performance calls. Each move uses the latest audio block’s fractional position in sixteenth notes. The renderer publishes the position atomically. The control thread allocates and validates the take. A single queued message restores the starting controls, starts the clock and hands over the timed events. Old buffers return to the control thread for disposal.

A song holds one take with the version 1 named rows. The bridge accepts up to 2,048 starting calls and 100,000 moves. Unsupported take data stays in the original document. Pattern edits and sample changes belong to the song. Replay leaves the panels alone and Stop restores their settings. A take stores the mode it was recorded in, but `Performance.starting` swaps in the one lit on the panel for both playback and export. Export Audio has a dedicated Take source, rounded up to a whole bar. Studio has separate Mixer and Song window buttons beneath the instruments.

**Song timeline navigation.** The large amber bar counter shows progress within the playing section. A double-click in Song mode addresses an occurrence in the order. While stopped it cues the next Start without editing the song. During playback the renderer restarts on the selected downbeat with the absolute song step so patterns keep their phase. It restores inherited tempo and earlier take settings, skips earlier note triggers and schedules the remaining moves. Recording stays linear and can start at a cued part.

**0.4.1 review fixes (30 December 2026).** From the [0.4.0 review](review-0.4.0.md). `TakeRow.belongs(to:)` decides which moves an armed row owns, for recording, playing back and replacing alike. Replace lets go of notes held into the pass and drops releases whose note was wiped. Studio and Song share `pressRecord`, and opening a session goes back to Add. The Song timeline gives every part at least 44 points of width, so a short part beside long ones is drawn wider than its length. Panels stop shrinking at 85% of their opening size.

**0.4.0 hardware panels (30 December 2026).** Every window has been redrawn as a piece of equipment. The old panels shared one set of black buttons in different colours, stock sliders and pop-ups, and spelled melodies out in letters. The engine, bridge and song format are unchanged.

| Window | Look | Status |
| --- | --- | --- |
| Squelch-03, Pulsar-16 | Studio Deck: brushed aluminium, anodised bays, smoked glass and amber lamps, a family with the reel-to-reel player | Built |
| Vector-9 | Bakelite in blue enamel: twelve strike buttons, a lamp board and sixteen step keys | Built |
| Nova-6 | Bakelite in plum enamel: a paper window for wave, filter and envelope, with chords on a lamp board | Built |
| Orbit-1 | Bakelite in rust enamel: the same paper window, with the melody on a lamp board | Built |
| Modular | Each module looks as if it came from a different maker. The case around them is a Studio Deck | Built |
| Studio | Studio Deck with the master meter and song display. Each instrument is a slice of its own panel | Built |
| Mixer | Studio Deck. Each master effect and Squeeze is a different unit | Built |
| Song | Studio Deck with track length, a lane of recorded moves for each instrument and rows of bank keys in place of pop-ups | Built |
| Export Audio | Studio Deck with a bar counter. Progress and the finished file’s levels show on smoked glass | Built |

`Deck.swift` holds the Studio Deck parts: surfaces, keys, knobs, counters and the VU meter. `Panel.swift` and `PulsarPanel.swift` place them on a 1280 × 820 canvas. `Bakelite.swift` holds the enamel case, label tape, paper and neon windows, pointer knobs, faders and keys. `VectorPanel.swift` uses a 1280 × 820 canvas, `NovaPanel.swift` 1280 × 930 and `OrbitPanel.swift` 1280 × 990. Nova-6 and Orbit-1 share their fader wall, paper drawings and piano. `Launcher.swift` draws Studio at 620 × 1100, `MixerPanel.swift` the Mixer at 1280 × 890 and `SongPanel.swift` Song at 1280 × 1032. The paper drawings follow the controls and are not measured from the audio. `KnobTurn` gives both families the same drag, reset and accessibility behaviour. `Desk.canvas` gives each instrument and the Mixer its drawing size and `ScaledPanel` fits it to the window. Instruments, the Mixer and Song open 1,050 points wide and Studio 500. A redrawn panel taller than the screen shrinks to fit when it opens. A window frame saved with the old proportions keeps its width and title bar position and gains the new height.

Metal and glass are drawn in code from a fixed noise seed, so there are no image files and the grain is the same on every launch. `StepColumns` sets the columns for the step keys and the glass above them, so each note sits over its key. `Meters.swift` is the one clock for every display that follows the sound. It reads the engine's levels 20 times a second, rounds each to what can be seen and tells a view only when its own reading changes. Needles follow every tick, lamps every second one and the loudness numbers every fifth. `Playback` splits the engine’s packed position into step, banks, song part and tempo for the same reason. A silent studio redraws nothing, which the `meters` check covers. It stops when no window is visible. macOS keeps a closed window alive, so `Workspace` takes the panel out when its window closes and puts a fresh one back when it opens. `Live` puts each moving part in an overlay, so its redraws don't lay out the panel around it. The VU meter shows peaks on a VU scale, with 0 VU at −9 dBFS, and is there for movement rather than measurement.

Pulsar-16 has every voice's controls on the panel, so nothing needs selecting before a change. A selected bank lights its key. The lamp inside shows a stored pattern in amber and the sounding bank in red.

**Recording in passes.** The bridge captures only calls from the panels, and a take reaches the renderer by a separate route, so the app can play old moves and record new ones together without an engine change. `Lane` puts each call in one of seven rows. Levels and mutes belong to the Mixer row because the Mixer and the instrument panels send the same call. During a pass, rows with moves start from the settings saved with the take and other rows start from their panels. Replace drops the recorded rows between the start and stop of the pass. Add drops an old move only where the same control was moved again, with gaps of up to a beat counted as one movement. Song files gain two optional fields in the take: `off` lists rows left out of playback and `passes` counts them. Earlier versions ignore both. Undo holds 30 takes in memory and is cleared when the session changes.

`TempoMap` turns steps into seconds from section tempos and recorded tempo moves. The track length, elapsed time, part start times and section lengths all use it. A section that lasts longer in one place than another shows both lengths.

**Pulsar Native 0.7.0.** `app/squelch` builds the SwiftUI app for macOS 14 and later. A single application delegate owns the observable Studio model. Each window receives it through the environment. The Studio model owns the Rust host connection, transport, the instrument banks and the shared audio controls. A window can close without stopping the host. The drum voice selection is local to its panel. The bass, chord and lead editors each own their selection and clipboard.

**Session ownership.** The app delegate `Session` creates one `Studio` for every window to share. `Studio.swift` coordinates the Rust connection, song snapshots and switching sessions. Keep new behaviour with its owner.

| File | Responsibility |
| --- | --- |
| `Playback.swift` | Start and stop, poll the engine and decode the playhead and bank positions |
| `StudioFiles.swift` | Document identity, unsaved edits, outstanding imports and delayed save and recovery tasks |
| `Follower.swift` | Where each control has got to in a playing take, and the shown values the panels read |
| `Undo.swift` | What Undo covers, how edits join into steps, their names and putting them back |
| `LocalSession.swift` | Read and write the existing preference keys for local patterns and route edits to local storage or recovery |
| `ArrangementEditing.swift` | Apply section changes, synchronise the order and handle Live cues |
| `Instrument.swift`, `Nova.swift`, `Orbit.swift` | Instrument controls and temporary editor state, including held keys and preview tasks where applicable |
| `Deck.swift` | Studio Deck surfaces, keys, knobs and meters shared by redrawn panels |
| `Meters.swift` | One clock for needles, ladders, valves and the scope, redrawing only what changed |
| `Bakelite.swift` | Enamel case, label tape, neon, pointer knobs, faders and keys for Vector-9, Nova-6 and Orbit-1 |
| `Modular.swift` | The case: header, footer, leads, sockets you can click and moving modules |
| `PedalUnits.swift` | Scorch, Swirl and the shelf for an empty insert slot |
| `Patches.swift` | The patch library: read, save, rename and delete, the starter patches, and swapping the case |
| `PatchShelf.swift` | My Patches: the oak shelves and the miniature cases |
| `ModuleKit.swift` | What the modules share: the drawing pen, lettering, sockets, knobs and sliders |
| `ModuleArt.swift` | The painted front of each module |
| `RackControls.swift` | The working controls of each module and the drawings that follow them |

Opening a song and restoring the local session use the same code to install instrument settings. Song files contain musical state. Selection, clipboards and held keys stay out of the saved snapshot.

**Undo (0.6.0).** Every edit already ends in `Studio.changed`, so that is where `EditHistory` compares the session with how it was. A new control needs no undo code of its own, as long as it calls `changed`. Values are shared until they change, so 200 steps cost little. A monitor counts presses of the mouse and keys, and changes with the same name from one press join into one step. Bank, playback mode and cue are left out of the comparison, so using them neither adds a step nor clears Redo. Going back sends the engine only what differs, so playback carries on, except for takes and song structure, which stop it. Recordings in Sample A and B are left out because of their size. ⌘Z in a text box undoes typing only when that is more recent than the last step. Saving renumbers sections, so `rebase` updates the ones in older steps.

**Following a take (0.7.0).** The engine plays the moves. `Follower` reads the same moves and the engine’s position about 30 times a second, and each control has its own observed value, so a moving knob can redraw alone. `Following` wraps each one, because SwiftUI redraws whichever view read the value. Panels read shown values such as `shown(_:)`, `shownStrip` and `mixLevel`. The stored settings never change, so following can’t reach a song, Undo or the edited mark. Moving a control sends a `hold` ahead of it, and the engine skips the take’s later moves for that control until Stop. In Song mode a take repeats with the song. `Performance.starting` works out the period and the settings that put moved controls back, and the player sends both with the moves. A take recorded over several times round repeats after the last. While recording, earlier passes play once and the hold lasts four steps after your last move, the same gap that ends a movement when passes are joined. `editMix` runs an edit against what is shown, so a switch flips from where the take has it, and stores only the controls that changed. `editNova` and `editOrbit` do the same through `Followable`, which reads and sets an instrument by the engine’s numbers. A take in a song file can hold any number, so setting one that way keeps it within the panel’s range, and `shownRack` ignores a Modular value that `Rack.valid` refuses. A drum voice’s level, tune and decay are one call, so they are followed and held together. Modular’s leads and note bank aren’t followed.

**Vector-9 (⌘2).** The two drum windows share their editing code and send edits to separate Rust units. Each has its own panel. `StepSlide.swift` lets a press slide along a row on either machine and toggles each step it crosses once. While stopped, only the pressed step plays. Each kit owns eight patterns, its own clipboard, voice settings, level and mute. Import and export use each kit’s voice IDs in engine order. New Vector-9 banks start empty to keep existing local sessions unchanged. The Song editor enables Vector-9 in sections, fills and Live cues. Modular receives its triggers through Vector-9 and Song + V9.

**Nova-6 (⌘4).** The panel shares the existing six-voice synth and arpeggiator. Files keep chord indices, rests and holds. The bridge resolves the four sets into MIDI notes for all banks whenever the set changes. Live keys and stopped chord previews release on focus loss or document changes. The display bridge packs six bank positions as base-nine digits to keep one atomic snapshot. The engine’s public bank packing and saved calls are unchanged.

**Orbit-1 (⌘5).** Each of eight banks keeps 64 steps, including notes beyond its active length. Four pages share the step editor and the playhead follows the engine. The three octaves of the piano match a step’s octave setting, so a click writes both. Live keys feed the existing monophonic voice and arpeggiator. Stop resets the arpeggiator’s clock state immediately so a key pressed in the same audio block can sound. Key transpose changes the pattern offset without overwriting notes. Releasing focus clears the latched set. The UI unwraps the 18-bit step counter for long sessions.

**Modular (⌘6).** Forty modules, each drawn as if by a different maker: a cassette, a turntable, a camera, a circuit board. What they share is how you use them. The name is at the top, inputs are on the left, outputs on the right and a coloured bar at the foot shows the family. The name on the front must match the menus, the lead descriptions and the lessons. **+ Module** groups the modules by family. The family switch covers every module, so a new one needs an explicit assignment.

Every module is 240 × 458 and the case scales to fill the window, between half size and 1.25. `Module.spot` places the painted sockets and `RackLayout` places the leads and the areas you click. A check compares the two for every socket. `ModuleArt` takes only the module's name, so turning a knob doesn't redraw the paint. The Euclidean ring, Quantiser keyboard, envelopes, filter curves and voltmeters follow their settings. The pictures on Seq Switch, Logic, Sample & Hold and the Slews are fixed. Pointing at a socket fades the other leads to 60%. `target/all-modules.png` shows every module after a build.

**My Patches.** The **Patches** key swaps the case for oak shelves. Each patch is a miniature of its own case, with the real module fronts and leads. The fronts are painted once at small size, before the shelf appears. A patch is one JSON file in `Application Support/Pulsar Native/Patches`, holding the same `Rack` as a session plus the names of its recordings. A file that is damaged, out of range, too big or from a newer version is counted and left alone. The starter patches are written when the folder is first made, so deleted ones stay deleted. `Studio.replaceCase` keeps the output levels and mutes, keeps the old case for **Put back my last case** and does nothing during a recording, because a take would store every setting as a move.

The [six native Modular lessons](native/guide.md#modular-1-hear-one-cable) start with one oscillator and finish with two mixer outputs. Help includes offline comparisons of pitch, gating and filter movement. Modular (⌘6) uses the existing case and two mixer strips. The shared Studio saves typed input-to-output connections, knobs, mute and module order locally. Each window keeps its own transient drag state. The rack and leads scroll together in one coordinate space. Moving a module changes only the layout. The first patch follows Squelch and starts muted to preserve the existing mix.

The rack exposes the engine’s 51 inputs and 73 outputs in a scrollable grid. Optional modules append to the five starter panels. Restoring a layout checks module uniqueness, socket ownership and setting ranges. The scope reads min/max pairs published by the status consumer, excluding master loudness. The native file picker passes a selected recording to an Audio Toolbox decoder off the UI thread. Each slot stores a local copy in Application Support and passes 24 kHz mono PCM to the existing host. Playback and loop boundaries stay in Rust. The app icon is drawn from SwiftUI paths at build time.

The C bridge translates control changes into existing engine calls. Rust publishes the step, six sounding banks, order position, section, bar and tempo in one atomic value. A single display task reads it during playback. The build checks the shared clock with a seven-step bass pattern and 16-step drums, bank changes, mute, audition and separate drum playback. The local session has its own preferences domain. Opening a document keeps that session separate.

**Mixer (⌘7).** The seven strips use engine unit order, ending with two independent Modular outputs. Channel faders and mute buttons edit the same values as the instrument panels. The Modular panel mute still controls both outputs. The saved mix includes pan, three EQ bands, sends, solo, ducking, drive, ordered Squeeze inserts, Echo, Hall, Glue and Wall. The lamps switch Squeeze and the master effects on and off. Session changes send every setting, then edits send only changed parameters. The status consumer copies the audio meters and five loudness values into a compact display buffer, skipping the case report. The scope keeps its own bounds.

**Native song files.** The File menu opens version 1 songs and saves atomic copies. Native compares edited controls with the imported state and applies only the changes to the source document. This preserves arrangements, mixer settings, takes, future fields and the original case layout. The optional nativeRack field holds SwiftUI panel order and columns. Legacy single patterns load into bank A. Embedded PCM is decoded from the document. File paths in song data have no authority. An explicit save checks the original bytes before replacing a file. The recovery copy in Application Support reopens without a writable destination. Studio and the Song window (⌘8) share Pattern, Song and Live playback. The bridge loads six bank and fill slots per section, padding older songs with silent slots. Rust schedules the order, section tempos, mutes, fills and Live cues. All six instruments play. The mixer plays saved settings. Play Take controls whether Start replays saved moves.

**Native arranger.** The Song window separates editing a section from cueing it live. Repeated blocks refer to one section. Removing a block changes only the order. Deleting a section removes its occurrences and remaps the cue and remaining references. Save replaces a changed order and matches imported sections by their original index to retain unknown settings. Local arrangements use separate defaults. Structural edits to a playing Song stop transport before changing the order. The engine continues to schedule musical changes.

Pulsar Native has its own [illustrated tutorials](native/guide.md) under Help. The build bundles the generated HTML, panel screenshots and practice recordings. Each guide embeds the 32-pixel Pulsar app icon from `docs/favicon.png` so its browser tab remains recognisable offline. Run `python3 tools/tutorials.py` after editing the Markdown. When controls change, review the offline snapshots in `target/` and refresh the matching images in `docs/native/`.

The bundle version lives in `app/squelch/Info.plist`. Run `app/squelch/build.sh` from the root to build and test the app.

| Box | Style | What it does |
|---|---|---|
| Pulsar-16 | TR-808 | 11 voices + accent, 16 steps, level/tune/decay per voice |
| Vector-9 | TR-909 | 11 voices + accent (kick with click and drive, crash, ride) |
| Squelch-03 | TB-303 | Mono bass: saw/square, resonant filter, env mod, accent, slide, drive; keyboard step editor; randomise |
| Nova-6 | Juno-60/106 | 6-voice poly: saw, PWM pulse, sub, noise, HPF, VCF, ADSR, chorus I/II/I+II; chord sets, hold, arpeggiator, live play on A–K |
| Orbit-1 | SH-101 | Mono: saw/pulse/sub/noise mixer, PWM, LFO (incl. random), VCF, ADSR/gate, portamento; up to 64 steps with ties; live play |
| Modular | Patchable case | Up to four oscillators, envelopes and VCAs, three filters, LFOs, mixers and slew limiters, eight-step banks, Euclidean rhythm, Studio In from all five boxes and two outputs |

The case includes eight clocked modulation outputs, patchable clocks and resets, a scope and a Solo button shared with the mixer. It uses fixed module slots and one sample of delay per cable. It runs on the native audio thread with the rest of the rack. See [the case notes](modular.md) for the signal conventions and patching lessons.

All six instruments share one clock and eight banks per instrument. The Studio launcher and instrument windows run in one process.

## Modular roadmap

The following notes record the earlier rack design. See the [native guide](native/guide.md#patch-a-second-voice) for current layout controls.

**Configurable case.** The six starting rails include a dedicated row of voltage and gate utilities. Layout, folds and zoom travel with each song. A panel keeps its socket identity when it moves, so the audio path and recorded calls stay the same. The library uses preallocated processor slots. My patches stores reusable case snapshots locally, including all eight sequence banks. See [the layout format](modular.md#make-room-in-the-case).

**Two-output case.** Studio In drops triggers while a section leaves the case out. Panel Solo and Mute control both outputs while the Mixer keeps independent switches. Tutorial 19 starts from a cleared song order for its seven sections and 80 bars.

**Phase 3 complete.** Noise, Sample & Hold, Quantiser and Slew Limiter are playable in Steps, Tuned and Glide. The Quantiser lists the notes in the selected key and scale alongside its live pitch display. The Slew Limiter shows its live output voltage and direction so you can follow a slide while the Quantiser displays the destination note. Tutorials 20–23 cover the four modules. [The Machine Composes](../songs/The%20Machine%20Composes.pulsar.json) uses seeded noise for pitch and six banks of gates for a second voice that answers the first. Logic, Sequential Switch and Voltage A/B complete the case. Tutorials 24–27 use Crossbeat, Phrases, Drift and Berlin. See the [build order and lessons](modular.md#generative-synthesis-roadmap).

## Scope (12 December 2026)

Pulsar is a self-contained studio on the Mac: custom software that replaces the need for a DAW without becoming one. It keeps the groovebox feel (jam first, arrange with sections) and borrows only the DAW features that earn their place. It does not need to talk to Gareth's hardware (TR-8, T-8, 303 clone); hardware integration is optional, not a goal.

**Original studio scope.** Offline stereo WAV mixdown includes the effects tail, with 24-bit or dithered 16-bit output. A take captures live notes, section changes, pattern switches, mutes, pedal switches and knob moves for replay and export.

**Not borrowed:** audio tracks and recording, piano roll, arrangement timeline editing beyond sections, third-party plugin hosting.

## Principles

- Original names and designs "in the style of" Roland classics; no Roland names, logos or panel livery.
- Character, not circuit accuracy: musical approximations, not rivals to Roland's ACB modelling.
- Each stage builds on the last.
- Keep the sound engine `no_std` and device-free (`pulsar-engine`), with the host in `pulsar-native`.

## Decisions (12 December 2026)

### Views
The Studio launcher opens independent instrument, mixer and song windows. Transport state is shared.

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

**Strip routing.** Drive → four insert slots → EQ → Duck, fader and pan → sends and master. Parameter 49 selects the Duck source. Drive uses 400 and 401 packs the slot order in two-bit pairs, first slot in the low bits. Each Squeeze keeps six ids from 402 onwards (enabled, sustain, attack, release, mix, level) wherever it moves. The meter report adds four displays per strip after Wall and before the case. Old songs default to empty boards, zero drive and kick keys.

**Pedals (0.5.0).** A slot holds Squeeze, Scorch or Swirl. Squeeze keeps parameters 402–425. The newer pedals share a second block from 426, seven to a slot: four knobs, follow tempo, on, and last the kind, so the knobs are in place before the pedal is heard. Swapping or switching fades over about 3 ms. An empty slot passes the signal through untouched. Scorch clips with x/√(1+x²) and averages that curve between samples, which keeps false high notes about 35 dB down at full drive and 60 dB down at a quarter. Its output is held within 6 dB of the input. Swirl has eight all-pass stages, swept in octaves around 650 Hz with the right side a quarter turn ahead. With the tempo, its phase comes from the song position. It leans towards that over 50 ms, so changing speed doesn’t jump. Start puts a free sweep back to the beginning, so exports repeat what you heard. The meter report carries Squeeze’s reduction, how hard Scorch is working or Swirl’s phase in the same four places per strip.

In songs each slot gains a `pedal` object. `present` still means a Squeeze, so older versions show a new pedal’s slot as empty and keep its settings when they save. A take leaves out empty slots, because versions before 0.5.0 refuse parameters they don’t know. `PedalUnits.swift` draws the pedals.

**Export.** Dry and mastered stems render in strip order to a fresh folder. The engine keeps playing all the parts for Studio In and Duck. Dry stems bypass Wall and need no latency trim. A render exceeding one hour fails before writing a shortened WAV.

**Playback position.** A narrow strip stays visible across views as the player scrolls. It uses the engine’s packed section position and the same latency-adjusted sixteenth step as the rack lights. Song shows the current part and next section, Live shows the queued pad and Pattern counts bars from Start.

**Native playback.** The UI sends the full take with Start. The renderer feeds the timed queue in blocks and passes replaced vectors to the status thread for disposal. Hiding the window only suppresses painting. The output thread checks the default device, rate, channels and stream errors every 750 ms. A late buffer isn’t a reason to reopen, because the stream carries on. Reopening transfers the renderer and queues. A rate change prepares the processors again, which can reset the case and effect tails.

### Native Rust engine
- All DSP (voices, filters, envelopes, pedals, mixer) and the sequencer clock are written in Rust (`pulsar-dsp`, `pulsar-seq`, `pulsar-engine`, all `no_std`, no allocation in the audio path).
- **Mac app:** `pulsar-native` runs the engine on Core Audio via `cpal`. Calls are parsed on the UI side into small `Copy` values and applied on the audio thread; `Renderer` is the device-free core used by tests and the `replay` example.
- Swift sends edits through the Rust bridge and reads back the playhead, playing banks, song position and meters. Offline checks use the same engine.

Workspace layout:

```
pulsar-studio/
  crates/
    pulsar-dsp/     # pure DSP: oscillators, filters, envelopes, voices, pedals, mixer pieces
    pulsar-seq/     # clock, patterns, arpeggiator
    pulsar-engine/  # the units, banks, mixer, sections and song/live modes
    pulsar-native/  # the engine on Core Audio (cpal), call queue and status reports
  app/squelch/      # SwiftUI windows, song files, native checks and Rust bridge
  tools/            # render (offline WAV + integration tests), tutorials.py
  songs/            # .pulsar.json examples, also test fixtures
  docs/             # design (this file), modular plans, tutorials
```

Engineering notes:
- Render in 128-frame blocks; no heap allocation, locks or logging on the audio thread.
- Parameter smoothing in the engine (no zipper noise); voice pools preallocated.
- Run the engine, song-file and Mac tests listed in [the build guide](../README.md#build).

## Persistence

The local session uses native preferences and separate recording storage. Opening a song keeps that session available through **File → Return to Local Session**. See `app/squelch/Song.swift` for the version 1 format and `SongChecks.swift` for compatibility tests.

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

## Whole-track studies

**25 December 2026.** Help opens [Whole Tracks — Learn by Listening](native/whole-tracks.html). Four native exercises use the original stereo recordings in `docs/audio` and 21 timed cues. The guide generator includes the full text of lessons 28–31 from `tutorials.md` in expandable sections. The build copies the same four version 1 songs used by the native checks into the app for offline downloads. The standalone distribution file is no longer needed to build Help.

[Tutorials 28–31](tutorials.md#tutorial-28-one-more-turn-how-a-groove-evolves) pair four arrangements with playable songs. Each file opens in Song mode with the take left free. One More Turn keeps a single acid line throughout, Ghost Circuit splits a drum pattern with logic, Glass Harbour switches pitch sources and Night Crossing places replies between generated notes.

The [modular workshop](modular-workshop.md) uses the same case and banks in two arrangements. Undertow runs for 96 bars. Undertow Hour uses 60 of the 64 order slots, each lasting 24 bars at 96 BPM, so the player can follow the minutes by part number. Both leave the take free for performance. The offline guides share one generator.

[Your first cables](first-cables.md) introduces the case with four independent patches built by hand from New Song and Blank. The four-second mono WAVs in `docs/audio/` compare two bars rendered separately at 120 BPM through the native engine, one bar per setting. The offline guides play them locally.

## Sample players · 19 December 2026

Sample A and B play speech, field recordings and other clips on rail 6. [Roadside](../songs/Roadside.pulsar.json) combines two original synthesised practice sounds, a car on a divided clock and a wind loop. [Trigger a passing car](first-cables.md#trigger-a-passing-car) rebuilds it by hand.

The retired Mac web view decoded the entire selected recording at import, so source files were capped at 128 MiB. Each player defaults to the full recording up to 15 minutes. Only the selected portion travels with the song and patch as bounded mono PCM. Autosave and the patch shelf use IndexedDB because long clips exceed localStorage. Older sessions migrate on the first successful write. The native renderer swaps buffers at block boundaries and sends the old vectors back to the status thread for disposal. The engine borrows both slices per block, including for mixdown and stems. See [sample playback](modular.md#sample-playback).

**Saved layouts.** The original four-panel utility row on rail 6 gains both players when an unversioned layout is read. Version 2 remembers deliberate removals. The Samples button reveals both players in custom layouts, including after Show wired, without restoring the entire case.
