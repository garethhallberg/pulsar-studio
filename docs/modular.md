# Pulsar Modular — design notes

First playable case, 14 December 2026. See [Tutorial 16](tutorials.md#tutorial-16-your-first-patch) and [Seven Steps](../songs/Seven%20Steps.pulsar.json).

## What you can play today

Open Modular with ⌘4. The six starting rails hold Conductor-8, Noise, Sample & Hold, Quantiser, Slew Limiter, an oscilloscope, two oscillators, two envelopes, two VCAs, a low-pass filter, an LFO, a bipolar two-input mixer, an eight-step sequencer with banks A–H, a Euclidean gate generator, two outputs, Studio In, Logic, Sequential Switch, Voltage A/B and two sample players. Start runs the case. Stop silences it, including drones. Output 1 plays on the Modular strip and Output 2 on its own Modular 2 strip, each with the usual pedals, EQ, mute and solo. A section mute on the Modular row mutes both. Choosing — for the bank takes the case out of the section, clears active gates and ignores incoming triggers until it returns.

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

The sample loop in `pulsar-engine/src/modular.rs` reads every cable from the previous sample. Each input selects one of 73 outputs or silence. One output can feed several inputs. Each cable adds one sample, including in feedback loops, independently of the device buffer. Pitch is 1 V per octave with 0 V at C3. Gates are 5 V and audio is nominally ±5 V. Each output blocks DC and limits peaks before the mixer.

Unit 5 uses parameter IDs 50–70 for knobs, 80–98 for connections (98 is Output 2) and 100–163 for notes (0 rest, 1–25 C2 to C4). Unit 6 is the Modular 2 strip: level, mute and the mixer ids only. The patch is shared across banks. Takes record wiring and knobs. Notes stay in the song. Older songs open with no cables and no modular bank in their saved sections.

**Generative synthesis complete · 15 December 2026.** See [Future development](future-dev.md#modular-experiments) for further experiments.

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

Studio In follows the sequencer at sample positions, including swing. Muting a box at its strip leaves its signals available to the case. The socket table above lists the current sources.

**Euclidean rhythm** uses the shared algorithm in `pulsar-seq`. Length (1–32), Hits and Rotate set the pattern. A ring shows the hits and playhead. Clock and Reset follow the same rules as Sequence. Gate can trigger an envelope or clock another module.

## Conductor-8 and the oscilloscope

Inspired by [Pamela’s NEW Workout](https://busycircuits.com/pages/alm017/). See [Tutorial 17](tutorials.md#tutorial-17-conducting-a-sequence) and [Tutorial 18](tutorials.md#tutorial-18-read-the-oscilloscope).

- Outputs 17–24 follow the engine's swung beat position. Each has a rate from ÷64 to ×16. Choose Gate, Sine, Triangle, Random, Decay or Euclid. Phase delays a cycle. Width controls gate duration, triangle peak or decay length. Level is the peak voltage, with a positive or bipolar range.
- Chance skips entire cycles. A hash of the song seed, output number and cycle selects the skips and random voltages. Repeat limits the random pattern to 1–64 cycles. Zero leaves the cycle count unrestricted. Start resets the count.
- Parameters 170–249 have ten fields per output in order of rate index, shape index, level, width, phase, chance, length, hits, repeat and bipolar switch. Parameter 250 selects the scope span. Parameter 251 stores the seed.
- Inputs 93–96 are Clock and Reset for Sequence and Euclidean respectively. Each clock advances on the rising edge at 1 V. Reset selects the first step on the next edge, including a simultaneous edge. Unpatched clocks use the studio sixteenths. Panel Solo and Mute apply to both outputs. The Mixer keeps separate switches for each. A mixed state is shown as 1/2.
- Input 97 is a passive probe. Each of 160 time slices captures minimum and maximum voltage in a preallocated ring. The meter report appends 71 voltage readings, two playheads and 160 pairs of extrema. The short channel previews show snapshots at the meter rate. Use the main trace to inspect narrow pulses.

## Generative synthesis roadmap

### Phase 3 — let the patch choose the notes

All five items are playable. Load **Steps**, **Tuned** or **Glide** and follow [Tutorial 20](tutorials.md#tutorial-20-catch-a-voltage). Open [The Machine Composes](../songs/The%20Machine%20Composes.pulsar.json) for the complete song.

Outputs 45–48 carry white noise, held voltage, quantised pitch and slew. Input parameters 252–255 select the signal, clock, quantiser pitch and slew input. Parameters 256 and 257 choose the root and scale. Knobs 68–70 control noise range (±0–5 V), rise and fall (0–1 second per volt). Older patches open with these inputs disconnected, ±1 V noise and C natural minor.

Noise uses the saved Conductor seed and starts a fresh stream every 1/96 beat. The default clock samples the same values at both export rates. Free-running clocks or pulses between these boundaries can catch different samples. The hold captures on a rising crossing of 1 V. The quantiser rounds ties upwards. Slew moves linearly, with separate rates for rising and falling voltages.

1. **Noise and Sample & Hold.** Patch noise to the signal input and a Conductor-8 gate to the clock input. Capture one voltage per rising edge and hold it until the next. Check the steps on the scope. Save the random seed so a take and its export agree.
2. **Quantiser.** Map incoming pitch to notes in a chosen key and scale at 1 V per octave. Start with C minor. Compare the raw staircase with the tuned melody and try other scales and modes.
3. **Slew Limiter.** Put it after the quantiser to glide between notes. Compare a slow rise with a fast fall. Check the time to reach a target at both export sample rates.
4. **First example song, *The Machine Composes*.** Conductor-8 output 1 clocks both playheads at ×2. The bar pulse resets them together. The Euclidean gate triggers Sample & Hold and Envelope A on steps 1, 4 and 7. The Sequence gates Envelope B in the gaps. Both pitches come from the same D minor pentatonic quantiser, with slew on B. [Follow the patch](tutorials.md#the-machine-composes).
5. **Logic, sequential switching and voltage controls.** Combine gates with AND, OR and XOR. Switch between phrases using a clock and reset. Add dedicated attenuverters and offsets so shaping a voltage leaves the audio mixer free.

### Gate and voltage utilities

The sixth rail uses the same one-sample cables as the rest of the case. Existing layouts keep their rails. An old standard utility row also gains Sample A and B. Add panels from Edit layout or load a wiring that uses them.

| Panel | Input parameter IDs | Output sockets | Behaviour |
| --- | --- | --- | --- |
| Logic | 348–349 A/B | 65 AND, 66 OR, 67 XOR | At least 1 V is high. All three outputs run together at 0 or 5 V. |
| Sequential Switch | 350–353 A/B, Clock, Reset | 68 Out, 71 B on | A before the first clock and on its first edge, then B and A alternately. B on is 5 V while B plays. Reset cues A on the next edge, including a coincident clock. Unpatched Clock follows sixteenths. |
| Voltage A/B | 354–355 In | 69–70 Out | Each attenuverter multiplies by −1 to +1, then adds −2 to +2 V. Outputs are bounded at ±10 V. An unpatched input gives a constant offset. |

Parameters 324–327 are Amount and Offset for A, then B. Older songs start with unity gain, zero offset and the new inputs disconnected. The existing parameter calls carry wiring and knob moves in takes and mixdowns.

### Lessons 20–27

[Start Tutorial 24](tutorials.md#tutorial-24-combine-rhythms-with-logic) for the four new wirings.

| Tutorial | Experiment |
| --- | --- |
| 20 | Capture noise with Sample & Hold and watch the voltage steps |
| 21 | Turn random voltages into a melody with a quantiser |
| 22 | Keep the same voltages and change the scale or mode |
| 23 | Use slew to glide between notes |
| 24 | **Crossbeat** — Combine rhythms with logic |
| 25 | **Phrases** — Switch between phrases to make a longer pattern |
| 26 | **Drift** — Build a self-generating ambient piece |
| 27 | **Berlin** — Perform a Berlin School track |

### Make room in the case

**Edit layout** rearranges panels on up to ten rails. Each panel uses its first socket as a stable key, for example `i2` for VCO A and `17` for Conductor-8. Keep that socket first if a module gains ports. The optional `units.mod.layout` holds a `version`, ordered `rails`, `folded` flags and `zoom` (60–150%). Ignore duplicate and unknown keys. Missing layouts start with the six starting rails. A cable to an absent panel brings it back.

The two extra groups each add a VCO, envelope, VCA, LFO, filter, mixer and slew limiter. Outputs 49–56 and 57–64 carry saw, square, envelope, VCA, LFO, filter, mix and slew. Knobs 300–311 and 312–323 set tune, ADSR, rate, cutoff, resonance, mix A/B and rise/fall. Inputs 330–338 and 339–347 select pitch, gate, VCA in/CV, filter in/CV, mix A/B and slew in. The audio thread skips the extra groups until a cable uses one of their sockets.

Dragging, folding and zooming send no engine calls. Duplicating copies knob settings into a free compatible slot. Removing a module unplugs its inputs and every outgoing lead. Those changes use the same parameter calls as patching by hand. **My patches** stores named snapshots in local storage independently of the song, leaving the two output levels and mutes with the mixer. See [Arrange your case](tutorials.md#arrange-your-case).

## Sample playback

Sample A and B use outputs 72 and 73, trigger inputs 49 and 50 (parameters 356 and 357), loop switches 358 and 359 and live Hit/Cut parameters 360 and 361. Rising gates restart the clip at 1 V. An unpatched loop starts with the case. Each player has a single playhead with linear interpolation, short ramps at triggers and up to 20 ms of overlap at a loop seam. The recordings are shared across all banks. A missing case bank resets playback.

The web view accepts local audio files up to 128 MiB. Song and patch data contain only a display name, loop flag and Base64-encoded signed 16-bit little-endian PCM at 24 kHz, at most 21,600,000 mono frames per player. The name never resolves to a file. Takes record Hit, Cut, Loop and cables. Replacing the underlying recording is a song edit.
