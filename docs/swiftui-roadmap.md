# Pulsar Studio — SwiftUI roadmap

**Pulsar Native 0.2.2 — the Modular rack now expands.** Pulsar-16, Squelch-03 and a configurable Modular case share one Rust clock. Open Modular with ⌘6, unmute it and press Space to hear the case follow the bass line.

SwiftUI is the chosen direction for Pulsar Studio. The next milestone is opening and saving existing songs safely. Keep the [full studio](design.md) available throughout the migration.

The [Pulsar Native tutorials](native/guide.md) are available offline from **Help → Pulsar Native Tutorials**. Keep the lessons and screenshots in step with each new panel.

## 1. Standalone Squelch-03 — built

- [x] Connect a SwiftUI panel to the existing Rust voice, sequencer and Core Audio host.
- [x] Implement eight banks, variable pattern length, note audition, accent, slide, octave shifts, copy, paste and randomise.
- [x] Keep the prototype's settings and patterns separate from studio songs.
- [x] Exercise audio output, mute, audition, bar changes and seven-step wrap with the offline renderer.

The [original single-window build](https://github.com/garethhallberg/pulsar-studio/tree/f461daf/app/squelch) is retained in Git history. [Tutorial 3](tutorials.md#tutorial-3-squelch-03-an-acid-bass-line) gives the starting pattern.

The first hands-on comparison favoured the native controls. We still need measurements under the same musical load.

## 2. Shared transport and two instruments — built, workspace checks pending

Run `app/squelch/build.sh` and `open "target/Pulsar Native.app"`. The app has a Studio launcher and three independently resizable instrument windows. Each has its own window shortcut. AppKit saves panel frames. The app keeps its local patterns separate from the standalone Squelch prototype and full studio.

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

Before retiring the original app, open existing songs in both apps and compare the audio at the same sample rate. Repeat after saving and reopening copies in SwiftUI. Check timing, instrument settings, automation, sample playback and levels. Resolve differences and verify performance, reliability and recovery before switching users over.

## 5. Migration order

| Order | Work | Evidence for completion |
| --- | --- | --- |
| 1 | Song loading, saving, backwards compatibility, autosave and recovery | Open existing fixtures, round-trip copies and compare playback. Reject malformed data and preserve unknown future versions by refusing unsafe saves. |
| 2 | Vector-9, Nova-6 and Orbit-1 | Match the original patterns, keyboard focus, live notes and recorded controls. |
| 3 | Mixer, effects, meters and mastering | Compare levels, dynamics and loudness with the existing renderer. |
| 4 | Arrangement, Live pads, takes, remaining Modular features and export | Replay section cues, takes, cables and embedded recordings. Compare mixdowns and seven aligned stems. |
| 5 | Packaging, Help and workspace presets | Test a clean install and an upgrade with existing songs. Try saved layouts for writing, mixing and performance. |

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

Studio, Pulsar-16, Squelch-03 and Modular use the shortcuts above. The focused drum or bass window takes ⌥1–8 for banks, ⌘C for copy and ⌘V for paste. The full studio retains its existing shortcuts.
