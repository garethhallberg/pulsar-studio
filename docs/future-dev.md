# Future development

The [core studio](design.md) and [generative synthesis milestone](modular.md#generative-synthesis-roadmap) are complete as of 15 December 2026, and [dynamics and mastering](mastering.md) steps 1–4 as of 16 December 2026. This is an unprioritised backlog. Choose work here when a musical project or a reliability problem calls for it.

## Where we've got to · 16 December 2026

The meter, Wall, loudness targets and Glue are joined by Drive and four reorderable insert slots on each strip. **Squeeze** is the first pedal. **Duck** can follow kicks, Studio In or case gates. The previous app exported seven aligned dry or mastered stems, which the native app doesn’t do yet. See Tutorials 6, 9 and 32.

## Reliability and Mac checks

- The native renderer now feeds takes independently of animation frames. A Mac recording retained moves either side of minimising the window.
- The export panel warns if a slow tempo could push a render over one hour. The native exporter rejects an overlong render before writing a shortened file.
- Checked fonts, the mixer, Open Song, Export Audio and the native Save panel with the shipped content security policy. A test export produced seven equal-length WAVs.
- **Check on hardware** — unplug headphones during playback. Switching between headphones and a Bluetooth speaker works. Automatic recovery is implemented and renderer handoff is tested. A change of sample rate can reset effect tails and the case.
- **Check from the Dock** — edit a song, choose Quit from the Dock, then Cancel and verify the edit survives. The close event and cancellation are tested in isolation. The native Dock action still needs confirmation.

## Studio enhancements

- **Sections** — add the agreed per-box restart option. Keep free-running patterns as the default. Explore small independent tempo nudges, longer patterns across the rack, more banks and per-instance section overrides.
- **Pedalboards** — Squeeze, Scorch and Swirl are built. Later candidates include fuzz, flanger, chorus, tremolo, auto-wah, bitcrusher, ring modulation, spring reverb, tape saturation and a stereo widening chorus.
- **Editing** — comparable and restorable song snapshots and take trimming. Controls that follow a take are planned for [0.7.0](swiftui-roadmap.md#070--controls-that-follow-a-take).
- **Mixdown** — consider mastering EQ, mid/side Glue and Type 1 MIDI file export if needed.
- **Mac app** — output device selection and bundled fonts. Start and Stop already have a Transport menu.
- **Instruments** — consider a second compact sequenced monosynth, preset rhythm boxes, analogue drums and sample-based Latin percussion.

## Modular experiments

- **Rhythm** — voltage control of Euclidean length, hits and rotation, reverse and invert switches with gate inputs, an off-beat output, multiple rhythms and a pattern generator for the drum boxes.
- **Studio In** — more drum triggers, Orbit-1 accent and slide, Nova-6 voice count, finer clock divisions and run/reset signals. Explore Studio Out for controlling other boxes from the case.
- **Case** — consider additional mixer outputs beyond the current two, polyphonic cables, cable colour and opacity controls and alternative names for the case and rhythm panel.
- **Sound** — complex oscillators, FM, wavefolders, low-pass gates, function generators, multimode and formant filters, modular percussion and more scales. Later experiments could include granular synthesis, tape loops and sample manipulation.
