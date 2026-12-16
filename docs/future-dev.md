# Future development

The [core studio](design.md) and [generative synthesis milestone](modular.md#generative-synthesis-roadmap) are complete as of 15 December 2026, and [dynamics and mastering](mastering.md) steps 1–3 plus Duck as of 16 December 2026. This is an unprioritised backlog. Choose work here when a musical project or a reliability problem calls for it.

## Where we've got to · 16 December 2026

Done: the loudness meter, the true-peak Wall, export loudness targets, the new Glue and per-strip **Duck** (kick-keyed). Tutorials 6, 9 and 32 cover them. Next, in order:

1. **Insert slots on each strip** (the Pedalboards item below), then **Squeeze** as the first insert: a per-channel compressor reusing Glue's core (`pulsar_dsp::fx::Glue`), with Mix. See [mastering.md, step 4](mastering.md).
2. **Duck from the case:** let a Studio In trigger or a modular gate key Duck, not just the drum boxes' kick (`Mixer::kick` is the hook).
3. **Stems** for the export (each strip through the same master settings, or dry).
4. The **Reliability and Mac checks** below, especially Dock Quit and the content security policy, which were never confirmed on the Mac.

## Reliability and Mac checks

- Check audio recovery when the default output changes or headphones are unplugged.
- Check background playback and take recording with the window minimised. Take playback currently relies on animation frames to refill the engine queue.
- Warn before an export exceeds the one-hour render limit or remove the limit safely.
- Confirm fonts, panels and file menus under the content security policy, and the unsaved-song prompt on Dock Quit.

## Studio enhancements

- **Sections** — add the agreed per-box restart option. Keep free-running patterns as the default. Explore small independent tempo nudges, longer patterns across the rack, more banks and per-instance section overrides.
- **Pedalboards** — input drive and four reorderable inserts per strip, with smooth bypass. Candidates include overdrive, fuzz, phaser, flanger, chorus, tremolo, auto-wah, bitcrusher, ring modulation, spring reverb, tape saturation and a stereo widening chorus.
- **Editing** — studio-wide undo and redo, comparable and restorable song snapshots, take trimming and controls that follow take playback.
- **Mixdown** — [Dynamics and mastering](mastering.md): meter, true-peak Wall, loudness targets, Glue and Duck are built; Squeeze (needs insert slots) and stems are next. Consider Type 1 MIDI file export if needed.
- **Mac app** — output device selection and bundled fonts. Start and Stop already have a Transport menu.
- **Instruments** — consider a second compact sequenced monosynth, preset rhythm boxes, analogue drums and sample-based Latin percussion.

## Modular experiments

- **Rhythm** — voltage control of Euclidean length, hits and rotation, reverse and invert switches with gate inputs, an off-beat output, multiple rhythms and a pattern generator for the drum boxes.
- **Studio In** — more drum triggers, Orbit-1 accent and slide, Nova-6 voice count, finer clock divisions and run/reset signals. Explore Studio Out for controlling other boxes from the case.
- **Case** — consider additional mixer outputs beyond the current two, polyphonic cables, cable colour and opacity controls and alternative names for the case and rhythm panel.
- **Sound** — complex oscillators, FM, wavefolders, low-pass gates, function generators, multimode and formant filters, modular percussion and more scales. Later experiments could include granular synthesis, tape loops and sample manipulation.
