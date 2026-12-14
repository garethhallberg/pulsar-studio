# Pulsar Modular — design notes

First playable case, 14 December 2026. See [Tutorial 16](tutorials.md#tutorial-16-your-first-patch) and [Seven Steps](../songs/Seven%20Steps.pulsar.json).

## What you can play today

Open Modular with ⌘4. Two fixed rails hold two oscillators, two envelopes, two VCAs, a low-pass filter, an LFO, a bipolar two-input mixer, an eight-step sequencer with banks A–H, a Euclidean gate generator, Orbit-1 pitch and gate and one output. Start runs the case. Stop silences it, including drones. The Modular strip has the usual pedals, EQ, mute and solo.

The sample loop in `pulsar-engine/src/modular.rs` reads every cable from the previous sample. Each input selects one of 16 outputs or silence. One output can feed several inputs. Each cable adds one sample, including in feedback loops, independently of the device buffer. Pitch is 1 V per octave with 0 V at C3. Gates are 5 V and audio is nominally ±5 V. Output blocks DC and limits peaks before the mixer.

Unit 5 uses parameter IDs 50–67 for knobs, 80–92 for connections and 100–163 for notes (0 rest, 1–25 C2 to C4). The patch is shared across banks. Takes record wiring and knobs. Notes stay in the song. Older songs open with no cables and no modular bank in their saved sections.

The sections below describe the wider plan. Extra Studio In sources, more outputs, movable modules, a scope and the full set of rhythm controls remain open work.

## Purpose

Primarily **Gareth's own education in modular synthesis** (13 December 2026). The way of working: Gareth finds modules, techniques and patches; Claude explains how they work and suggests where they could lead for Pulsar. The case grows from what he explores, not from a fixed spec, so the module list below is a starting point rather than a plan to build all at once.

The aim is music good enough to stand on its own — The Analog Session is the touchstone. Gareth expects the case may become his main instrument, with the existing boxes used less (13 December 2026).

### Explored so far

| Date | Found | Led to |
|---|---|---|
| 13 Dec 2026 | RareBreeds' Eugene (VCV Rack Euclidean rhythm generator) | Euclidean module in the first set; possible "Euclid" pattern generator for the drum boxes |
| 13 Dec 2026 | The Analog Session — "N5 From Outer Space" (Alexander Robotnick & Ludus Pinsky, 2009; improvised on 1970s gear incl. a restored Elektor Formant DIY modular) | Ideas: a Formant-style "resonance"/formant filter-bank module; a classic 70s voice (saw VCOs → 24 dB low-pass → ADSRs) as a starter patch; performance-first playing (hands on knobs, captured with take recording); an Italo-style arpeggiated sequence patch as a demo |

## Decisions

A Eurorack-style modular case built **as a unit inside Pulsar**, not a separate app (Gareth, 13 December 2026). It is one more box in the studio:

- Follows the master clock (tempo, swing, start/stop).
- Has its own mixer strip(s), so pedals, sends and the master chain apply.
- Its patch saves in `.pulsar.json` and its sequencer modules have banks A–H, so sections, live mode, take recording and Export Audio all work with it.
- Principles carry over: original module names and panels "in the style of" classics, character over circuit accuracy.

**The case must stand on its own** (follows from the aim above). A whole track should be possible from the case alone: its own sequencers, several voices including drum-style voices, and several outputs to the mixer. Studio In is a bonus, not a dependency. Pulsar's shell (clock, mixer and pedals, sections, take recording, export, song files) is what it keeps from the studio.

**The other boxes can play the case** (Gareth, 13 December 2026).

- A **Studio In** module (working name) exposes jacks for each box:
  - Squelch-03, Orbit-1: gate, pitch (1 V/oct), accent, slide/portamento.
  - Nova-6: gate and pitch of the most recent note (and a voice-count CV); arpeggiator output when it is on.
  - Pulsar-16, Vector-9: a trigger per drum voice (kick, snare, hats…) and accent.
  - Master clock: clock (24 ppqn and 16ths), reset, run, bar and section-change pulses.
- Signals come from the sequencer events at sample positions inside the block, so timing is sample-exact and swing carries through.
- A box can keep playing its own voice or be muted at the mixer, so its pattern drives only the modular.
- Bank and section changes affect the case automatically, because the patterns that feed it change.

**A Euclidean rhythm module is in the first set** (Gareth, 13 December 2026), inspired by RareBreeds' Eugene for VCV Rack. Our own design and original name; no code ported.

- Controls: length (1–32 steps), hits, rotation, with CV inputs for each; reverse and invert as switches with gate inputs.
- Clock and reset inputs (normalled to the master clock's 16ths and reset); trigger out, plus an inverted (off-beat) out.
- Display: a ring of step LEDs showing the pattern and playhead.
- Several with coprime lengths (e.g. 7, 9, 11) give Reich-style phasing patterns; it can drive Vector-9/Pulsar-16 voices via the modular or modular envelopes directly.
- The algorithm (even distribution by Bresenham-style accumulation, then rotation) lives in `pulsar-seq` with unit tests, so it can later also serve a "Euclid" pattern generator on the drum boxes.
- Later: a polyphonic variant (several rhythms in one module) if polyphonic cables arrive.

## Engine sketch

- Modules are thin wrappers over `pulsar-dsp` (oscillators, ladder/303/Juno filters, envelopes, LFOs) plus new pieces (wavefolder, function generator, quantiser, logic).
- New patch graph in `pulsar-engine` (e.g. a `modular` module): preallocated module slots and a cable table, so patch edits need no allocation on the audio thread. Execution order is re-sorted when a cable changes and swapped in at a block boundary.
- Each block, the sequencer's note and trigger events for that block are written into the Studio In jacks before the graph runs.
- Feedback cables read the previous block to start with; shorter per-sample loops later if FM feedback needs them.
- Every jack is audio rate. Voltage convention as floats: 1.0 = 1 V, pitch 1 V/oct, gates 0/5 V, audio ±5 V.
- Cable patching arrives as engine calls like any other knob, so the same call stream drives native, WebAssembly, take recording and mixdown.

## UI sketch

- A fourth view, **Modular** (⌘4), alongside Rack, Mixer and Song.
- A case of two rows of 104HP on the 16" screen; may need to grow (scrolling or a second case) if it becomes the main instrument.
- Drag from jack to jack; sagging coloured patch leads; several cables per output; cable colour and opacity controls.
- Studio In jacks show an activity LED as each box plays.

## First modules

Studio In, Euclidean rhythm, VCO, wavefolder, VCF, VCA, ADSR, function generator, LFO, noise + sample-and-hold, quantiser (with exotic scales), sequential switch, clock divider, step sequencer (banked), mult, mixer, outputs to the Pulsar mixer.
Candidates from exploring: formant/resonance filter bank (Formant-style); analogue-style drum voices (kick, snare/noise, metallic hats) so the case can make a whole track.
Later: West Coast / Buchla-style modules (low-pass gate, complex oscillator), and whatever the exploring turns up.

## Panel improvement for later

Add **Solo** beside Mute on the Modular panel, linked to the Modular strip's Solo button in the Mixer. This lets you audition patches in an existing song while the other boxes keep sending pitch and gate. Blank disconnects only the case, so the rest of the studio can still be heard unless you solo it.

## Open questions

- Name for the case, and for the Euclidean module.
- Mono cables only, or polyphonic cables later (would let Nova-6 play a full polyphonic modular voice)?
- How many outputs reach the Pulsar mixer — probably several (e.g. four) now that the case may carry whole tracks.
- The reverse direction: a **Studio Out** module sending modular CV to other boxes' knobs (e.g. an LFO on the Squelch-03 cutoff)?
