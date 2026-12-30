# Pulsar Studio — SwiftUI roadmap

**Pulsar Native 0.4.0.** Pulsar-16, Vector-9, Squelch-03, Nova-6, Orbit-1 and a configurable Modular case share one Rust clock. Open Modular with ⌘6, unmute it and press Space to hear the case follow the bass line.

**25 December 2026.** SwiftUI is the only app interface. The build checks imported songs, edits and saved JSON directly in Swift. Earlier comparisons in this roadmap refer to the previous app at Git revision `65afebe`. Hands-on recovery and playback checks remain open.

The [Pulsar Native tutorials](native/guide.md) are available offline from **Help → Pulsar Native Tutorials**. Keep the lessons and screenshots in step with each new panel.

## 1. Standalone Squelch-03 — built

- [x] Connect a SwiftUI panel to the existing Rust voice, sequencer and Core Audio host.
- [x] Implement eight banks, variable pattern length, note audition, accent, slide, octave shifts, copy, paste and randomise.
- [x] Keep the prototype's settings and patterns separate from studio songs.
- [x] Exercise audio output, mute, audition, bar changes and seven-step wrap with the offline renderer.

The [original single-window build](https://github.com/garethhallberg/pulsar-studio/tree/f461daf/app/squelch) is retained in Git history. [Tutorial 3](tutorials.md#tutorial-3-squelch-03-an-acid-bass-line) gives the starting pattern.

The first hands-on comparison favoured the native controls. We still need measurements under the same musical load.

## 2. Shared transport and two instruments — built, workspace checks pending

Run `app/squelch/build.sh` and `open "target/Pulsar Native.app"`. The app has a Studio launcher and six independently resizable instrument windows. Each has its own window shortcut. AppKit saves panel frames. The app keeps its local patterns separate from the standalone Squelch prototype and full studio.

### Who owns what

| Owner | Responsibility |
| --- | --- |
| App-level Studio model | Own one engine connection, song edits, transport controls and instrument models. Create the model once and pass the same instance into every scene through the SwiftUI environment. |
| Instrument model | Share patterns, parameters, mute and level across the instrument, launcher and mixer. Keep edited and sounding banks distinct. |
| Individual window | Own focus, selected step, scroll position and panel layout. Closing a window leaves the instrument playing. |
| Rust engine | Own the audio clock, note scheduling, bank changes, synthesis and mixing. Keep allocation, locks and UI callbacks off the audio thread. |
| Playhead and meter views | Observe small, separate status updates. Avoid redrawing every knob whenever a meter changes. |

The app delegate owns one `@Observable` Studio shared through the SwiftUI environment. The bass panel receives it as an explicit input. The table describes the intended division as more instruments are added. Preserve the existing call names, parameter IDs and take format across the bridge.

### Acceptance test

- [x] Play a 16-step drum pattern against a seven-step bass line at 120 BPM. Verify the rendered downbeats coincide again after 112 steps, or 14 seconds, at both 44.1 and 48 kHz.
- [x] Change tempo and swing during playback. Verify both instruments follow the same clock. Queue a bass bank and check the change lands on the next bar.
- [x] Close and reopen each instrument and the launcher during muted playback. Verify the transport keeps running. The offline test also rejects a second host.
- [ ] Listen for dropouts during panel changes and verify edits across a relaunch.
- [x] Use Space from each window and verify one transport change per press. Switch drum banks with the keyboard while keeping the bass on A.
- [ ] Check complete keyboard navigation and VoiceOver labels.
- [ ] Quit and relaunch with a second display attached, then without it. Restore the workspace with playback stopped.

## 3. Modular cable trial — built, hands-on checks pending

The SwiftUI case exposes studio signals, an LFO, oscillator, filter, envelope, VCA and two outputs. One layout supplies socket positions, hit testing and cable drawing. The engine owns the signal path.

- [x] Support click-to-connect, dragging a loose end, cancellation, unplugging and a keyboard alternative in the Patch menu.
- [x] Verify the starter patch, fan-out to both outputs, silence after unplugging, invalid connections and saving a reordered rack. Check socket positions at several widths.
- [x] Expose all 51 inputs and 73 outputs, eight sequence banks, Conductor, the scope and both sample players. Verify stereo import, playback past 15 seconds, loop and cut offline.
- [ ] Test a large recording and session restore on a live device. Add excerpt selection and patch library support. Activate the reserved Studio In sockets as their instruments arrive.
- [ ] Move panels, scroll, resize and change display scale during playback. Check both ends stay attached and the routing stays unchanged.
- [ ] Try overlapping leads, hover highlighting, Escape and keyboard patching by hand.

## 4. Migration decision — 22 December 2026

Compare release builds on the same Mac, output device, buffer size, sample rate and musical loop. Record idle and playing CPU, memory, control response, redraws and audio dropouts. Repeat while moving windows and editing patterns. Compare keyboard access, readability and ease of playing by hand.

For a playback comparison, open existing songs in both apps and compare the audio at the same sample rate. Repeat after saving and reopening copies in SwiftUI. Check timing, instrument settings, automation, sample playback and levels. Resolve differences and verify performance, reliability and recovery before switching users over.

### Song compatibility

- [x] Open every current example, edit copies, reload them in Native and check the saved version 1 fields independently. Preserve untouched instruments, mixer, arrangement and takes.
- [x] Support New, Open, Save, Save As, local session restoration and separate recovery copies. Refuse newer versions and conflicting overwrites.
- [ ] Check native panels, cancellation, unexpected termination and recovery on a live Mac with a large embedded recording.
- [x] Play saved arrangements and Live cues for native instruments. Verify section order, fills, loops, tempo changes and mode switching offline.
- [ ] Compare complete arrangements and rendered audio once all instruments and the mixer are available.

## 5. Native Song Arranger — 0.2.5, hands-on checks pending

In 0.2.4 the Song window (⌘8) follows an existing order and lets you cue sections in Live mode. In 0.2.5 you can build an arrangement from a local session or edit an existing song in the same window.

- [x] Create, name, rename, duplicate and delete sections. Show what happens to repeated entries before deleting a section.
- [x] Add sections to a colour-coded timeline. Size blocks by bar count, highlight the playing part and show total parts and bars.
- [x] Drag blocks to reorder them and provide keyboard controls. Repeat or remove an occurrence independently of the section it references.
- [x] Edit the selected section in an inspector. Set bars and tempo, including the option to keep the current tempo. Choose each instrument’s bank, last-bar fill and mute, and set pedal states.
- [x] Keep Live pads in sync with section edits. Let Rust handle next-bar cues and playback timing.
- [x] Save and recover arrangement edits. Preserve settings for instruments that Native cannot yet play, along with mixer data, takes and unknown fields.
- [x] Update the native guide with an illustrated walkthrough.

### Acceptance test

Use the [0.2.5 test sheet](native/testing-0.2.5.md) or its [printable edition](native/testing-0.2.5.html).

Start with an empty local session. Create **Roadside** with eight bars, Modular bank A and the other instruments silent. Add it to the order and check that it loops. Add a second section with a tempo change and a last-bar fill. Repeat Roadside, move one occurrence and remove the other. Check the bar total and cue both sections in Live mode. Save a copy and reopen it in both apps to verify the order, section settings and playback of the native parts.

## 6. Migration order

| Order | Work | Evidence for completion |
| --- | --- | --- |
| 1 | Song files and playback (0.2.3–0.2.4) | Complete the hands-on recovery and playback checks above. |
| 2 | Native Song Arranger (0.2.5) | Build and edit the Roadside arrangement above and verify it in both apps. |
| 3 | Vector-9, Nova-6 and Orbit-1 | Match the original patterns, keyboard focus, live notes and recorded controls. |
| 4 | Mixer, effects, meters and mastering | Compare levels, dynamics and loudness with the existing renderer. |
| 5 | Takes, remaining Modular features and export | Replay takes and embedded recordings. Compare mixdowns and seven aligned stems. |
| 6 | Packaging, Help and workspace presets | Test a clean install and an upgrade with existing songs. Try saved layouts for writing, mixing and performance. |

### Playback benchmark — acid_1.json

Use a working copy of `~/Music/Pulsar/acid_1.json` outside the repository. Keep the original unchanged. The song has eight parts totalling 140 bars at 120 BPM. Compare the same passages in both apps. Disable the take on the comparison copy for the first two checks so recorded moves do not mask differences in the arrangement.

- [x] **0.2.6 — Vector-9 offline.** Checked the sounding bank across 140 bars, the loop and audio on all 15 solo bars.
- [ ] **Vector-9 listening test.** Start in Song mode. Listen for bank B from the first beat of the 16-bar Intro, fill C on bar 16 and bank A as Acid in starts. Check bank D at Peak. Verify the drum sound and timing against the full studio.
- [x] **0.2.7 — Nova-6 offline.** Checked all 140 bars, including 112 with Nova-6 selected. Isolated bank A and measured chord attacks at steps 3 and 11.
- [ ] **Nova-6 listening test.** Compare bank A in Acid in, Groove, Break and Peak. Check it sits out Build and Outro.
- [ ] **Recorded takes.** Enable the saved take in both apps. Compare playback of the 7,414 recorded events, including the first parameter moves near the end of bar four. Check that stopping and restarting restores the starting settings.

### Orbit-1 — 0.2.8

- [x] Check all 48 bars of Glass Harbour offline, including bank changes, isolated Orbit levels in each section and the return to Mist. Verify step 64, transpose, Hold and playing immediately after Stop.
- [ ] Play Glass Harbour in both apps. Check Orbit sits out Mist and its direct output is muted in Lights and Home. Listen for bank A in Crossing and bank B in Far bank and Still water.
- [ ] Test a 64-step lead, page following, ties, keyboard focus, arpeggiator Hold and key transpose by hand.

### Mixer — 0.2.9

- [x] Share levels and mutes across windows. Load and edit seven strips, inserts, sends, master effects and loudness metering.
- [x] Test solo, left and right pan, dry mute, wet tails, peak readings and mixer file compatibility offline.
- [ ] Compare a familiar song in both apps. Check section overrides, independent Modular outputs and insert order after saving a copy.
- [ ] Compare loudness and rendered output against a reference render from the previous release.

### Modular tutorials and fixes

- [x] Add six linked beginner lessons to native Help, from [one cable](native/guide.md#modular-1-hear-one-cable) to two independent mixer outputs. Include offline listening examples.
- [ ] Work through the lessons on a Mac. For each problem, record the starting patch, the last action and the expected and actual sound. Reproduce it, fix it and repeat the lesson.
- [ ] Consider four or more independent Modular outputs later. Keep the existing two outputs compatible with old songs and mixer settings.

### 0.2.10 — engineering housekeeping

- [x] Share panel dimensions, test off-screen restoration with simulated display layouts and check module removals after saving.
- [x] Save snapshots in the background and retain edits made during a save. Test overlapping saves, conflicts and section metadata.
- [x] Run named checks independently and continue after failed expectations.
- [x] Exercise a 115 MB save with a silent Core Audio clock and inspect keyboard shortcuts, Save As cancellation and accessibility labels in a separate app copy.
- [ ] Verify spoken VoiceOver navigation, physical monitor removal and recovery after an unexpected quit during a long session.

### 0.3.0 — stereo WAV export

- [x] Render the order, panel patterns or a bar count in the current mode, including embedded samples.
- [x] Offer 44.1 and 48 kHz, dithered 16-bit and 24-bit PCM, an optional effects tail and loudness targets.
- [x] Keep playback independent, show progress, support cancellation and report duration, peaks and loudness.
- [ ] Check a long export while playing through a physical audio device.

### 0.3.1 — performance recording and playback

- [x] Add Record, Play Take and Clear to Studio with dedicated Mixer and Song buttons.
- [x] Save, restore and replay performance calls in the version 1 format and export the take to stereo WAV.
- [x] Check the timed master fade on replay and in a WAV. Load all 7,414 moves from a copy of acid_1.json and play through 140 bars offline.
- [ ] Check a hands-on mixer performance and replay on a physical audio device.

### 0.4.0 — hardware panels

See [the design notes](design.md#where-it-stands) for the look of each window.

- [x] Build the Studio Deck parts and redraw Squelch-03 and Pulsar-16.
- [x] Redraw Vector-9 and Nova-6 in Bakelite.
- [x] Redraw Orbit-1 in Bakelite and Studio as a Studio Deck.
- [x] Redraw the Mixer as a Studio Deck, with a unit for each effect.
- [x] Redraw Song as a Studio Deck, with the track length.
- [x] Redraw Modular, with a faceplate for each of its 40 modules.
- [x] Record a take in passes, one instrument at a time, with the earlier moves playing back.
- [x] Redraw Export Audio as a Studio Deck.
- [x] Remove controls the redrawn panels no longer use.

### Remaining native work

- [x] Retire the JavaScript interface and its app shell. Check saved songs without Node.
- [ ] Add seven aligned stems to the native export controls.
- [ ] Review Modular patch storage, layout tools and keyboard access against the previous release.
- [ ] Test recovery and large sessions on a live Mac.

### Native app icons

- [x] Design and bundle a dedicated Pulsar Native app icon set.
- [ ] Check small and Retina sizes in Finder, the Dock and the app switcher against light and dark backgrounds.

### Proposed shortcuts for the native studio

| Shortcut | Window |
| --- | --- |
| ⌘0 | Studio |
| ⌘1 / ⌘2 | Pulsar-16 / Vector-9 |
| ⌘3 / ⌘4 / ⌘5 | Squelch-03 / Nova-6 / Orbit-1 |
| ⌘6 / ⌘7 / ⌘8 | Modular / Mixer / Song |

Studio, Pulsar-16, Vector-9, Squelch-03, Nova-6, Orbit-1, Modular, Mixer and Song use the shortcuts above. The focused drum, bass, chord or lead window takes ⌥1–8 for banks, ⌘C for copy and ⌘V for paste.

## 7. XY pad — to explore

**Goal** — Play the song from one puck. Pulsar Drift blends recordings on its XY pad. Here the pad blends what the instruments are doing, so a point between two corners is a new groove.

Corners start as song sections, or something close to them. A section already holds a bank and fill per instrument, mutes, Echo and Hall switches, bars and tempo. It holds no levels or knob settings, and synth settings belong to the instrument rather than the bank. Blending sound as well as patterns needs a snapshot of those added.

| What | Proposed behaviour between corners |
| --- | --- |
| Levels, sends, cutoff, decay and other continuous controls | Glide by the puck's distance from each corner. A mute becomes a fade. |
| Drum patterns | Choose each hit from the corners' banks, weighted by the puck. Save the random seed so a take and its export agree. |
| Bass, chords and leads | Play the nearest corner's bank and change on the bar. Never average notes. |
| Tempo | Stay with the transport. |

### Order of work

Check each live change against take replay and the resulting WAV.

- [ ] **1. Modular X and Y.** Add two sockets to Studio In carrying the puck position. Sweep a filter with X and an LFO rate with Y.
- [ ] **2. Glide.** Assign four sections, each with a snapshot of levels, sends and a few synth knobs. Isolate each corner, then cross the centre and listen for jumps. Decide here whether the pad earns its place before going further.
- [ ] **3. Drums.** Move from a sparse bank to a busy one on Vector-9. Replay the same seed and compare the hits.
- [ ] **4. Melodic banks.** Cross between two bass lines and check the change lands on the bar.
- [ ] **5. Record and export.** Record puck moves in a take. Compare the export with the replayed performance.

### Open questions

- Are corners sections themselves, or separate snapshots that can start from a section?
- Do snapshots belong in every section, where Song mode could use them too, or only on the pad?
- What does the pad do to Song mode's order and fills while it is in use?
- Which knobs glide by default, and does touching a knob take it back from the pad?
- How do instruments with different pattern lengths behave when their bank changes?
