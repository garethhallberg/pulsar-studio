# Pulsar Native tutorials

For **Pulsar Native 0.7.0** on Mac. Start with a beat and a bass line, then use them to play a second synth and trigger a recording. Each lesson tells you what to listen for. Go straight to [your first Modular patch](#modular-1-hear-one-cable) or [playing a sample](#play-a-recording).

Open this guide from **Help → Pulsar Native Tutorials**. Keep it beside the instrument you’re playing. Click back into a Pulsar window before using keyboard shortcuts.

**[Whole Tracks — Learn by Listening](whole-tracks.md)** pairs four complete recordings with the songs that made them. Jump to a fill, a break or a change of instrument, then try it yourself in the Song window. Also available from **Help → Whole Tracks — Learn by Listening**.

## Find your way around

| Press | Window | What you can do |
| --- | --- | --- |
| ⌘0 | Studio | Set the pace and balance the whole session |
| ⌘1 | Pulsar-16 | Write a drum pattern |
| ⌘2 | Vector-9 | Write a second drum part with crash and ride |
| ⌘3 | Squelch-03 | Play and edit a bass line |
| ⌘4 | Nova-6 | Play chords, pads and arpeggios |
| ⌘5 | Orbit-1 | Write a lead or play a live arpeggio |
| ⌘6 | Modular | Connect signals and play samples |
| ⌘7 | Mixer | Balance seven channels and shape the master |
| ⌘8 | Song | Arrange sections and cue them live |
| ⇧⌘E | Export Audio | Save a stereo WAV |
| Space | Any studio window | Start or stop everything together |
| ⌘Z | Any studio window | [Undo your last change](#undo-a-mistake). ⇧⌘Z puts it back |

![Studio with a level meter, the song display, Record and Start, a strip for each instrument, Mixer and Song](studio-launcher.png)

**Before changing anything**, press **⌘S** to save a copy of your local session as a song. The drum and bass lessons use spare banks. Check yours first. Modular has one current patch. [Save it on the shelf](#keep-your-patches) before replacing its wiring. Loading another recording into a sample slot replaces the app’s copy. Your original file stays where it was.

**Coming from Pulsar Studio?** Click an instrument name in Studio to bring its window forward. Closing a window leaves the instrument playing. Use its **Mute** button to silence it. The Studio **Master** knob controls the whole mix. Use **⌘7** to mix. Press **⇧⌘E** to [export a stereo WAV](#export-a-stereo-wav). Click **Record** to [keep a performance](#record-a-performance).

## Undo a mistake

Turn the wrong knob, wipe a pattern or pull out the wrong lead, and you can go back. It works while you’re playing, and in every window.

1. In Pulsar-16 (**⌘1**), click a few steps. Then drag a knob somewhere silly.
2. Press **⌘Z**. The knob goes back to where you started dragging. Press it again and the last step goes.
3. Press **⇧⌘Z** to put each one back.
4. Look at the bottom of Studio (**⌘0**). The **↶ Undo** and **↷ Redo** keys do the same job, and the line beside them says what has just changed. The **Edit** menu names the next one.

**What counts as one step?** One click, one drag of a knob or one slide along the step keys. Pulsar remembers the last 200 until you quit or open another song. Making a new change after undoing clears Redo.

**What it covers.** Patterns, sounds, levels, mutes, the Mixer, Modular leads and modules, loaded patches, song sections and takes. If the notes you bring back are in another bank, Pulsar switches to that bank so you can see them.

**What it leaves alone.** Choosing a bank, a playback mode or a Live cue isn’t a change to the song, so Undo skips it. It doesn’t bring back a recording replaced in Sample A or B, or a patch deleted from the shelf. Undo waits while you’re recording a take. Undoing a take or a change to the song order stops playback.

## Open a song and save a variation

1. Press **⌘0**. **Local session** is the set of patterns and recordings Native remembers on this Mac. Choose **File → Open Song…** (**⌘O**) and select a version 1 **.pulsar.json** file. If you have the project folder, try **songs/Seven Steps.pulsar.json**.
2. Playback stops when the song opens. Press **⌘6** and scroll to see the imported patch. Press **Space** to hear it. Native follows the saved mode and section order for Pulsar-16, Vector-9, Squelch-03, Nova-6, Orbit-1 and Modular. The saved mix plays too. If **Play Take** is lit, you’ll hear the recorded moves too. Stop and switch it off to hear the panel settings alone.
3. Change the tempo in Studio. A dot beside the title marks unsaved work. Choose **File → Save Song As…** (**⇧⌘S**) and name the copy **Seven Steps Slow.pulsar.json**. Further saves with **⌘S** update this copy.
4. Reopen your copy to check the tempo. Choose **File → Return to Local Session** to restore the instruments you had before opening a file. To start with empty drum and bass patterns, choose **File → New Song** (**⌘N**).

**Saving while you play.** You can keep playing and editing while Studio and Song show **Saving…**. The file contains the changes you made before pressing Save. If the dot remains afterwards, press **⌘S** again to include your latest edits. Wait for the save to finish before opening another song. If you quit during a save, Pulsar waits for it and stays open if the save fails or newer edits remain.

**Recovery.** Native keeps a separate recovery copy after a pause in editing. Save explicitly to update the song on disk. After an unexpected quit, choose **Recover** on the next launch and save the recovered song under a name you choose. If another app has edited your file, use **Save Song As…** to keep both versions.

Recordings travel inside the song. The whole song must fit within **128 MiB**, including the encoded samples. Native saves its panel layout separately inside the file, preserving any earlier layout.

## Play the song order

1. Open **Ghost Circuit.pulsar.json** and press **⌘0**. The highlighted button shows the mode saved in the file. Choose **Song** to follow the arrangement. Some examples, including Seven Steps, start in Pattern.
2. Press **⌘8** or click the silver **Song** key at the bottom of Studio. Start playback. The part playing lights up and a line moves along the song. The **BAR** counter counts within the current section. **2/4** means the second bar of a four-bar section. **TRACK LENGTH** shows how long the whole order lasts, including any tempo changes. **ELAPSED** shows how far you are through it. The order loops after the last block.
3. Click a block to inspect its section. In Song mode, **double-click a block** to jump straight to its first beat. If playback is stopped, the outlined play symbol marks where **Start** will begin. Repeated sections have separate starting points. Finish recording a pass before jumping. **Off** lets an instrument sit out. **Last Fill** substitutes a bank on the last bar. Check the **M** buttons for section mutes. A bank can be active while its instrument is muted.
4. Click **Cue** beside a section to loop it. During playback it takes over at the next bar. Click **Song** to restart the order from the top on the next bar, or **Pattern** to hear the banks selected on the instrument panels.

Song mode with an empty order plays the panel banks. Native saves the playback mode and Live cue with the song.

## Arrange Roadside

Start with a Modular patch you can hear in Pattern mode. For a ready-made patch, open **songs/Roadside.pulsar.json**, save a copy with **⇧⌘S** and skip to step 3.

![Song window with three parts, their start times, and recorded moves for four rows](song-panel.png)

1. From a local session with an empty order, press **⌘8** and choose **+ New Section**. Rename it **Roadside**. Set **Bars** to **8** with the **+** key or by dragging the number. In the **Bank** rows click **A** for Modular and **Off** for the other five instruments.
2. Click **+ Add to Song**. Select **Song** and press **Start**. Listen for the eight-bar loop, then stop.
3. Select **Roadside** and click **Duplicate**. Name the copy **Passing cars**. Set **Bars** to **4**. Press **+** beside **Tempo** and drag it to **132**. A section that says **Keep** carries on at the tempo before it. Click **B** in Modular’s **Last Fill** row, then **+ Add to Song**. The fill uses bank B of the Modular sequencer. You’ll hear a change if the patch uses that sequencer and B differs from A.
4. Click **Roadside** in the section list and choose **+ Add to Song** again. You now have three parts lasting 20 bars. Both Roadside blocks share the same settings. Use **Duplicate** when you want to change just one independently, then add that copy to the order.
5. Drag the last block onto the middle block. Select one Roadside block and click **Remove**. The remaining two parts last 12 bars. **Delete** removes a section and every occurrence after confirmation.
6. Try both **Cue** buttons, return to **Song** and save with **⌘S**. Reopen your copy to check the order.

**Keyboard.** Select a block and use **⌘←** or **⌘→** to move it, **⌘D** to repeat it or **⌘Delete** to remove it. Changing the order during Song playback stops the transport. So does changing a section’s bars while a take is playing. Deleting a section also stops playback. You can keep playing while changing banks, fills, mutes, Echo and Hall.

Each song holds up to 16 sections and 64 order entries. The local session remembers its arrangement on this Mac. Use **Save** to create a song file you can share.

## Start a groove and hear swing

1. Press **⌘0** and select **Pattern**. Drag **Master** down to a comfortable starting level. Drag knobs vertically and double-click a knob to restore its starting value.
2. Check the six **Mute** buttons. A red lamp means muted. Mute Modular, Orbit-1, Nova-6 and Vector-9 and unmute Pulsar-16 and bass.
3. On a fresh install both instruments have a pattern in **A**. Click **Start**. The lamps on the glass count the 16 steps. If you have already edited A, use the next two lessons to build your own patterns.
4. Drag the **BPM** counter to **120**. Press **⌘3** and check the BPM display. Change it there and look back at Studio. Both windows control the same clock.
5. Move **Swing** from zero to about **30%**. Listen for pairs of short and long gaps. If your pattern plays only on odd-numbered steps, add a closed hat on step **04** in the next lesson to hear the delay clearly.

Close the bass window while the groove plays. You should still hear the bass. Press **⌘3** to bring it back, then **Space** to stop.

## Build a beat on Pulsar-16

![Pulsar-16 with a column of knobs for each voice, the pattern on dark glass and sixteen silver step keys](pulsar16-panel.png)

1. Stop playback and press **⌘1**. Pick an unused bank, for example **B**. Set **Length** to **16**. Start with an empty grid. **Clear** erases the selected pattern after confirmation.
2. Click the **BD** key under its knobs to hear the bass drum. The key lights and the step keys below now belong to BD. Click step keys **01**, **05**, **09** and **13**. Those four cells light up in the BD row on the glass. To write several at once, press a step and slide along the row. Each step you cross switches on or off once. This works on the glass and on Vector-9 too.
3. Add the remaining hits below by clicking cells on the glass. Each click switches a cell on or off, whichever voice is selected.

| Row | Steps to light | Listen for |
| --- | --- | --- |
| BD Bass drum | 01, 05, 09, 13 | Four steady beats |
| SD Snare | 05, 13 | The second and fourth beats |
| CH Closed hat | 03, 04, 07, 11, 12, 15 | Two quick pairs between kicks |
| AC Accent | 01, 09 | Extra weight on the first and third beats |

Press **Space**. Take out hats **04** and **12**, then put them back. The extra hats make the swing easier to hear. The accent row affects every voice playing on that step. It makes no sound by itself.

**Shape the kit.** Every voice has its own **Level**, **Tune** and **Decay** knobs, so you can balance the drums while they play without selecting anything first. Point at a knob to read its value in the display at the top. On the snare, the Decay knob sets **Snappy**. **AC** has one knob, for how much the accents lift. **Kit Level** at the bottom sets the whole machine.

**Read the bank keys.** The amber key is the bank you are editing. An amber lamp marks a bank with a pattern in it and a red lamp marks the bank you can hear.

**Try a variation.** Stop, click **Copy**, choose another unused bank and click **Paste**. Add **CP Clap** on **13**. Start playback and switch between the two patterns. The new pattern comes in at the next bar. The letter beside the instrument in Studio shows which bank is playing and an arrow marks a queued change.

## Build a Vector-9 pattern

Press **⌘2** for the blue drum machine. Vector-9 starts with empty banks so your existing local groove sounds the same. To hear it on its own, select **Pattern** in Studio, mute the other five instruments and unmute Vector-9.

![Vector-9 with a four-beat kick, alternating hats, a crash and two accents](vector9-panel.png)

1. Stop and choose an empty bank with **Length 16**. Press the **BASS DRUM** button to hear it, then light steps **01, 05, 09, 13**. Press **SNARE** and add **05, 13**. The step keys write the voice on the orange label. You can also click any lamp on the board, or press and slide along a row.
2. Put **CL HAT** on the same steps as the bass drum. Put **OPEN HAT** on **03, 07, 11, 15**. Press Space. Listen for the open hat between kicks.
3. Add **CRASH** on **01** and **ACCENT** on **01, 09**. Press **CRASH** again and turn **Decay** down. Only the crash changes. The paper window sketches the new shape.
4. Copy this pattern into another empty bank. Remove the crash in the copy and add **RIDE** on **03, 07, 11, 15**. Switch banks during playback. Listen for the ride to take over at the next bar.
5. To use that variation once, open **⌘8**, select a section and choose the first bank for Vector-9 and the copy for **Last Fill**. Add the section to the order if needed. Choose **Song** and listen to its final bar.

The orange bank key is the one you edit. A red bar marks the sounding bank and a brown bar marks a bank with a pattern in it. Switching between **⌘1** and **⌘2** keeps each kit’s selected voice, banks and clipboard separate. The two drum machines share tempo and swing. For a Modular trigger, use **+ Module → Vector-9** and connect **BD** to a trigger input.

## Write a Squelch bass line

![Squelch-03 with a large Cutoff knob, a VU meter, the bass line drawn on dark glass, step keys and a small piano](squelch-panel.png)

1. Stop and press **⌘3**. Choose an empty bass bank. Drum and bass banks are independent. **⌥1–8** picks A–H for the drum, bass, chord or lead window in front.
2. Set **Length** to **08** with the minus button. Select step **01**. Use the piano to enter **C**, **C**, **G**, **C**, **D♯**, **F**, **G**, **C**. Use the leftmost C for the low note. Each piano click plays a preview while stopped and advances one step. The line appears on the glass, with higher notes drawn higher.
3. Click step key **04**, then **Rest**. Do the same on **07**. A rest turns its key grey and leaves a gap on the glass. Use the left and right arrows to move without writing notes. You can also click a note on the glass to choose its step.
4. Select step **01** and click **Accent**. On **05** click **Slide** to glide into F. A line joins the two notes. On **08** click **Oct +** to lift the last C. Accented notes are paler on the glass, and small marks on the step keys show the accent, slide and octave.
5. Start the groove. Flip the switch from **Saw** to **Square** and back. Sweep the big **Cutoff** knob slowly and raise **Resonance** a little. Listen for the bright edge moving through the sound. Turn **Accent** up to bring out the first note. Point at any knob and its name changes to its value.

**Watch the meter.** The VU needle follows Squelch after its mixer fader, so it falls if you mute the channel there. It shows how the level moves. Use the Mixer for exact figures.

**Want the original demo?** Select a spare bass bank and choose **Pattern → Load Tutorial 3 into Squelch**. This replaces that bank with the 16-step line from the original studio guide.

## Write chords on Nova-6

Press **⌘4**. Start in **Pattern**, unmute Nova-6 and choose a spare bank. New banks are empty. The **CHORD** keys **write steps**. The piano along the bottom plays live and leaves the pattern alone.

![Nova-6 with four chords, one held step after each and the House stab patch](nova6-panel.png)

1. Stop, use **◀ ▶** to choose **Deep house**, press **House stab**, then select step **01**. Check the length is 16. The cream outline shows where the next chord goes.
2. Press **Cm9**, **Hold**, **Rest**, **Rest**. The cursor moves four places. Repeat with **Fm9**, **Abmaj7** and **Gm7**. Start playback. Listen for four chord changes per bar.
3. Switch to **Soft pad**. Listen to the slower attack and longer release. Try **Chorus II**. Drag **Cutoff** in the filter section and watch the curve in the paper window. Selecting a patch again restores its slider settings.
4. Press **ARP**. The key beside it steps through up, down, up and down, and random. Replace the two rests after the first chord with holds to hear more notes. Shorten **Gate** to leave more space between them.
5. Stop and hold **A**, **D** and **G** together on the computer keyboard for a C major chord. The upper letter row supplies the black keys. **Z** and **X** shift octave. Click a piano key to return focus to the instrument after using a menu.
6. To hear two short offbeat chords, choose a fresh bank, **Detroit stabs**, **House stab** and **Chords**. Set Gate near **19%**. Put **Cm11** on **03** and **11** only. Play it against a four-beat kick.

**Banks and sets.** Copy and Paste transfer the step pattern and length. The chord set and sound apply across all eight banks. Changing the set revoices every bank. Use **⌘8** to assign Nova-6 banks and fills to sections. An orange step key has a chord, an orange bar means Hold and a plain key means Rest. The board above stacks the notes of each chord. Click a column to select that step.

## Play a lead on Orbit-1

Press **⌘5**, unmute Orbit-1 and choose **Pattern** in Studio. The piano writes notes. Your computer keyboard plays live without editing. Choose **Classic lead** and start on an empty bank with **Length 16**.

![Orbit-1 with the Classic lead patch and a melody on the lamp board, one note tied to the next](orbit1-panel.png)

1. Select step **01** and click the **C** marked **A** on the piano. The cursor advances. The keys to its left write an octave lower and the keys from the next C write an octave higher. Select **03** and click **D♯**, **G** and **A♯** in turn. Click step **04** and switch on **Tie**. Click the **GLIDE** switch until it reads **Auto**. Press Space and listen for G sliding into A♯.
2. Select **01** and turn on **Accent**. Try **Oct +** to raise that note. Click it again to return to normal. **Rest** switches a step off or back on.
3. Stop. Drag the **STEPS** number up to **64**. Click **17–32**, **33–48** and **49–64**, adding a different note at the start of each page. Turn **Follow** on and start. The playhead runs across four pages. Select a page or step to stay there while playback continues.
4. Play **A–K** on your computer keyboard. **Z** and **X** move the live keys down and up an octave. Use **▶** beside **ARP** to choose **Up**, set the rate to **1/16** and the range to **2**, then hold **A**, **D** and **G** together. **Hold** keeps the notes going after you lift your fingers. Turn it off to release them.
5. With **Key Transpose** on, the same keys shift the sequence. At octave zero **A** restores the original key. Click the **TRANS** display to reset it. **Tune** adjusts the sound separately.

**Try an existing arrangement.** Open **songs/Glass Harbour.pulsar.json** and press **⌘8**. Orbit sits out Mist. In Lights it feeds the case while its own output is muted. Listen for the Square lead in Crossing, then a switch to bank B in Far bank. The instrument window can stay on bank A for editing while B plays.

## Mix a beat and a bass line

Press **⌘7** or click **Mixer** in Studio. Start a pattern with Pulsar-16 and Squelch playing. Save a copy before experimenting.

![Mixer with seven strips, master, loudness display and the Pulsar-16 insert controls](mixer-panel.png)

1. Click **S** on Pulsar-16 to solo the beat. Drag **Pan** left and watch the right meter fall. Double-click Pan to centre it. Click **Clear Solo** to bring the bass back.
2. Drag the Squelch fader. Check its Level in **⌘3**. The fader and the instrument control move together. **M** mutes a channel. **Mod 1** and **Mod 2** mute separately here. The Modular window’s Mute button acts on both.
3. Click the **SQUELCH-03** plate at the foot of its strip. Leave **Key** on Kicks and raise **Duck** until you hear the bass dip beneath each kick. Adjust **Time** to hear it recover faster or slower. Return Duck to zero to stop the effect. Click the Key display to choose another source.
4. Each strip has four insert slots. Click an empty one to pick a pedal: [Squeeze](#even-out-a-part-with-squeeze) evens out a part, [Scorch](#set-fire-to-a-bass-line-with-scorch) overdrives it and [Swirl](#make-chords-move-with-swirl) makes it move.
5. Raise **Echo** on Squelch. Mute the strip and listen for repeats dying away. Unmute it. Click **Effects** beside the master fader and change Echo’s time. A dark lamp means the effect is off. Click it to switch the effect on. Knob names on the strips show the value while you point at the knob. Song sections can also switch off Echo or Hall.

![Master effects with Echo, Hall, Glue and Wall](effects-panel.png)

**Glue** compresses the whole mix. **Wall** limits true peaks. Set its ceiling in dBTP. The top display shows momentary, short-term and integrated loudness in LUFS, true peak in dBTP and loudness range in LU. Start playback to begin a new measurement.

**Save a variation.** Use **⇧⌘S**, reopen the copy and check the pan, insert order and effects. Solo is saved too. If an instrument seems missing, check **Clear Solo**, the strip mute and the current song section.

## Even out a part with Squeeze

Squeeze is a compressor. It turns down the loudest moments of one channel, so the quieter ones come forward. Try it on a drum pattern with a few accents.

1. Press **⌘7** and click the green **PULSAR-16** plate. Click **1 EMPTY**, then the blue **SQUEEZE**. Start the pattern.
2. Raise **Sustain** until the **GR** needle swings to about **3 to 6 dB** on the loudest hits. GR means gain reduction, how far Squeeze is turning the sound down. Follow the needle rather than the number, because the right setting depends on how loud the channel is.
3. Set **Attack** to **10 ms**. The click of each drum gets through before Squeeze reacts. Try **0.3 ms** to hear the hits soften, then go back.
4. Turn **Release** to about **15**. The needle should fall back before the next hit. A high setting holds the sound down between hits.
5. Bring **Mix** down to about **70**. This blends the original hits back in and keeps their punch.
6. Click the round lamp to switch Squeeze off and on. Adjust **Level** until both sound equally loud, then decide which you prefer. Raising Sustain also raises the volume, and louder can fool you into thinking it is better. **50** leaves the level alone and each 4 is about 1 dB.

**Places to start**

| Part | Sustain | Attack | Release | Mix |
| --- | --- | --- | --- | --- |
| Drums with punch | 50 | 10 ms | 15 | 70 |
| Squelch acid line | 65 | 10 ms | 20 | 60 |
| Smooth Nova chords | 40 | 30 ms | 50 | 100 |

**Using more than one.** One is enough for most parts. If a part has sharp peaks and also drifts in level, put a fast Squeeze in slot 1 to catch the peaks and a slow one in slot 2 to steady the rest. The sound runs from slot 1 to slot 4. **◀** and **▶** move the chosen pedal and **Remove** clears it.


## Set fire to a bass line with Scorch

![Scorch, a cloth-covered overdrive with three glowing valves, on the Squelch-03 channel](scorch-panel.png)

Scorch is an overdrive. It pushes the sound until it distorts, which adds new, brighter notes on top. A Squelch line through one is the sound of acid house at its rudest.

1. Start a Squelch-03 pattern with a few accents and slides. Press **⌘7**, click the **SQUELCH-03** plate, then **1 EMPTY** and **Scorch**.
2. Turn **Drive** down to **0**, then bring it up slowly. The valves glow brighter as it bites. Around **30%** the line growls. By **70%** it screams.
3. Turn **Tone** down until the fizz goes and the growl stays. Try **40%** first.
4. Open Squelch (**⌘3**) beside the Mixer and move **Cutoff**. The filter now changes how the distortion sounds, as well as how bright it is.
5. Turn **Mix** down to about **60%** if the low notes have lost their weight. That blends some of the clean sound back in.
6. Click the lamp to compare with Scorch off. Set **Level** so both sound equally loud.

**A place to start**

| For | Drive | Tone | Mix | Level |
| --- | --- | --- | --- | --- |
| Acid line | 60% | 45% | 100% | 0 dB |
| Warm bass | 25% | 30% | 70% | 0 dB |
| Dirty drums | 35% | 60% | 40% | 0 dB |
| Wrecked lead | 90% | 55% | 100% | −3 dB |

**Isn’t there a Drive already?** The **DRIVE** knob on every channel is gentler and comes before all four slots. Use it for a little warmth and Scorch when you want to hear the damage.

**Which goes first?** Squeeze before Scorch keeps the distortion even from note to note. Scorch before Squeeze lets accents distort more, then levels them. Try both with **◀** and **▶**.

## Make chords move with Swirl

![Swirl, a striped phaser with a window showing its sweep, on the Nova-6 channel](swirl-panel.png)

Swirl is a phaser. It cuts four narrow gaps in the sound and slides them up and down. You hear a slow whoosh rather than the gaps themselves. It works best on sounds with plenty in them, such as chords and hats.

1. Start a Nova-6 pattern of held chords. Press **⌘7**, click the **NOVA-6** plate, then **1 EMPTY** and **swirl**. The window shows the gaps moving.
2. With **TEMPO** lit, one sweep lasts as long as **rate** says. Start at **1 BAR**, then try **4 BARS** for something slower.
3. Turn **depth** up to widen the sweep, then **feedback** to make it sharper and more vocal. Go gently past **60%**.
4. Leave **mix** at **50%**, where the effect is strongest. All the way up, the gaps disappear.
5. Click **FREE**. Swirl now runs at its own speed, so the sweep lands somewhere different on each bar. Click **TEMPO** to join the song again.

**A place to start**

| For | Rate | Depth | Feedback | Mix |
| --- | --- | --- | --- | --- |
| Drifting chords | 4 BARS | 80% | 30% | 50% |
| Swishing hats | 2 BARS | 60% | 45% | 50% |
| Wobbling lead | 1/4 | 40% | 50% | 45% |
| Out-of-time wash | FREE, 0.15 Hz | 100% | 20% | 50% |

**Headphones help.** The left and right sides sweep a quarter of a turn apart, so the sound moves between your ears.

With **TEMPO** lit, the sweep follows your place in the song, so it sounds the same every time you play and in an exported WAV.

## Make seven steps move against sixteen

Use the beat and eight-step bass line from the previous lessons. Set Swing to zero for this experiment.

1. Stop, check that Pulsar-16 has **Length 16**, then change Squelch to **Length 07**.
2. Press **Space**. Listen to the accented C against the bass drum. The C moves to a different part of the beat each time the bass pattern starts again.
3. Watch the two playheads. At **120 BPM**, both return to step one together after **112 steps**, or **seven bars**. That takes **14 seconds**.
4. Return the bass to **08**. Its first note now lands twice in every drum bar.

## Modular 1 — Hear one cable

**Can you make a sound with just one lead?** These six short lessons build on each other. Allow about twenty minutes. Save your current song first. You can stop between lessons and [keep your practice patch](#keep-your-patches).

**Find your way round.** Every module looks as if it came from a different maker, but its name is always at the top, with inputs on the left and outputs on the right. The small coloured bar at the foot shows what kind of module it is. Click **+ Module** for the colour key and the modules you can add. In **Follow SQ**, trace the sound from **VCO A** through the **Filter** and the VCA half of **Env + VCA** to **Output**. The envelope half controls the VCA. To hear the LFO move the filter, connect **Studio CV · Sine → Filter · CV**. Lead colours help you trace individual connections.

**Read a knob.** Point at any knob to see its value. Drag up or down to turn it and double-click to reset it.

1. Choose **File → New Song**. In Studio (**⌘0**) choose **Pattern**, set **Tempo** to **120** and turn **Master** down to about **25%**.
2. Open Modular (**⌘6**). Click **Clear** to remove the starter leads. Turn the **Out 1** knob on Output to **20%**. If the lamp on the **Mute** key is red, click it. Press **Start**. Silence is right for now.
3. Find **VCO A**. Click the round **Saw** socket on the right of that panel, then **Out 1** on the left of **Output**. Listen for a steady buzz. VCO means voltage-controlled oscillator. It makes sound continuously while the transport runs.
4. Turn **Tune** up a little and back to **0 st**. Now click **Square**, then **Out 1**. Hear the hollower tone? One input accepts one lead. Square has replaced Saw.
5. Click **Out 1** alone to unplug it. The buzz stops. Reconnect **VCO A · Saw → Output · Out 1**. This is the starting point for lesson 2.

**If you hear nothing**, press **⌘7**. Check **Mod 1** is unmuted, click **Clear Solo** if available and look at the Mod 1 meter. A moving meter means sound reached the mixer. Check Master before changing the patch. Return with **⌘6**.

## Modular 2 — Give the buzz a tune

**Start with** Saw connected directly to Out 1. A pitch lead does the job of turning Tune for each note.

1. Click **+ Module** and choose **Sequence**. Scroll down to find it. If Sequence isn’t in the list, it is already in the rack.
2. Click the lamp for bank **A**. Drag the top-left step key up or down until it reads **C3**. You can also click a step, then click the display that names it and choose from all the notes. Fill both rows from left to right. A rest shows as a dash. Replace all eight steps.

| Row | First | Second | Third | Fourth |
| --- | --- | --- | --- | --- |
| Top | C3 | Rest | G3 | Rest |
| Bottom | C4 | Rest | G3 | Rest |

3. Start playback if stopped. The buzz stays on one note. Connect **Sequence · Pitch → VCO A · Pitch**. Listen for low, middle, high, middle.
4. Unplug **VCO A · Pitch**. You are back to the steady buzz. Leave it unplugged for lesson 3.

**Why were there no gaps?** Pitch holds the previous note through a rest. You need a second signal to control when the sound gets through.

Pause Pulsar before playing the clip. The first two seconds have just the audio lead. The last two add Pitch.

<audio controls preload="none" aria-label="Steady buzz followed by a four-note tune" src="../audio/drone-pitch.wav"></audio>

## Modular 3 — Turn notes into pulses

**Start with** the pattern from lesson 2 and only Saw connected to Out 1. This time you will make the patch go silent on purpose.

1. Connect **VCO A · Saw → Env + VCA · Audio**. Saw now feeds two inputs. You still hear its direct connection to Out 1.
2. Connect **Env + VCA · VCA → Output · Out 1**. The buzz disappears. A VCA is a voltage-controlled amplifier. With nothing at **CV**, its volume is turned down. Leave Master alone.
3. Connect **Sequence · Gate → Env + VCA · CV**. A gate switches between low and high. Each note opens the amplifier briefly. Listen for four taps per second on one pitch.
4. Reconnect **Sequence · Pitch → VCO A · Pitch**. Now you can hear both the rhythm and the tune.

Pause Pulsar to compare. The clip adds the pitch lead halfway through.

<audio controls preload="none" aria-label="Four taps on one pitch, then the same rhythm playing a tune" src="../audio/pulse-tune.wav"></audio>

**Try a repair.** Unplug **Audio**. The gate is still opening the amplifier, but no sound arrives. Reconnect Saw to Audio. You have just found two different reasons a VCA can be silent.

## Modular 4 — Soften the edges

**Start with** the four leads from lesson 3. A gate opens the amplifier abruptly. An envelope lets you shape how it opens and closes.

1. Connect **Sequence · Gate → Env + VCA · Gate**. Leave the existing lead to CV in place for now.
2. On **Env + VCA**, connect its **Env** output back to its own **CV** input. This replaces the direct gate lead at CV. The gate now starts the envelope, which controls the amplifier.
3. Turn **Attack** up slowly. Listen for the softer start. Very long attacks can make short notes hard to hear. Return it to about **4%**.
4. Raise **Release** until the gaps start filling in. Return it to about **8%**. Unplug **Gate** and let the last note fade. Reconnect it to hear the pattern again.

**Keep this patch.** The next lesson replaces its leads, so put it on the shelf first.

1. Click **Patches** at the top of Modular. The case makes way for your shelf. Four notes is already there, but this one is yours.
2. Type **My four notes** beside **This case** and press **Save**. A small copy of your case appears on the shelf.
3. Click **Patches** again to go back to the case, then click **Clear**. The leads go and the sound stops.
4. Click **Patches** and double-click **My four notes**. The leads, notes and knobs are back, and so is the tune.

**Try it in another song.** Choose **File → New Song**, turn **Master** down to about **25%** and load My four notes from the shelf. The new song has its own output levels and mute, so turn **Out 1** down to **20%**, unmute Modular and press **Start**.

## Modular 5 — Make the filter move

**Start with** the Sequence pattern from lesson 2. Click **Drone**. This replaces all leads with **Saw → Filter Signal** and **Filter Low → Out 1**. The Sequence notes stay in memory.

1. Start playback. Move Filter **Cutoff** between **25%** and **75%**. Listen for the difference between a muffled and a bright buzz. Leave it near **25%**.
2. Click **Filter · Signal** to unplug it. Connect **VCO A · Saw → Filter · CV**. The filter is silent. CV moves the cutoff, but the filter still needs audio at Signal. Unplug **CV** and reconnect **Saw → Signal**.
3. Connect **Env + VCA · Env → Filter · CV**. The sound stays steady until you connect **Sequence · Gate → Env + VCA · Gate**. Listen for a bright accent on each note. The oscillator keeps one pitch because nothing is connected to Pitch.
4. Replace the lead at **Filter · CV** with **Studio CV · Sine**. Turn **LFO Rate** on Studio CV up and down. A low-frequency oscillator gives you a repeating sweep independent of the notes.

Pause Pulsar to hear step 3. The envelope starts moving the cutoff after two seconds.

<audio controls preload="none" aria-label="Dark steady tone followed by rhythmic filter accents" src="../audio/dark-bright.wav"></audio>

## Modular 6 — Mix two outputs

**Start with** the sweeping filter from lesson 5. Leave **Filter · Low → Output · Out 1** in place. You will blend the filtered sound with the original buzz from the same oscillator.

1. Turn **Out 2** down to zero. Connect **VCO A · Saw → Output · Out 2**. The original Saw lead to Filter Signal stays connected.
2. Open **Mixer** with **⌘7**. Make sure **Mod 1** and **Mod 2** are both unmuted. Raise the Mod 2 fader to about **10%**. Return to Modular and check that its Out 2 knob now reads the same value.
3. In Mixer, solo **Mod 1**. You hear the sweep. The meter can fall almost to zero at the bottom of the sweep. Click its **S** again to release it, then solo **Mod 2**. You hear the steady buzz. Click **Clear Solo** to blend them.
4. Try panning Mod 1 a little left and Mod 2 a little right. Add Hall to Mod 2 alone. Mute it and listen for the reverb fading while the sweep continues.

You have one rack with two paths to the mixer. Both can share a source or carry completely different sounds. Try replacing the Saw lead at Out 2 with [a recording](#play-a-recording).

## Patch a second voice

![The Modular case with its five starting modules: Studio CV, VCO A, Filter, Env + VCA and Output, joined by the six Follow SQ leads](modular-panel.png)

Press **⌘6**. If you want to keep your current wiring, [save it on the shelf](#keep-your-patches). **Follow SQ** and **Drone** replace all leads. **Clear** removes all leads. These controls leave the knobs alone.

1. Choose **Follow SQ**, check that the lamp on the **Mute** key is off and start playback with a sounding Squelch pattern.
2. In Studio, mute Squelch. You should still hear the Modular voice following the bass notes. The mute silences the bass audio while its pitch and gate still reach **Studio CV**.
3. Click **Studio CV → Sine**, then **Filter → CV**. Listen for a repeating sweep. Turn **LFO Rate** to change its speed. Click the connected **CV** input to remove just that lead.
4. Point at a socket to trace the signal. The other leads fade. Drag a plug from one input to another to move it. Press **Esc** to cancel. For keyboard patching, open **Patch by input**, choose an input and then its source.

To build the same voice yourself, click **Clear** and make these six connections. The first two carry the tune and timing. The envelope turns each gate into a changing volume. The last three carry sound.

| From | To |
| --- | --- |
| Studio CV · SQ pitch | VCO A · Pitch |
| Studio CV · SQ gate | Env + VCA · Gate |
| Env + VCA · Env | Env + VCA · CV |
| VCO A · Saw | Filter · Signal |
| Filter · Low | Env + VCA · Audio |
| Env + VCA · VCA | Output · Out 1 |

If the notes run together, shorten **Release**. To hear a continuous tone instead, choose **Drone**. Keep Master low when trying new patches.

## Keep your patches

The shelf in Modular keeps patches on this Mac, ready to load into any song. It starts with five: **Follow the bass**, **Four notes**, **Filter sweep**, **Two outputs** and **Its own melody**.

![My Patches with the five starter cases on oak shelves, each showing its own modules and leads](patch-shelf.png)

1. Press **⌘6** and click **Patches**. Each case on the shelf shows that patch’s own modules and leads.
2. To keep what you’re working on, type a name beside **This case** and press **Save**. If a patch already has that name, Pulsar asks before replacing it.
3. To load a patch, double-click it, or click it once and press **Load patch**. You can do this while playing.
4. Changed your mind? Click **Patches** and then **↶ Put back my last case**. It returns the case you had before loading, along with any changes you’d made. Press it again to swap back. It works until you quit or open another song.
5. **Rename** lets you type on the brass plate. Press **Return** to finish or **Esc** to leave it as it was. **Delete** asks first.

**What’s in a patch?** The modules and where they sit, the leads, every knob, the Conductor settings and all eight Sequence banks. The Out 1 and Out 2 levels, the mutes and the song order belong to the song, so loading a patch leaves them alone.

**Patches with recordings.** A patch remembers the names of the recordings in Sample A and Sample B but doesn’t keep the sound. If one is missing, the shelf tells you which file to load. Save the song as well to keep the recordings themselves.

You can’t load a patch while recording a take.

## Play a recording

**Try this first.** [Save the passing car recording](../audio/passing-car.wav) to Downloads, or use your own audio file. If the link opens a player, use its download control or save the link from the browser’s shortcut menu.

1. Press **⌘6** and click **+ Module**, then **Sample A**, the cassette. It appears at the end of the rack. Scroll down to find it. If it’s already in the rack, use that one.
2. Click **Load** and select the file. Wait for its name and length to appear on the cassette. Native accepts files up to **128 MiB** and keeps the first **15 minutes** as mono audio.
3. Click **Out 2** on Sample A. This replaces the lead at Output’s second input. Raise the **Out 2** knob, check **Master** in Studio and unmute Modular.
4. Click **Play** on Sample A. It starts the shared transport if necessary. **Cut** stops the recording while the beat carries on. If the synth masks the recording, turn down **Out 1** for now.
5. Switch **Loop** on and press **Play**. Listen for the car coming round again. Switch Loop off and click **Cut** before the next experiment.

**Make the drums play the sample.** Start the four-kick beat. Click **Studio CV → Kick**, scroll to **Sample A** and click **Trig**. Each kick restarts the recording. If you only hear the beginning, unplug **Trig** and press **Play** again. That lets the whole recording play.

Sample B is the record player and works the same way. To hear both together, connect one player’s **Out** to **Out 1** and the other to **Out 2**. Clicking **Out 2** on both players in succession replaces the first connection.

## Give Modular its own melody

1. Choose **Follow SQ** to restore the six leads from the earlier patch. This disconnects any sample leads. Raise **Out 1** again. Mute Squelch in Studio so you can hear the new melody clearly.
2. Add **Sequence** with **+ Module**. Connect its **Pitch** to **VCO A → Pitch** and its **Gate** to **Env + VCA → Gate**. These replace the two leads from Squelch.
3. In Sequence, click the lamp for bank **A**. Drag one of the eight step keys up or down to change its note. All the way down is a rest. Try alternating **C2** and **G2**. Press Space if stopped.
4. Add **Conductor 1–4**. Connect its output **1** to **Sequence → Clock**. Click key **1** and check that its line on the screen says **Gate**. Click **Rate** in the short list and turn the knob to compare **×1** with **×2**. The melody doubles its pace while the drums stay steady. The knob turns whichever setting is lit. Click another name, or the arrow below, to reach the rest.
5. Add **Scope**. Connect **VCO A → Saw** to **Scope → In** and turn **Time Base** to **10 ms**. The saw still feeds the filter. One output can feed several inputs.

**Arrange the rack.** Use **−** and **+** beside **5 across** at the bottom to fit between three and eight modules in a row. They grow and shrink with the window. Drag a module by its title onto another to swap them. The leads follow. To put away a module you added, unplug all its leads, point at its title and click the cross.

## Record a performance

Try bringing the bass in halfway through a beat. Start with a drum and bass pattern you can hear together. The silver **Mixer** and **Song** keys at the bottom of Studio open windows. **Song** beside **Pattern** selects a playback mode.

1. Stop playback. Open **Mixer** (**⌘7**), turn the Squelch-03 fader down and leave the drum fader up. Put Studio (**⌘0**) beside Mixer.
2. Click **Record** in Studio. Playback starts immediately from the first beat. Let the drums play for a bar, then slowly bring up the bass. Try a mute or a filter sweep.
3. Press **Space** or click **Stop**. Studio shows how many moves you made. **Play Take** lights up.
4. Press **Space** again. Listen for the drums alone, then the bass coming in. The take plays in whichever mode is lit, so choose **Song** to hear it over your arrangement or **Pattern** to hear it over a loop. Watch the Mixer: the faders, knobs and mutes you moved now move by themselves. The instruments do the same, so open Squelch-03 if you swept its filter. In **Song** the take starts again each time the song does. In **Pattern** and **Live** it plays once and the music carries on. Stop and everything goes back to your own settings.
5. With playback stopped, switch **Play Take** off and press **Space** to compare the mix with the faders where you left them. Stop, switch **Play Take** on again and save with **⌘S**.
6. To keep the performance as audio, press **⇧⌘E**, select **Take** and click **Export WAV…**. The file runs to the end of the last recorded bar, plus the optional effects tail.

**Take over.** Grab a moving control and it’s yours until you press Stop, even when the song goes round again. The take carries on moving the rest. Where you leave it becomes your own setting. While you’re recording another pass, a control you let go of returns to the take’s moves after about a beat.

**What moves?** The Mixer and every instrument’s knobs, faders, switches and mutes. Turning one knob of a drum voice takes over all three, because they travel together. The bank a take is playing is marked on the bank keys while your own choice stays lit. Modular’s leads and its note bank stay as you patched them, though you’ll hear any changes in the take.

**What gets recorded?** The take remembers the opening mix and the timing of fader and knob moves, effects switches, mutes, solos, bank and section changes, drum taps and live Nova-6 and Orbit-1 notes. Editing a pattern or replacing a sample changes the song underneath the take. The microphone is never used.

**Recording again.** Another recording adds a pass to the take. Recording with no moves keeps the take as it was. **Clear** removes the take and leaves the song and its current settings in place. Each song holds one take, so use **Save Song As…** to keep two versions.

## Record one instrument at a time

You only have two hands. Record the Squelch filter on one pass and Nova-6 on the next while the first plays back. Use a song or pattern where both are playing.

1. Stop and press **⌘8**. Click the round **ARM** button beside **SQUELCH-03**. Only armed rows are recorded. With none armed, **REC** records everything.
2. Open Squelch (**⌘3**) beside Song. Press **REC** in Song and move **Cutoff** as the bass line plays. Press **STOP**. Your moves appear as a line in the Squelch row.
3. Click Squelch’s **ARM** off and arm **NOVA-6**. Set up its sound, then press **REC**. The bass filter moves by itself while you play Nova-6. Stop when you’re done.
4. Press **START** to hear both passes. The **PLAY** key beside a row leaves its moves out. That instrument then follows its panel.
5. If you don’t like a pass, press **UNDO PASS**. Keep pressing to go back further. **⌘Z** removes a pass too, but first it goes back through anything you’ve changed since. Undo lasts until you quit or open another song.
6. To redo a move, arm its row, choose **REPLACE** and record again. It works like tape: the row is wiped from where you start to where you stop, and the rest stays. A note still sounding from before is let go where you start. Go back to **ADD** afterwards. If no row is armed, Pulsar asks before recording over everything.

**Add or Replace?** **ADD** keeps everything and suits a second knob or a new instrument. A knob you turn takes its new moves for as long as you turn it. You’ll still hear its old moves while recording, so use **REPLACE** to redo the same knob.

**Start partway through.** In Song mode, stop and double-click a part. **REC** starts there, with the earlier moves already in place.

**Where levels go.** Faders and mutes belong to the **MIXER** row, along with pan, effects, tempo and section changes. Fading or muting an armed instrument is recorded too, so **REPLACE** wipes that instrument’s old fades and mutes along with its row. The other instruments’ levels stay as they were.

## Export a stereo WAV

![Export Audio with a one-bar pattern at 48 kHz, 24-bit, As Mixed and an effects tail of up to ten seconds](export-panel.png)

1. Open **Mixer** (**⌘7**) and listen to the balance. Check the mutes, solos and master level. You can leave playback running.
2. Press **⇧⌘E** or choose **File → Export Audio…**. The **WAV** key in Studio opens the same window.
3. Choose **Whole song** to follow the order once, including repeats, fills and tempo changes. The counter shows how many bars you’ll get. For a loop, choose **Patterns**, set the bars and switch **Effects Tail** to **Off**. The **−** and **+** keys change one bar at a time, and **÷2** and **×2** halve or double them. This uses the banks selected on the instrument panels.
4. Leave **48 kHz**, **24-bit** and **As Mixed** lit for a first pass. Click **Export WAV…**, choose a name and folder, then click **Export**.
5. Watch the row of lamps fill. When the file is ready its name and levels appear on the glass. Click **Show in Finder** and play the file. Listen to the first beat and the end. With the tail on, the last echo and reverb can fade for up to ten seconds. With it off, a one-bar loop at 120 BPM lasts exactly two seconds.

**Want just the Live cue?** Select it in Song, switch to Live and choose **Current mode** in Export Audio. Set how many bars to play. In Song mode this option starts at the top and repeats the order if needed. In Pattern mode it plays the panel banks.

**Choosing a format.** Match the sample rate to the project you’re sending the file to. Choose **16-bit + Dither** if you need a smaller file. Pulsar adds a little noise called dither when reducing to 16 bits.

**Matching loudness.** For a second pass click **−14 LUFS** and give the file a different name. The **−** and **+** beside it change the target. Pulsar adjusts the gain into Wall with a ceiling of −1 dBTP. The result shows the mix’s sample peak (dBFS), true peak (dBTP) and average loudness (LUFS). A dense mix may fall short of the target. Compare the two files at the same listening volume.

Export starts on the first downbeat and uses the current mix, including unsaved edits and Modular samples. Choose **Take** for recorded moves. The key wakes up once you have recorded some. The other sources use the panel settings. Edits made after export starts stay out of the file. You can keep working, close the window and reopen it with **⇧⌘E**. **Cancel Export** leaves any existing WAV in place. Keep exports under one hour.

## Find a missing sound

| What happens | What to check |
| --- | --- |
| Nothing plays | Bring Studio forward with **⌘0**. Check Start, Master and the red mute lamps. If you see **Retry audio**, check the Mac’s audio output and click Retry audio. |
| The clock runs but a pattern is silent | Check the selected bank for notes or lit cells. A bank change during playback waits for the next bar. |
| The filter is silent | Patch VCO A Saw to Filter **Signal**. **CV** controls the cutoff. Connect Low to Out 1 and start at low volume for a continuous tone. |
| A lead is visible but the case is silent | Trace backwards from Out 1 or Out 2. A VCA needs both audio and a control signal at CV. Check that Modular is unmuted. |
| A recording plays only its first instant | Unplug Trig and click Play. A repeated gate restarts the sample each time. |
| Load patch is greyed out | Click a patch first. If you’re recording a take, stop. |
| A module is missing from the + Module list | Look further down or across the rack. The list shows modules you can still add. |
| A studio signal stays silent | Check the source pattern and the selected banks for both the source and Modular. Use **Orbit + Nova** for pitch and gate, or **Vector-9** for drum triggers. |
| Space scrolls the guide | Click a Pulsar window first. |
