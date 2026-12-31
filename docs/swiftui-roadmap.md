# Pulsar Studio — SwiftUI roadmap

**Now: 0.4.1**, 30 December 2026. Every window is drawn as hardware. The [design notes](design.md#where-it-stands) describe each one, and the [tutorials](native/guide.md) are in the app under **Help → Pulsar Native Tutorials**. 0.4.1 fixed the findings of the [0.4.0 review](review-0.4.0.md).

**Next: 0.5.0**, new pedals and a shelf for Modular patches.

Keep the lessons and screenshots in step with every change to a window. Each stage is built, tried by hand and then committed.

## 0.5.0 — pedals and My Patches

### Pedals

Every mixer channel has four insert slots and Squeeze is the only pedal that fits them. Add two more, so a slot can hold any of the three.

- [x] **Let a slot hold any pedal.** Give each slot a kind in the engine, the bridge and song files. Songs saved before 0.5.0 must open with their Squeezes in the same order and sound the same.
- [x] **Scorch**, an overdrive. Drive, Tone, Mix and Level. The Drive already on each channel is a gentle warmth. This one clips harder and has a tone control to tame the fizz. Try it on Squelch-03.
- [x] **Swirl**, a phaser. Rate, Depth, Feedback and Mix. Try it on Nova-6 and the hats.
- [x] **Choose and arrange.** Pick a pedal when adding to an empty slot. Give each its own look in the Mixer. Moving, bypassing and removing work as they do for Squeeze.
- [ ] **Check the sound.** Switching a pedal on or off mustn’t click, extreme settings must stay bounded, and a WAV must match what you heard. Record a pedal’s knobs in a take and play them back.
- [x] **Lessons.** One for each pedal, with settings to start from.

Decided: the phaser follows the tempo, with a free-running setting too. A song that uses the new pedals still opens and plays in an older version, without them. A take recorded while a new pedal is in a slot needs 0.5.0.

### Idle use

- [x] **One clock for the meters.** Each display had its own timer and kept redrawing in silence, using most of a processor core. Now only a display that has changed redraws.
- [x] **Leave the sound running after a late buffer.** The app closed and reopened the audio output whenever one buffer was late, leaving a gap. Now it reopens only when the output is lost or its format changes.
- [x] **Lighter Nova-6 and Orbit-1.** They repeated the same slow sums for every sample. The sound is identical.
- [x] **Measure it** on the Mac with Studio and Mixer open. It uses about 6% of a core stopped and 34% playing. Before this work it used 60–94% while idle.
- [x] **Switch the sound output** while playing. The music carries on between headphones and a Bluetooth speaker.

### My Patches

The previous app could keep Modular patches and load them into any song. Bring that back as a shelf in the Modular window.

- [ ] **Save** the case under a name: its modules and their positions, leads, knobs, Conductor settings and all eight Sequence banks. Patches stay on this Mac, separate from songs.
- [ ] **Load** a patch into the current song. Leave Out 1 and Out 2 levels, mutes and the song order alone, as before. Offer a way back to the patch it replaced.
- [ ] **Rename and delete**, asking before a delete.
- [ ] **Start with a few patches** taken from the lessons, so the shelf isn’t empty.
- [ ] **Check** that a damaged or unfamiliar patch file is refused without touching the case.
- [ ] **Lesson.** Save the patch from [Modular 4](native/guide.md#modular-4--soften-the-edges) and load it into a new song.

Decided: a patch remembers the names of the recordings in Sample A and B and leaves the recordings out, because they can be very large.

## Later

In no fixed order. More ideas are in [Future development](future-dev.md).

- **Stems.** Export seven aligned WAVs, one for each mixer channel. The previous app had this.
- **XY pad.** Play the whole song from one puck. [Planned below](#xy-pad--to-explore).
- **Undo and redo** across the studio.
- **MIDI input** for a keyboard or controller, once there is one to test with.
- **Modular extras.** Compare keyboard access and layout tools with the previous release. Choose which part of a long recording to load. Consider more than two outputs.
- **Installing.** Test a clean install and an upgrade with existing songs.

## Checks to do by hand

The build runs 20 groups of checks without a sound card. These need a person, a Mac and some speakers.

**Sound and performance**

- [ ] Unplug headphones and switch the output device while playing.
- [ ] Move, scroll and resize windows while playing and listen for dropouts.
- [ ] Export a long song while playing.
- [ ] Record a mixer performance and play it back.

**Files and recovery**

- [ ] Load a very large recording, save the song and open it again.
- [ ] Force the app to quit during a long session and check what it recovers.
- [ ] Quit with a second display attached and reopen without it.

**Playing**

- [ ] Work through the six [Modular lessons](native/guide.md#modular-1--hear-one-cable) by ear. For any problem, note the starting patch, the last action and what you expected to hear.
- [ ] Play a 64-step Orbit-1 line with ties, Hold and key transpose.
- [ ] Listen to all of Glass Harbour and check that each instrument comes and goes where Song says.

**Access and appearance**

- [ ] Reach every control with the keyboard and with VoiceOver.
- [ ] Look at the app icon in the Finder, the Dock and the app switcher, in light and dark.

## Built so far

| Version | What it added |
| --- | --- |
| Before 0.2.3 | Squelch-03 as a native window, then a shared clock with Pulsar-16 and a first Modular case |
| 0.2.3 – 0.2.5 | Song files, recovery copies, Song and Live playback and the arranger |
| 0.2.6 – 0.2.8 | Vector-9, Nova-6 and Orbit-1 |
| 0.2.9 | The Mixer, its effects and loudness meters |
| 0.2.10 | Background saving, window restoration and separate named checks |
| 0.3.0 | Stereo WAV export |
| 0.3.1 | Recording, replaying and exporting a performance |
| 0.4.0 | Every window redrawn as hardware, and takes recorded in passes |
| 0.4.1 | Fixes to replacing takes, the Song timeline and small windows |

SwiftUI has been the only interface since 25 December 2026. The previous app is in Git history at `65afebe`. The step-by-step plan for the move, including its comparisons with that app, is in the [0.4.0 version of this page](https://github.com/garethhallberg/pulsar-studio/blob/1b7cd49/docs/swiftui-roadmap.md).

## XY pad — to explore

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
