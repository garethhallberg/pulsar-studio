# Pulsar Modular — design notes

First playable case, 14 December 2026. See [Tutorial 16](tutorials.md#tutorial-16-your-first-patch) and [Seven Steps](../songs/Seven%20Steps.pulsar.json).

## What you can play today

Open Modular with ⌘4. The five starting rails hold Conductor-8, Noise, Sample & Hold, Quantiser, Slew Limiter, an oscilloscope, two oscillators, two envelopes, two VCAs, a low-pass filter, an LFO, a bipolar two-input mixer, an eight-step sequencer with banks A–H, a Euclidean gate generator, two outputs and a Studio In rail. Start runs the case. Stop silences it, including drones. Output 1 plays on the Modular strip and Output 2 on its own Modular 2 strip, each with the usual pedals, EQ, mute and solo. A section mute on the Modular row mutes both. Choosing — for the bank takes the case out of the section, clears active gates and ignores incoming triggers until it returns.

Studio In (14 December 2026) turns what the other boxes play into voltages:

| Sockets | Source | Signals |
|---|---|---|
| 4–5 | Orbit-1 | pitch, gate |
| 25–28 | Squelch-03 | pitch, gate, accent (high while an accented note's gate is open), slide (high while a note slides into the next) |
| 29–30 | Nova-6 | pitch of the newest note (the lowest note of a chord, each arpeggio note), gate while a note or chord sounds |
| 31–36 | Pulsar-16 | BD, SD, CP, CH, OH, accent |
| 37–42 | Vector-9 | BD, SD, CP, CH, OH, accent |
| 43–44 | Song | a pulse on every bar; a pulse when a section starts (Song mode with an order, or Live mode) |

Drum, accent, bar and section signals are 5 V gates 45% of a step long, raised on the step the sequencer plays them, so swing carries through. A box keeps playing when its signals are patched: mute its strip to hear only the case. Pitches use the same 1 V per octave with 0 V at C3.

The sample loop in `pulsar-engine/src/modular.rs` reads every cable from the previous sample. Each input selects one of 64 outputs or silence. One output can feed several inputs. Each cable adds one sample, including in feedback loops, independently of the device buffer. Pitch is 1 V per octave with 0 V at C3. Gates are 5 V and audio is nominally ±5 V. Each output blocks DC and limits peaks before the mixer.

Unit 5 uses parameter IDs 50–70 for knobs, 80–98 for connections (98 is Output 2) and 100–163 for notes (0 rest, 1–25 C2 to C4). Unit 6 is the Modular 2 strip: level, mute and the mixer ids only. The patch is shared across banks. Takes record wiring and knobs. Notes stay in the song. Older songs open with no cables and no modular bank in their saved sections.

The sections below describe the wider plan. Studio Out, movable modules and the full set of rhythm controls remain open work.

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

## Conductor-8 and the oscilloscope

Inspired by [Pamela’s NEW Workout](https://busycircuits.com/pages/alm017/). See [Tutorial 17](tutorials.md#tutorial-17-conducting-a-sequence) and [Tutorial 18](tutorials.md#tutorial-18-read-the-oscilloscope).

- Outputs 17–24 follow the engine's swung beat position. Each has a rate from ÷64 to ×16. Choose Gate, Sine, Triangle, Random, Decay or Euclid. Phase delays a cycle. Width controls gate duration, triangle peak or decay length. Level is the peak voltage, with a positive or bipolar range.
- Chance skips entire cycles. A hash of the song seed, output number and cycle selects the skips and random voltages. Repeat limits the random pattern to 1–64 cycles. Zero leaves the cycle count unrestricted. Start resets the count.
- Parameters 170–249 have ten fields per output in order of rate index, shape index, level, width, phase, chance, length, hits, repeat and bipolar switch. Parameter 250 selects the scope span. Parameter 251 stores the seed.
- Inputs 93–96 are Clock and Reset for Sequence and Euclidean respectively. Each clock advances on the rising edge at 1 V. Reset selects the first step on the next edge, including a simultaneous edge. Unpatched clocks use the studio sixteenths. Panel Solo and Mute apply to both outputs. The Mixer keeps separate switches for each. A mixed state is shown as 1/2.
- Input 97 is a passive probe. Each of 160 time slices captures minimum and maximum voltage in a preallocated ring. The meter report appends 64 voltage readings, two playheads and 160 pairs of extrema. The short channel previews show snapshots at the meter rate. Use the main trace to inspect narrow pulses.

## Generative synthesis roadmap

### Phase 3 — let the patch choose the notes

Items 1–4 are playable. Load **Steps**, **Tuned** or **Glide** and follow [Tutorial 20](tutorials.md#tutorial-20-catch-a-voltage). Open [The Machine Composes](../songs/The%20Machine%20Composes.pulsar.json) for the complete song.

Outputs 45–48 carry white noise, held voltage, quantised pitch and slew. Input parameters 252–255 select the signal, clock, quantiser pitch and slew input. Parameters 256 and 257 choose the root and scale. Knobs 68–70 control noise range (±0–5 V), rise and fall (0–1 second per volt). Older patches open with these inputs disconnected, ±1 V noise and C natural minor.

Noise uses the saved Conductor seed and starts a fresh stream every 1/96 beat. The default clock samples the same values at both export rates. Free-running clocks or pulses between these boundaries can catch different samples. The hold captures on a rising crossing of 1 V. The quantiser rounds ties upwards. Slew moves linearly, with separate rates for rising and falling voltages.

1. **Noise and Sample & Hold.** Patch noise to the signal input and a Conductor-8 gate to the clock input. Capture one voltage per rising edge and hold it until the next. Check the steps on the scope. Save the random seed so a take and its export agree.
2. **Quantiser.** Map incoming pitch to notes in a chosen key and scale at 1 V per octave. Start with C minor. Compare the raw staircase with the tuned melody and try other scales and modes.
3. **Slew Limiter.** Put it after the quantiser to glide between notes. Compare a slow rise with a fast fall. Check the time to reach a target at both export sample rates.
4. **First example song, *The Machine Composes*.** Conductor-8 output 1 clocks both playheads at ×2. The bar pulse resets them together. The Euclidean gate triggers Sample & Hold and Envelope A on steps 1, 4 and 7. The Sequence gates Envelope B in the gaps. Both pitches come from the same D minor pentatonic quantiser, with slew on B. [Follow the patch](tutorials.md#the-machine-composes).
5. **Logic, sequential switching and voltage controls.** Combine gates with AND, OR and XOR. Switch between phrases using a clock and reset. Add dedicated attenuverters and offsets so shaping a voltage leaves the audio mixer free.

### Lessons (20–23 available, 24–27 planned)

| Tutorial | Experiment |
| --- | --- |
| 20 | Capture noise with Sample & Hold and watch the voltage steps |
| 21 | Turn random voltages into a melody with a quantiser |
| 22 | Keep the same voltages and change the scale or mode |
| 23 | Use slew to glide between notes |
| 24 | Combine rhythms with logic |
| 25 | Switch between phrases to make a longer pattern |
| 26 | Build a self-generating ambient piece |
| 27 | Perform a Berlin School track |

### Make room in the case

**Edit layout** rearranges panels on up to ten rails. Each panel uses its first socket as a stable key, for example `i2` for VCO A and `17` for Conductor-8. Keep that socket first if a module gains ports. The optional `units.mod.layout` holds ordered `rails`, `folded` flags and `zoom` (60–150%). Ignore duplicate and unknown keys. Missing layouts start with the original five rails. A cable to an absent panel brings it back.

The two extra groups each add a VCO, envelope, VCA, LFO, filter, mixer and slew limiter. Outputs 49–56 and 57–64 carry saw, square, envelope, VCA, LFO, filter, mix and slew. Knobs 300–311 and 312–323 set tune, ADSR, rate, cutoff, resonance, mix A/B and rise/fall. Inputs 330–338 and 339–347 select pitch, gate, VCA in/CV, filter in/CV, mix A/B and slew in. The audio thread skips the extra groups until a cable uses one of their sockets.

Dragging, folding and zooming send no engine calls. Duplicating copies knob settings into a free compatible slot. Removing a module unplugs its inputs and every outgoing lead. Those changes use the same parameter calls as patching by hand. **My patches** stores named snapshots in local storage independently of the song, leaving the two output levels and mutes with the mixer. See [Arrange your case](tutorials.md#arrange-your-case).

### Later sound sources and processors

Explore complex oscillators and frequency modulation, wavefolders, low-pass gates, function generators, multimode and formant filters, and modular percussion. Follow those with experiments in granular synthesis, tape loops and sample manipulation. Choose the order as musical projects call for them.

## Open questions

- Name for the case, and for the Euclidean module.
- Mono cables only, or polyphonic cables later (would let Nova-6 play a full polyphonic modular voice)?
- How many outputs reach the Pulsar mixer — probably several (e.g. four) now that the case may carry whole tracks.
- The reverse direction: a **Studio Out** module sending modular CV to other boxes' knobs (e.g. an LFO on the Squelch-03 cutoff)?
