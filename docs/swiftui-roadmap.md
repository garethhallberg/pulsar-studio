# Pulsar Studio — SwiftUI roadmap

**Pulsar Native 0.2.0 — Squelch-03 and Pulsar-16 now play in separate windows on one Rust clock.** Keep both instruments visible, switch focus with a click or shortcut, and close either panel without interrupting the music.

The full [Pulsar Studio app](design.md) remains available throughout the experiment. The two-instrument build is playable. The next experiment is the Modular cable trial. A decision on moving the whole studio to SwiftUI comes after the two-instrument trial and a separate test of Modular patch leads.

## 1. Standalone Squelch-03 — built

- [x] Connect a SwiftUI panel to the existing Rust voice, sequencer and Core Audio host.
- [x] Implement eight banks, variable pattern length, note audition, accent, slide, octave shifts, copy, paste and randomise.
- [x] Keep the prototype's settings and patterns separate from studio songs.
- [x] Exercise audio output, mute, audition, bar changes and seven-step wrap with the offline renderer.

The [original single-window build](https://github.com/garethhallberg/pulsar-studio/tree/f461daf/app/squelch) is retained in Git history. [Tutorial 3](tutorials.md#tutorial-3-squelch-03-an-acid-bass-line) gives the starting pattern.

The first hands-on comparison favoured the native controls. We still need measurements under the same musical load.

## 2. Shared transport and two instruments — built, workspace checks pending

Run `app/squelch/build.sh` and `open "target/Pulsar Native.app"`. The app has a Studio launcher and two independently resizable instrument windows. Each has its own window shortcut. AppKit saves panel frames. The app keeps its local patterns separate from the standalone Squelch prototype and full studio.

### Who owns what

| Owner | Responsibility |
| --- | --- |
| App-level Studio model | Own one engine connection, song edits, transport controls and instrument models. Create the model once and pass the same instance into every scene through the SwiftUI environment. |
| Instrument model | Share patterns, parameters, mute and level across the instrument, launcher and future mixer. Keep edited and sounding banks distinct. |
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

## 3. Modular cable trial

Build a small case with an oscillator, filter and output. Draw curved leads from socket positions in a shared coordinate space. Keep the routing in the engine and the lead geometry in the view.

- [ ] Support click-to-connect, dragging a loose end, cancellation, unplugging and a keyboard alternative.
- [ ] Move panels, scroll, resize and change display scale. Check that both ends remain attached and the routing stays unchanged.
- [ ] Test one output feeding several inputs, invalid connections and overlapping leads. Make the selected signal path easy to follow.

## 4. Decide whether to migrate

Compare release builds on the same Mac, output device, buffer size, sample rate and musical loop. Record idle and playing CPU, memory, control response, redraws and audio dropouts. Repeat while moving windows and editing patterns. Compare keyboard access, readability and ease of playing by hand.

Proceed when the two-window trial preserves timing and saved work, the cable trial is usable and the measurements support a move. Record the results and decision here. If a trial falls short, keep the current studio and address the specific problem before porting more panels.

## 5. Expand the studio — conditional

| Order | Work | Evidence for completion |
| --- | --- | --- |
| 1 | Song files, autosave, recovery and takes | Open existing fixtures, round-trip copies and compare playback. Reject malformed data and preserve unknown future versions by refusing unsafe saves. |
| 2 | Vector-9, Nova-6 and Orbit-1 | Match the original patterns, keyboard focus, live notes and recorded controls. |
| 3 | Mixer, effects, meters and export | Compare mixdowns, loudness and seven aligned stems with the existing renderer. |
| 4 | Song arranger, Live pads and full Modular | Replay section cues, layouts, cables and embedded recordings from example songs. |
| 5 | Packaging, Help and workspace presets | Test a clean install and an upgrade with existing songs. Try saved layouts for writing, mixing and performance. |

### Proposed shortcuts for the native studio

| Shortcut | Window |
| --- | --- |
| ⌘0 | Studio |
| ⌘1 / ⌘2 | Pulsar-16 / Vector-9 |
| ⌘3 / ⌘4 / ⌘5 | Squelch-03 / Nova-6 / Orbit-1 |
| ⌘6 / ⌘7 / ⌘8 | Modular / Mixer / Song |

Studio, Pulsar-16 and Squelch-03 use the shortcuts above. The focused instrument takes ⌥1–8 for banks, ⌘C for copy and ⌘V for paste. The full studio retains its existing shortcuts.
