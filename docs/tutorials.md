# Pulsar Studio tutorials

**[Your first cables](first-cables.md)** — four short experiments with an empty modular case. Hear each change, learn to find a missing connection or [trigger a recording](first-cables.md#trigger-a-passing-car).

**[Modular workshop](modular-workshop.md)** — turn a short riff into a four-minute song, then play an hour-long set. Both arrangements are ready to open in Pulsar Studio.

Thirty-two hands-on tutorials. To make a finished track loud enough without crushing it, see [Tutorial 32](#tutorial-32-finish-a-track-loud-enough-not-crushed). For four more complete tracks like Tutorial 19, start with [One More Turn](#tutorial-28-one-more-turn-how-a-groove-evolves). [Tutorial 24](#tutorial-24-combine-rhythms-with-logic) begins four lessons on shaping rhythms and performing generative patches. [Tutorial 20](#tutorial-20-catch-a-voltage) begins a four-part experiment in making melodies from noise. For modular synthesis, start with [Your first patch](#tutorial-16-your-first-patch); [Tutorial 19](#tutorial-19-a-whole-track-boxes-and-case-together) puts the boxes and the case together in one track.

## Before you start

**Trying Pulsar Native?** This separate SwiftUI app has four windows. Press **⌘0** for Studio, **⌘1** for Pulsar-16, **⌘3** for Squelch-03 and **⌘6** for Modular. Press **Space** in any window to start or stop the studio. Studio has the shared tempo, swing and master level. Closing an instrument leaves it playing. Click its name in Studio to bring it back.

Drums and bass start with a pattern in A. In Pulsar-16, click a voice name to hear it and select its row. Click cells to toggle hits or use the large step keys below the grid. The accent row emphasises all voices on that step. Select **⌥1–8** in the drum or bass window to change banks. During playback the new bank starts at the next bar. Try setting the bass length to seven against 16 drum steps. The patterns meet again after seven bars.

**Try Modular.** Press **⌘6**, click **Unmute** and start playback. **Follow SQ** uses the bass notes and gates to play a second voice. Mute Squelch in Studio to hear the case on its own over the drums. Turn Cutoff, then click **Sine** and the filter’s **CV** input to hear the filter sweep. **Drone** gives a sustained note. **Clear** removes every lead. Both presets replace the wiring and leave your knobs alone.

Click an output then an input, or drag between them. One output can feed several inputs. Click a connected input to unplug it, or drag its plug to another input. **Esc** cancels. Hover over a socket to trace its leads. For keyboard access, open the **Patch** menu and choose an input, then a source or **Unplug**. Drag a coloured heading to swap modules. Scroll sideways in a narrow window.

**Expand the rack.** Choose a panel from **Modules**. It appears at the end of the rack, so scroll down if necessary. Choose **5 across** to change the row width. Drag the heading to swap positions, including between rows. Unplug an added panel and click its minus button to put it away. Its settings are retained.

**Play a sample in Pulsar Native**

1. Open **Modules → Sample A**. Click **Load** and choose an audio file up to 128 MiB. The player keeps the first 15 minutes as mono audio in the app’s local storage.
2. Click **Out 2** to connect it to the second output. This replaces any existing lead there. Unmute Modular and click **Play**. Use **Cut** to stop just this sample.
3. Turn on **Loop** to repeat. For rhythmic playback, connect **Kick** on Studio CV to **Trig**. Each kick restarts the recording. Unplug Trig to let an untriggered loop start with the transport. Sample B works the same way.

**Try the sequencer.** Add **Sequence**, connect Pitch to VCO A Pitch and Gate to Env + VCA Gate. Select one of the eight step keys, then choose a note or Rest from the menu above. Each bank has its own eight steps. Add **Conductor 1–4**, patch output 1 to Sequence Clock and change its rate. Use **•••** to cycle through the channel settings. Patch Saw to **Scope** to see the waveform and choose a short time range.

The Orbit, Nova, Vector and arrangement inputs are reserved for future native windows.

Pulsar Native saves patterns, settings and the patch locally. Use the full Pulsar Studio app for song files, the mixer, the complete Modular case and exports. The remaining instructions describe the full studio unless indicated.

Open **Help › Pulsar Studio Tutorials** to read this guide offline in your browser. **Your First Cables** and **Modular Workshop** are also in the Help menu.

The window title shows the Pulsar Studio version beside the song name. You can also check it under **Pulsar Studio › About Pulsar Studio**.

Tutorials 1 to 4 start from a new, empty song and build one instrument's part each, about ten minutes apiece: an 808 beat, a 909 groove on top, an acid bass line and chords. Tutorials 5 to 9 turn that loop into a finished song: variations in banks, a mix, an arrangement, a live performance and a WAV. Tutorials 10 and 11 put it all together, arranging a complete acid house track and a complete electro track from scratch. Tutorial 12 records a performance as a take. Tutorials 13 to 15 bring in Orbit-1, the fifth box: a lead line with its arpeggiator, its sounds built from a blank panel, and a whole track played live through key transpose. Do them in order; each builds on the one before.

**Start from a blank slate.** In the Mac app choose File › New Song (⌘N). The rack patterns are empty and Modular has a starter sequence with no cables, the tempo is 120 BPM and swing is 0%. If you have unsaved work, Pulsar asks first.

**The transport** is the bar across the top:

- **Start / Stop**, or the Space bar, runs every box from step 1. All the boxes share one clock, so they always line up.
- **Tempo** sets the speed, 60 to 180 BPM. **Swing** delays every second 16th step, from 0% (straight) to 60% (heavy shuffle). **Master** is the overall volume.
- The four dots beside the tempo display light on each beat.

**Knobs:** drag up to turn a knob up and down to turn it down. Click a knob, then use the arrow keys for small steps. The value shows under each knob.

**Steps:** each box has 16 steps, one bar of 16th notes; steps 1, 5, 9 and 13 are the four beats. While the song plays, a light runs along the steps to show where it is. You can change anything while it plays.

**Stay on bank A and the Rack tab** for these tutorials. Each box has eight pattern banks (A to H); Where next explains how to use the others.

**Save as you go** with File › Save (⌘S).

## Tutorial 1: Pulsar-16, a first 808 beat

You build an electro beat on the 808-style box: a booming kick, snare, ticking hats and a cowbell, with accents and tuning.

**The panel, top to bottom:**

- **Level, Length, Mute, Clear** across the top work the same on every box. Clear empties the bank you're on.
- **Instrument select:** one button per voice (BD bass drum, SD snare, LT/MT/HT toms, RS rimshot, CP clap, CB cowbell, CY cymbal, OH open hat, CH closed hat, AC accent). Tap one to hear it and select it.
- **The grid:** every voice as a row of 16 steps. Click a cell to turn a step on or off; click a row's name to select that voice.
- **Voice controls:** Level, Tune (±7 semitones) and Decay for the selected voice. On the snare, Decay is called Snappy and sets how much rattle there is.
- **The step row** along the bottom shows the selected voice's 16 steps as big keys, like the original's.

### Build the beat

1. Press **Start**. Nothing plays yet: the bank is empty, but the light moves along the steps.
2. Select **BD** and light steps **1, 7 and 11**. That off-beat kick is the electro bounce.
3. Select **SD** and light **5 and 13**: the backbeat.
4. Select **CH** and light every odd step, **1, 3, 5 … 15**: steady 8th-note hats.
5. Select **OH** and light **15**. The open hat rings until the closed hat on step 1 cuts it off, as on the real machine.
6. Select **CB** and light **4 and 12** for the classic 808 cowbell. Turn its Level down to about 40% so it sits back.

| Voice | Steps | What it does |
| --- | --- | --- |
| BD | 1, 7, 11 | Off-beat electro kick |
| SD | 5, 13 | Backbeat |
| CH | 1, 3, 5, 7, 9, 11, 13, 15 | 8th-note hats |
| OH | 15 | Open hat into the next bar |
| CB | 4, 12 | Cowbell colour |
| AC | 1, 11 | Accents (next section) |

### Shape the sound

1. **Accent:** select **AC** and light **1 and 11**. Every voice on those steps hits harder. AC's Level knob sets how much harder; try 80%.
2. **Long kick:** select BD, turn **Decay** to about 75% and **Tune** to −2 st. The kick becomes the long, low 808 boom.
3. **Snare snap:** select SD and turn **Snappy** up for a crisper crack, or down for a dull thump. Try **CP** (clap) on 5 and 13 as well, doubling the snare.
4. **Feel:** turn **Swing** to about 15%. The hats start to shuffle.

Listen for: the kick's tail filling the gaps, the hats ticking evenly, and the open hat cut short on each downbeat. If the kick sounds muddy, shorten its Decay a little.

## Tutorial 2: Vector-9, a 909 house groove

You build a four-to-the-floor house groove on the 909-style box, then layer it with the 808 beat from Tutorial 1.

Vector-9 works exactly like Pulsar-16: the same grid, instrument select, voice controls and step row. Its kit is different: a punchy kick, a brighter snare and clap, and gritty hats, crash and ride. Its voices are BD, SD, LT/MT/HT, RS, CP, CH closed hat, OH open hat, CR crash, RD ride and AC accent.

### Build the groove

1. Press **Mute** on Pulsar-16 so you hear Vector-9 on its own. Set the tempo to **124**.
2. Select **BD** and light **1, 5, 9 and 13**: a kick on every beat.
3. Select **CP** and light **5 and 13**.
4. Select **OH** and light the off-beats **3, 7, 11 and 15**. This is the house "tss" between the kicks.
5. Select **CH** and light the even steps **2, 4, 6 … 16**. Each closed hat cuts off the open hat before it, so the off-beat hats stay short and crisp.
6. Select **AC** and light **3, 7, 11 and 15**. The accented off-beats push the groove forward.

| Voice | Steps | What it does |
| --- | --- | --- |
| BD | 1, 5, 9, 13 | Four-to-the-floor kick |
| CP | 5, 13 | Clap on 2 and 4 |
| OH | 3, 7, 11, 15 | Off-beat open hat |
| CH | 2, 4, 6, 8, 10, 12, 14, 16 | 16th hats that cut the open hat |
| AC | 3, 7, 11, 15 | Accented off-beats |

### Shape the sound

1. **Kick:** select BD and try **Decay** at about 60% for a deeper kick, or 30% for a tight one. **Tune** +2 st makes it punchier.
2. **Hats:** select OH and turn **Decay** down for a shorter "tst", up for a washy hat. Turn CH's Level down to about 35% so the 16ths sit under the off-beats.
3. **Snare fill:** select **SD** and light **14, 15 and 16** for a roll into the next bar. Turn **Snappy** up for more rattle.
4. **Ride:** select **RD** and light **1, 5, 9 and 13** for a ride on every beat. Turn its Level to about 30%.

### Layer it with the 808

1. Unmute **Pulsar-16**. Both boxes now play together on the same clock.
2. Two kicks fight each other. On Pulsar-16, select **BD** and turn its **Level** to 0, or click its steps off.
3. Keep the 808's cowbell and accents as colour. Turn the 808's **CH** Level down so the two sets of hats don't pile up.
4. Balance the two boxes with each box's **Level** knob at the top of its panel.

Listen for: the 909 driving the groove and the 808 adding swing and colour on top. If it feels busy, take steps out rather than adding more.

## Tutorial 3: Squelch-03, an acid bass line

**Pulsar Native.** In the Squelch-03 window, bank A starts with the line below. Press Space to start or stop. Pick bank B to write your own line. Use the arrow keys to move between steps. Drag a knob, BPM or Swing up or down to change it and double-click to reset it. During playback, the red light follows the sounding step and the amber key marks the step you are editing. Bank changes take effect at the next bar. The Pattern menu lets you load the lesson again into the selected bank. Your edits are saved locally, separately from Pulsar Studio songs.

You write a 16-step acid line on the 303-style bass, then make it squelch by working the filter while it plays.

**The panel:**

- **The step row** along the bottom: each key shows its note, ▲/▼ for octave up/down, **A** for accent, and a red bar into the next step for a slide. A dot means a rest. Click a step to select it.
- **The keyboard** sets the selected step's note, from C to the C above. After a tap, the selection moves on to the next step.
- **Rest, Oct down, Oct up, Accent, Slide** change the selected step; **‹ ›** move the selection.
- **Synth knobs:** Tune, Cutoff, Reso (resonance), Env mod, Decay, Accent and Drive, plus **Wave** (saw or square) and **Randomise line**.

### Enter the notes

Write the line with the transport stopped: each tap then plays its note so you hear what you enter.

1. Mute both drum boxes for now. Click **step 1** on Squelch-03.
2. For each step in the table, press its extras first (Oct up, Accent, Slide), then tap its note. The tap moves you to the next step.
3. For a rest, press **›** to skip the step. In a new song every step starts as a rest.

| Step | Note | Extras |
| --- | --- | --- |
| 1 | C | Accent |
| 2 | C | Oct up |
| 3 | rest |  |
| 4 | C |  |
| 5 | D# | Slide |
| 6 | F |  |
| 7 | rest |  |
| 8 | C | Oct up, Accent |
| 9 | C |  |
| 10 | rest |  |
| 11 | G | Slide |
| 12 | A# |  |
| 13 | C | Oct up, Accent |
| 14 | rest |  |
| 15 | D# |  |
| 16 | F | Slide |

Made a mistake? Click the step, then tap the right note or toggle the extra off. **Rest** turns a note back into a rest.

### Make it squelch

1. Unmute the drums and press **Start**.
2. Turn **Cutoff** down to about 20% and **Reso** up to about 80%. The line goes dark and whistles.
3. Slowly turn **Env mod** up. Each note now opens the filter with a "yow". Turn **Decay** up for longer sweeps, down for short blips.
4. Turn **Accent** up. Accented notes jump out with a sharper squelch, and runs of accents climb higher, as on the original.
5. Sweep **Cutoff** up and down over a few bars. This one move is most of acid house.
6. Turn **Drive** up for grit, and try **Wave: square** for a hollower tone.

**Hear what Reso does to Accent.** Save the line, then try three separate accented Cs on steps 1, 2 and 3 of an empty bank. Leave Slide off. Set Cutoff to 28%, Env mod to 18%, Accent to 85% and Drive to 15%. Start with Reso at 30%, then raise it to 90%. Listen for the attack changing from a quick bite to a rounded sweep. The second and third accents arrive before the sweep has settled. Turn the middle accent off and listen again. Return to bank A and restore your settings.

### Try an odd length

Set Squelch-03's **Length** to **7 steps**. The line now loops every 7 steps against the 16-step drums, so it lands somewhere new each bar and only lines up again after 7 bars: the Steve Reich trick. Set it back to 16 when you've heard enough.

**Randomise line** writes a new random line from the C minor pentatonic scale (C, D#, F, G, A#). Press it a few times for ideas, then fix the notes you like by hand.

## Tutorial 4: Nova-6, chords, pads and arpeggios

You add deep house chord stabs on the Juno-style synth, try a slow pad in a second bank, turn the chords into an arpeggio, and play it live from the computer keyboard.

**The panel:**

- **Chord set:** Deep house, Detroit stabs, Garage organ or Pop chords. Each set fills the eight **chord pads** with chords that work together.
- **Chord pads:** tap one to hear it and place it on the selected step. The selection then moves on, as on Squelch-03.
- **Rest** and **Hold previous** (keep the chord before it sounding) for the selected step; **‹ ›** move the selection.
- **Mode** (chords or arpeggio), **Arp** direction and **Gate** (how long each chord or note lasts).
- **Patch:** six starting sounds. The sliders beside them are the Juno panel: LFO, DCO (Saw, Pulse, PWM, Sub, Noise), HPF, VCF (Freq, Res, Env, LFO, Kybd), VCA, ENV (A, D, S, R) and Chorus (Off, I, II, I+II). Sliders show 0 to 10.

### Place chord stabs

1. Keep the **Deep house** chord set and the **House stab** patch. Stop the transport so each pad plays as you place it.
2. Click **step 3** in Nova-6's step row and tap pad **1 (Cm9)**.
3. Click **step 6** and tap pad **1** again.
4. Click **step 11** and tap pad **2 (Fm9)**. Click **step 14** and tap pad **2**.
5. Press **Start**. The stabs fall between the kicks and answer them.

| Step | Pad | Chord |
| --- | --- | --- |
| 3 | 1 | Cm9 |
| 6 | 1 | Cm9 |
| 11 | 2 | Fm9 |
| 14 | 2 | Fm9 |

### Shape the stab

1. **Gate:** turn it down to about 25% for short, plucky stabs; up for chords that ring to the next one.
2. **VCF Freq** darkens or opens the sound. **VCF Env** sets how much each stab opens the filter; **Res** adds a ringing edge.
3. **ENV D** (decay) sets how quickly the stab dies away. Raise it for a longer tail.
4. **Chorus:** try **I**, **II** and **I+II**. The chorus is half of the Juno sound: wide and shimmering. **Off** shows how much it adds.

### Try a pad in bank B

1. Click **B** in Nova-6's **Bank** row. Bank B is empty; your stabs are safe in bank A.
2. Choose the **Soft pad** patch.
3. Click **step 1** and tap pad **1 (Cm9)**. Press **Hold previous** seven times to hold it through step 8.
4. On **step 9** tap pad **3 (Abmaj7)**, then press **Hold previous** seven more times.
5. Play it. The long attack (ENV A) makes each chord swell in. Turn **LFO Delay** and **VCF LFO** up a little for slow movement.
6. Click **A** to go back to the stabs and choose the House stab patch again: the patch belongs to the whole box, not to a bank. A bank change waits for the start of the next bar, so the music never stumbles.

### Turn chords into an arpeggio

1. Back on bank A, press **Mode** until it says **arpeggio**. Each chord now plays one note per step instead of all at once.
2. Press **Arp** to step through **up**, **down**, **up-down** and **random**.
3. Use **Hold previous** after a chord so the arpeggio keeps running through it. Lower **Gate** for staccato notes.
4. Press **Mode** again to go back to chords.

### Play it live

The computer keyboard plays Nova-6 directly. **A S D F G H J K** are the white notes from C, **W E T Y U** the black notes, and **Z** / **X** shift the octave down and up. Play over the running track, and switch patches to hear the same notes as stab, pad, strings, brass, hoover or organ.

## Tutorial 5: Banks, variations and fills

You copy your groove into new banks, change them into a variation and a fill, and switch between them while the track plays.

Every box has eight banks, **A** to **H**, in its **Bank** row. Each bank is a complete pattern with its own length. Synth settings such as Squelch-03's knobs or Nova-6's patch belong to the box, so they're shared by all its banks.

**Reading the Bank row:**

- The highlighted letter is the bank you're editing and the one that plays.
- A line under a letter means that bank has notes in it.
- A red dot shows the bank that's playing right now.
- **Copy** copies the bank you're on; **Paste** replaces the bank you're on with the copy. The two drum boxes share a clipboard, so you can copy a pattern from one to the other.

### Make a variation

1. Start the track from Tutorial 4, on bank A everywhere.
2. On **Vector-9**, press **Copy**, click **B**, then press **Paste**. Bank B is now an exact copy of A, and it's playing.
3. On bank B, select **CR** (crash) and light **step 1**. Select **SD** and light **7 and 15** for extra snare hits.
4. Click **A**, then **B**, while it plays. Each change waits for the start of the next bar, so the groove never stumbles.

### Make a fill

1. On Vector-9, click **B**, **Copy**, click **C**, **Paste**.
2. On bank C, select **SD** and light **11 to 16**. Select **AC** and light **13 to 16** so the roll builds.
3. Select **BD** and clear **step 13** so the roll has room.
4. Click **C** for one bar, then **A** again. A fill usually lasts one bar before the next section; the Song view can play it for you automatically on a section's last bar.

### Vary the bass

1. On **Squelch-03**, **Copy** bank A, click **B** and **Paste**.
2. On bank B, click a few steps and press **Oct up**, or tap new notes. Turn some rests into notes for a busier line.
3. Set bank B's **Length** to **12**. Each bank keeps its own length, so A stays at 16.
4. Switch Squelch-03 between A and B while the drums stay on A.

**Tips:** Clear only empties the bank you're on. To start a bank from nothing, click an empty letter (one without a line). Keep bank A as your main groove and build variations in B to H.

## Tutorial 6: The Mixer and pedals

You balance the four boxes, give each its own space with EQ and pan, add echo and reverb from the send pedals, and glue the mix together on the master.

Open the **Mixer** tab (⌘2 in the Mac app). Keep the track playing throughout: mixing is done by ear.

**Each box has a strip, top to bottom:**

- **EQ:** High, Mid and Low, each ±12 dB, around 8 kHz, 1 kHz and 120 Hz. The middle position (0 dB) changes nothing.
- **Echo** and **Hall:** how much of the box goes to the Tape Echo and Hall pedals.
- **Pan:** left or right; C is centre.
- **Level** fader with a meter beside it. It's the same control as the Level knob on the box's panel.
- **M** mutes the box; **S** solos it, so you hear only the soloed boxes.

The **Master** strip on the right sets the overall level.

### Balance

1. Pull every fader down to about a third, then bring each box up in turn: kick drum box first, then bass, then the other drums, then chords.
2. Watch the master meter. Peaks should stay below the top; the Wall pedal catches anything over.
3. **Solo** a box to hear it on its own, and press **S** again to bring the others back.

### Give each box its space

1. **Bass and kick:** on Squelch-03, turn **Low** down by 2 to 3 dB so the kick has room underneath.
2. **Chords:** on Nova-6, turn **Low** down by about 6 dB. Chords rarely need deep bass, and cutting it clears the mud.
3. **Hats:** on Vector-9, turn **High** up 2 dB for more sparkle. On Pulsar-16, turn **High** down a little so the two sets of hats don't clash.
4. **Pan:** pan Pulsar-16 slightly left and Nova-6 slightly right. Keep the kick's box and the bass centred.

### Echo and reverb

The send pedals are shared: every box's Echo and Hall knobs feed the same two pedals.

1. On Squelch-03, turn **Echo** up to about 30%. On the **Tape Echo** pedal, set **Time** to **3/16**: a dotted echo that bounces against the beat. **Repeats** sets how long it keeps going; **Tone** darkens the repeats; **Wow** adds tape wobble.
2. On Nova-6, turn **Hall** up to about 40%. On the **Hall** pedal, **Size** sets how big the room is, and **Damp** makes the tail darker.
3. Each pedal's **Level** sets how loud its effect comes back.
4. Press a pedal's **footswitch** to bypass it, and again to bring it back. Its LED shows when it's on.

### Put Squeeze on the acid line

1. Loop a Squelch-03 pattern with a few accents. Open **Mixer** and press **Inserts** on Squelch-03. The board opens above the strips. Start with **Drive** at zero.
2. Press **+ Squeeze** in slot 1. Set **Attack** to **10 ms**, **Release** to about **150 ms** and **Mix** to **100%**. Turn **Sustain** towards **−16 dB** until the reduction bar moves on the accents.
3. Listen for the first click of each note. Try **0.3 ms** to soften it, then **10 ms** to bring it back. Shorten **Release** if the next note still sounds tucked away.
4. Back **Mix** down to about **60%** to let the original accents through. Use **Level** to match the loudness when you stomp the footswitch off and on. Listen for more body between the accents.
5. Try a little **Drive** to roughen the sound going into the pedal. Each strip has four slots before EQ. The arrows move a pedal with its settings. **Remove** clears it. Press **Inserts** again to fold the board away.

### Glue and limit the master

1. The **Glue** pedal is a bus compressor that pulls the boxes together. Turn **Squash** up until its meter shows 2 to 4 dB of gain reduction on the loudest hits.
   - **Attack** is how quickly it clamps down. At **10 ms** the click of each kick and snare gets through before it does, which keeps the punch. At **0.1 ms to 1 ms** it flattens the hits; at **30 ms** it only reacts to sustained loudness.
   - **Ratio**: **2:1** is gentle glue, **4:1** is firm, **10:1** is close to limiting.
   - **Release** is how quickly it lets go: faster pumps more. **Auto release** lets go quickly after a single hit but slowly under a long, loud passage, so it doesn't breathe on held chords.
   - **Mix** blends the squashed sound with the dry one. Around **50–70%** you get the density of compression with the hits still punching (parallel compression).
   - **Kick-safe** (on by default) stops the kick and bass driving Glue, so they don't make the hats and pads pump.
2. The **Wall** pedal is a true-peak limiter. It keeps the mix under its **Ceiling**, including the peaks between samples that only show up once the file is converted. Leave the ceiling at **−1 dBTP**. If its meter shows more than a few dB of reduction, turn the faders or the Master down instead.
3. Stomp Glue off and on to hear what it adds.

### Duck the bass under the kick

Every strip has **Duck** and **Time** under Pan. With Duck up, each kick on Pulsar-16 or Vector-9 pushes that channel down, and Time sets how quickly it comes back.

1. On Squelch-03's strip, turn **Duck** to about **−8 dB** and **Time** to about **200 ms**. The bass now breathes with the kick: the pumping sound of acid house.
2. Try it on Nova-6's pads too, with a longer **Time** (300–400 ms), so the chords swell back between beats.
3. Leave Duck off on the drum strips themselves. A muted kick doesn't duck anything, so muting the drums in a breakdown stops the pumping too.

### Change what triggers Duck

Under **Duck** and **Time**, change **Kicks** to **P16 SD**. Put a snare on beats 2 and 4 and listen for the bass dipping only there. Try **Euclidean** with three hits in eight steps for a moving pulse, or **Conductor 1** for a rhythm you have programmed in the case. A rising gate starts one dip even if the gate stays high. The case must be playing in that section. Studio In follows the triggers even if you mute the drum strip. Choose **Kicks** again for the usual behaviour.

### Read the loudness meter

Under the master fader is a loudness meter, measured after Wall. The bar shows the last 3 seconds, and the white mark the last 0.4 seconds. The numbers:

- **M**, **S**: momentary (0.4 s) and short-term (3 s) loudness, in LUFS. Closer to zero is louder.
- **I**: the whole play since you pressed Start (integrated loudness). Play the song through to read it.
- **TP**: the highest true peak since Start, in dBTP. It turns red above −1.
- **LRA**: how much the loudness varies, in LU. A track with breakdowns and drops reads higher than a steady loop.

The mix is saved with the song, so every song keeps its own balance.

## Tutorial 7: The Song view, from loop to song

You turn your banks into sections (intro, groove, break, drop), put them in order, and play the whole song.

Open the **Song** tab (⌘3). A **section** is a scene: how many bars it lasts, which bank each box plays, an optional fill bank for its last bar, mutes, whether Echo and Hall are on, and an optional tempo. The **song order** is the list of sections in the order they play.

**The three play modes** at the top:

- **Pattern:** each box loops the bank on its own panel. This is how you've been working so far.
- **Song:** the sections play in the song order, then loop back to the start.
- **Live:** you cue sections by hand (Tutorial 8).

A new song comes with four sections to start from: **Intro**, **Groove**, **Break** and **Drop**, already in the song order.

### Set up the sections

Each section card has a name, **Bars** (− and +), **Tempo**, a row per box with **Bank**, **Fill** and **M** (mute), and **Echo** and **Hall** switches. A bank of **—** sits that box out for the section.

1. **Intro**, 4 bars: Vector-9 bank **A**, Pulsar-16 **—**, Squelch-03 **—**, Nova-6 bank **B** (the pad). Set Vector-9's **Fill** to **C**: the roll plays on the intro's last bar.
2. **Groove**, 8 bars: every box on bank **A**. Set Vector-9's Fill to **C**.
3. **Break**, 4 bars: both drum boxes **—**, Squelch-03 bank **B**, Nova-6 bank **B**. Leave **Hall** on so the pad blooms.
4. **Drop**, 8 bars: Vector-9 bank **B** (with the crash), the others on **A**. Turn **Echo** on for the drop.

| Section | Bars | Pulsar-16 | Vector-9 | Squelch-03 | Nova-6 | Fill |
| --- | --- | --- | --- | --- | --- | --- |
| Intro | 4 | — | A | — | B | Vector-9 C |
| Groove | 8 | A | A | A | A | Vector-9 C |
| Break | 4 | — | — | B | B | none |
| Drop | 8 | A | B | A | A | none |

### Arrange the song order

The **Song order** timeline shows each part as a coloured block, sized by its bars.

1. On the **Groove** card, press **+ Song** to add a second Groove at the end: Intro, Groove, Break, Drop, Groove.
2. Along the bottom of each block, use **‹** and **›** to move it, or **×** to take it out of the song.
3. The total under the heading shows the number of parts and bars.

### Play the song

1. Choose **Song** mode and press **Start**. A white bar runs along the block that's playing, and its section card lights up.
2. Listen for the fill on the last bar of Intro and Groove, and for the drums dropping out in the Break.
3. Switching to Song mode while the track plays starts the song from the top at the next bar.
4. Back in **Pattern** mode, each box plays its panel bank again.

**More you can do:**

- **Tempo:** type a tempo, such as 128, in a section's Tempo box; the song speeds up there. Leave it blank to keep the current tempo.
- **M** silences a box for a section without changing its bank.
- **Duplicate** copies a section to make a variant; **+ New section** starts one from the banks each box shows now. Up to 16 sections and 64 parts in the song order.
- Odd pattern lengths carry on across sections, so a 7-step bass line keeps phasing through the whole song.

## Tutorial 8: Live mode, performing the song

You play your sections live from pads, deciding the arrangement as you go, then record the performance into a song.

In Live mode, one section loops until you cue another. The change always happens at the start of the next bar, so you can't come in early or late. If you press **Stop** before the change, the last pad you tapped becomes the starting section. Tap a different pad while stopped to change it.

### Play from the pads

1. On the Song tab, the **Live pads** show one pad per section, in its colour.
2. With the transport stopped, tap **Intro**. Pulsar switches to **Live** mode, and the Intro pad is outlined: that's where the song starts.
3. Press **Start**. Intro plays and loops, its pad lit.
4. Tap **Groove**. Its pad blinks while it waits; at the next bar line it takes over and stays lit.
5. Keep going: Groove, Break, Drop, Groove. Let a section loop as long as it feels right.

Fills still play on each section's last bar, every time it loops, so a 4-bar Intro with a fill rolls into whatever comes next.

**Tips:**

- Tap a pad near the end of a bar if you want it on the very next one; tap earlier and it still waits for the line.
- You can still change knobs, mutes and the mixer while you perform. To keep those moves too, record a take at the same time (Tutorial 12).
- A section's length matters in Live mode only for its fill and for recording.

### Record a performance

1. Press **Clear order** under the Song order heading, so the recording starts from an empty song.
2. In Live mode, press **● Record** (it turns red), choose the first pad and press **Start**.
3. Play the song from the pads. Each time a section starts, including each time it loops, it's added to the end of the song order. Watch the timeline fill as you play.
4. Press **Stop** and **● Record** again to finish.
5. Choose **Song** mode and press **Start** to hear the performance played back exactly.
6. Tidy it with **‹ › ×** on the timeline blocks, or record again.

Recording captures the order of sections only. Save the song to keep it (Tutorial 9).

## Tutorial 9: Save, open and export

You save the song as a file, open it again, and export it as a WAV you can play anywhere.

### What a song file holds

A song is one `.pulsar.json` file with everything in it: tempo, swing and master level; all eight banks of every box with their lengths; each box's sound settings; the mixer and pedals; and the sections and song order. Open it later and the whole studio comes back exactly as it was.

Pulsar also autosaves your current work as you go, so quitting and reopening carries on where you left off. Saving to a file is how you keep a song for good.

### Save and open in the Mac app

1. Choose **File › Save** (⌘S). The first time, name the song; it goes in **\~/Music/Pulsar**.
2. Open **Help › Pulsar Studio Tutorials** to read this guide offline in your browser. **Your First Cables** and **Modular Workshop** are also in the Help menu.

The window title shows the song's name, with **Edited** after it while there are unsaved changes. The name also replaces "Master clock" in the transport.
3. **File › Save As…** (⇧⌘S) saves a copy under a new name, which is handy before trying something risky.
4. **File › Open…** (⌘O) opens a song; **File › Open Recent** lists the last ten.
5. **File › New Song** (⌘N), Open, Close and Quit ask first if there are unsaved changes: **Save**, **Don't Save** or **Cancel**.
6. **File › Show Songs Folder** opens \~/Music/Pulsar in the Finder.

### Export to WAV (Mac app)

1. Choose **File › Export Audio…** (⌘E).
2. Choose **what to render**:
   - **The song, once through:** available in Song mode with a song order. It shows the bars and roughly how long.
   - **N bars:** of whatever the current mode plays. Pattern mode loops the panel banks, Song mode plays from the top, and Live mode loops the cued section. Use this for a loop or a short preview.
3. Leave **Stereo mix** selected and choose **24-bit** for keeping and mastering, or **16-bit (dithered)** for CDs and some players; **48 kHz** or **44.1 kHz**.
4. Choose the **loudness**:
   - **As mixed**: exactly as you hear it.
   - **Streaming · −14 LUFS**, **Balanced · −11 LUFS**, **Club · −8 LUFS**, or **Your own** number: Pulsar renders the song, measures it, turns it up or down and renders again (two to four times) until it lands on that loudness, with Wall holding true peaks under −1 dBTP.
5. Leave **Let echo and reverb ring out** on, so the end isn't chopped off. Pulsar keeps rendering after the last bar until the echoes and reverb die away (up to 10 seconds), then trims the silence.
6. Press **Export…**, choose a name and place (it starts in \~/Music/Pulsar/Exports), and watch the progress bar.
7. When it's done, the window shows the length and the measurements: integrated loudness, true peak, loudness range and the loudest 3 seconds. A note follows if the target was out of reach or Wall had to work hard. Press **Show in Finder** to find the file.

For separate tracks choose **Stems · dry** or **Stems · mastered** and give the new folder a name. Each of the seven stereo WAVs starts at the same downbeat and keeps the same tail length. Import them all at bar 1. Check mutes and solos first, as silent strips give you silent files.

- **Dry** takes the instrument before Drive, inserts, EQ, Duck, pan and fader. Start here for a fresh mix.
- **Mastered** keeps the strip, its sends and the master settings. Glue and Wall react to each strip separately, so adding the files together can sound different from the stereo mix. Loudness targets apply only to the stereo mix.

There is a one-hour limit before the tail. If the slowest tempo could take you over, Pulsar warns you. Choose fewer bars to shorten the export.

The export renders faster than real time in the background, so you can keep the track playing while it works. It always ends exactly at the end of the last bar, before the tail.

**Tips:**

- Streaming services play everything at about −14 LUFS, so a louder master gets turned down there and only loses punch. Export **Streaming −14** for them; **Balanced** or **Club** for Bandcamp and DJs. Tutorial 32 has the whole routine.
- Export a few bars of a single box by soloing it on the Mixer first: what you hear is what gets exported.

## Tutorial 10: Arrange an acid house track

You build a 4½-minute acid house track from a new song: 909 drums, a 303 line that grows from a pulse into full squelch, a breakdown with the bass alone, and a peak. It uses everything from Tutorials 1 to 9.

Acid house is about one sound changing slowly: the 303's filter. The drums stay steady; the bass line opens up, closes down and opens again over several minutes. So the arrangement is mostly about when the bass changes and when the drums step back.

### 1. Set up

1. **File › New Song** (⌘N). Set **Tempo** to **124** and **Swing** to about **8%**.
2. Squelch-03: **Wave** saw, **Cutoff** 15%, **Reso** 75%, **Env mod** 40%, **Decay** 30%, **Accent** 70%, **Drive** 40%. Starting closed leaves room to open later.
3. Nova-6: chord set **Detroit stabs**, patch **House stab**, **Gate** 20%, **Chorus II**.

### 2. Build the banks

| Box | Bank | Steps | Role |
| --- | --- | --- | --- |
| Vector-9 | A | BD 1, 5, 9, 13 · CP 5, 13 · OH 3, 7, 11, 15 · CH all even steps (Level 35%) · AC 3, 7, 11, 15 | Main groove |
| Vector-9 | B | BD 1, 5, 9, 13 · OH 3, 7, 11, 15 | Kick and hats only |
| Vector-9 | C | Copy of A, plus SD 9 to 16 and AC 13 to 16; BD 13 off | Fill |
| Vector-9 | D | Copy of A, plus RD 1, 3, 5 … 15 (Level 30%) | Peak, with a driving ride |
| Pulsar-16 | A | RS 4, 7, 12, 15 · CP 5, 13 · CB 11 (Level 35%) | 808 percussion layer |
| Squelch-03 | A | The line from Tutorial 3 | Main line |
| Squelch-03 | B | Copy of A, plus Accent on 4 and 9, Slide on 1 and 8, Oct up on 9 | Busier, wilder line |
| Squelch-03 | C | C on 1, 4, 9 and 12 only | A low pulse to start from |
| Nova-6 | A | Pad 1 (Cm11) on 3 and 11 | Off-beat stabs |

Use **Copy** and **Paste** for the banks that start as a copy of another (Tutorial 5). Leave Pulsar-16 and Nova-6 bank B empty.

### 3. Make the sections

On the Song tab, press **Clear order**. Rename the four starter sections and add three with **+ New section** so you have these seven:

| Section | Bars | Vector-9 | Pulsar-16 | Squelch-03 | Nova-6 | Fill (Vector-9) | Echo | Hall |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Intro | 16 | B | — | — | — | C | off | off |
| Acid in | 16 | A | — | C | — | C | on | off |
| Groove | 32 | A | A | A | A | C | on | on |
| Break | 16 | — | — | A | A | none | on | on |
| Build | 8 | B | A | B | — | C | on | off |
| Peak | 32 | D | A | B | A | C | on | on |
| Outro | 16 | B | — | C | — | none | on | off |

Press **+ Song** on each card in the order above. The song is 136 bars, about 4 minutes 23 seconds at 124 BPM.

### 4. Ride the filter

The sections handle the patterns; your hands handle the 303. Play the song in **Song** mode and work Squelch-03's knobs as it goes:

1. **Acid in:** open **Cutoff** slowly from 15% to about 30% over the 16 bars.
2. **Groove:** move **Cutoff** between 25% and 45%, and push **Env mod** up towards 60% for more "yow".
3. **Break:** with the drums gone, turn **Reso** up to 90% and sweep **Cutoff** down, then back up as the break ends. This is the moment the track is built around.
4. **Build:** open **Cutoff** to about 60% and raise **Drive** to 60%.
5. **Peak:** big, slow sweeps from 30% to 70%; raise **Accent** so the accented notes scream.
6. **Outro:** close **Cutoff** back down to 15%.

If you want a section to last longer while you play, switch to **Live** mode and cue sections from the pads instead (Tutorial 8).

### Add Orbit-1

Orbit-1 (Tutorial 13) gives the track a lead for the Peak and a live arpeggio for the Break.

1. **Sound:** click the **Square lead** patch, then set **Range** to **4'**, **Gate** to **35%** and **Porta** to **Off**. Short, high and clean, so it cuts above the 303 rather than fighting it.
2. **Bank A**, 16 steps, all in C minor like the rest of the track:

| Steps | Notes (extras in brackets) |
| --- | --- |
| 1–8 | C (Oct up, Accent) · rest · G · rest · A# · rest · C (Oct up) · rest |
| 9–16 | D# (Oct up, Accent) · rest · C (Oct up) · rest · A# · G (Tie) · G · rest |

3. **Sections:** on each Song card, set Orbit-1's bank to **A** in **Peak** and **—** everywhere else.
4. **The Break, live:** in the **Arp & transpose** box set **Arp** to **Up**, **Rate** to **1/16** and **Oct** to **2**, and turn **Hold** on. Click Orbit-1's panel so it has the keys. When the Break starts, press **A**, **E** and **G** together (C, D# and G) and let go: Orbit-1 arpeggiates the chord against the 303 for the whole Break. As **Build** starts, turn **Hold** off to stop it, and set **Arp** back to **Off** before the Peak so the sequenced lead plays.

Orbit-1 is set to — in the Break, which only stops its pattern; the live arp still plays. Pressing **Stop** also clears a held arp.

### 5. Mix and export

1. Mixer: Squelch-03 **Echo** about 25% with **Tape Echo** Time **3/16**; Nova-6 **Hall** about 35%; Vector-9 **Low** +2 dB.
2. **Glue:** Squash until it shows 3 dB of reduction on the kicks, **Release** fast, so the track pumps a little.
3. **File › Export Audio…**, **The song, once through**, 24-bit.

To get your filter rides into the WAV, record them as a take (Tutorial 12): press ● Rec, then Start, and ride the knobs through the whole song; Export then includes them. Without a take, the export uses the knobs where they are when you press Export, so set **Cutoff** to about 35% before exporting for a balanced version, or export the sections you like as separate loops.

## Tutorial 11: Arrange an electro track

You build a 3¾-minute electro track from a new song: an 808 beat with tom fills, an octave-jumping square-wave bass, brass stabs and a breakdown you play a lead over.

Electro is the 808's genre. Where acid house rides one slowly changing sound, electro is tight, straight and robotic: a syncopated kick, ticking 16th hats, hand claps, toms and a bass that bounces between octaves. Vector-9 sits this one out.

### 1. Set up

1. **File › New Song** (⌘N). Set **Tempo** to **128** and leave **Swing** at **0%**: electro is played dead straight.
2. Pulsar-16 voices: **BD** Decay 80%, Tune −3 st (a long, low boom); **SD** Snappy 70%; **LT**, **MT** and **HT** Tune +3 st for brighter toms.
3. Squelch-03: **Wave** square, **Cutoff** 40%, **Reso** 25%, **Env mod** 35%, **Decay** 20%, **Accent** 50%, **Drive** 25%. Low resonance and short decay give a rubbery bass rather than a squelch.
4. Nova-6: chord set **Detroit stabs**, patch **Brass**, **Gate** 15%, **Chorus I**.

### 2. Build the banks

| Box | Bank | Steps | Role |
| --- | --- | --- | --- |
| Pulsar-16 | A | BD 1, 7, 11 · SD 5, 13 · CP 5, 13 · CH every step 1 to 16 (Level 40%) · AC 3, 7, 11, 15 · CB 4, 12, 15 (Level 35%) | Main beat |
| Pulsar-16 | B | Copy of A, plus BD 4 and 16, RS 6 and 10 | Busier beat |
| Pulsar-16 | C | Copy of A with CH 9 to 16 off, plus LT 9, 10 · MT 11, 12 · HT 13, 14, 15 | Tom fill |
| Pulsar-16 | D | CH every step (Level 40%) · CP 5, 13 | Hats and claps only |
| Squelch-03 | A | 1 C (Accent) · 3 C (Oct up) · 6 C · 7 D# · 9 F · 11 C · 12 C (Oct up) · 14 A# (Oct down) · 15 C (Slide); all other steps rest | Main bass |
| Squelch-03 | B | The same rhythm a fourth up: 1 F (Accent) · 3 F (Oct up) · 6 F · 7 G# · 9 A# · 11 F · 12 F (Oct up) · 14 D# · 15 F (Slide) | Lift for the second verse |
| Nova-6 | A | Pad 1 (Cm11) on 4 and 7 · pad 3 (Fm11) on 12 | Robot stabs |
| Nova-6 | B | Pad 1 (Cm11) on 1, Hold previous 2 to 8 · pad 6 (A#m11) on 9, Hold previous 10 to 16 | Held chords for the break |

The kick on 1, 7 and 11 is the electro bounce from Tutorial 1; the bass hits around it rather than on top of it. The accented hats on the off-beats give the machine tick.

### 3. Make the sections

On the Song tab, press **Clear order**, then set up eight sections. Vector-9 is **—** in all of them.

| Section | Bars | Pulsar-16 | Squelch-03 | Nova-6 | Fill (Pulsar-16) | Echo | Hall |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Intro | 8 | D | — | — | C | off | off |
| Beat | 8 | A | — | — | C | off | off |
| Verse | 16 | A | A | — | C | on | off |
| Verse up | 8 | B | B | A | none | on | off |
| Main | 32 | A | A | A | C | on | on |
| Break | 8 | D | — | B | none | on | on |
| Main 2 | 32 | B | A | A | C | on | on |
| Outro | 8 | D | — | — | none | on | off |

Press **+ Song** on each card in that order. The song is 120 bars, about 3 minutes 45 seconds at 128 BPM. The tom fill on the last bar of Intro, Beat, Verse, Main and Main 2 announces each change, as on classic electro records.

### 4. Play it

1. Play in **Song** mode. Electro doesn't need big filter rides; small moves of Squelch-03's **Cutoff** (35% to 50%) keep the bass alive.
2. In the **Break**, play a lead on Nova-6 from the computer keyboard (**A** to **K**, **Z** / **X** for octave) over the held chords. Try notes from C minor: C, D#, F, G and A# (keys **A**, **E**, **F**, **G** and **U**).
3. For a robot-voice colour, switch Nova-6 to the **Hoover-ish** patch for the Break, and back to **Brass** after.

### Add Orbit-1

Orbit-1 (Tutorial 13) adds the blippy, computer-game counter-melody that electro records hang over the beat.

1. **Sound:** click the **Square lead** patch, then set **Range** to **4'**, **Gate** to **20%**, **Porta** to **Off**, **VCO Vib** to **0** and **Env R** to **1**. Every note becomes a short, dry blip.
2. **Bank A**, 16 steps:

| Steps | Notes (extras in brackets) |
| --- | --- |
| 1–8 | rest · rest · C (Oct up, Accent) · rest · G · rest · rest · C (Oct up) |
| 9–16 | rest · D# (Oct up) · rest · rest · A# (Accent) · rest · G · F |

The blips stay off the kicks on 1, 7 and 11, so they tick against the beat instead of stacking on it.

3. **Sections:** set Orbit-1's bank to **A** in **Main** and **Main 2**, and **—** everywhere else.
4. **Mixer:** pan Orbit-1 a little left, opposite Nova-6, with **Echo** about **20%** so the 1/8 repeats bounce off the hats.

For more movement in **Main 2**, turn **Key transpose** on and press **F** (+5) for two bars, then **A** (C, no shift) for two, all the way through; record it as a take and it plays back in the export.

### 5. Mix and export

1. Mixer: keep Squelch-03 dry (**Echo** 0) and add **Low** +2 dB so the bass is round. Give Nova-6 **Echo** about 30% with **Tape Echo** Time **1/8** for clipped, robotic repeats, and pan it a little right. Pulsar-16 **Hall** about 10%.
2. **Glue:** a light 2 dB of reduction, **Release** medium. Electro should punch, not pump.
3. **File › Export Audio…**, **The song, once through**, 24-bit. Record your performance as a take first (Tutorial 12) and the export includes the live lead and any knob moves. Patch switches are recorded too, so switching to Hoover-ish for the Break and back to Brass plays back in the export.

## Tutorial 12: Record a take

You record a performance (filter rides, mutes, live notes) over your song, play it back exactly, and export it.

A **take** records what you do while the song plays: knob, fader and pedal moves, patch switches, mutes and solos, bank and section changes, and notes played live on Nova-6 or by tapping drum voices. Each move is stored at the exact point in the song where you made it, so it replays on the same 16th, even with swing. Pattern edits are not part of a take: they change the song itself.

While you play or record, a narrow strip stays at the top as you scroll down to Squelch-03. Look for the red **● REC** while recording. In Song mode you can see the part number, section name, current bar, beat and next section. The coloured line fills across the section. For an eight-bar build, start opening Cutoff at **Bar 5 of 8** and bring it back on beat 4 of the last bar.

In Live mode **Next** shows the pad queued for the next bar. In Pattern mode the bar count runs from Start and the line follows one bar at a time.

The **Take** controls sit next to Start: **● Rec**, **Play take**, **Clear**, and a display that shows the take's length and number of moves.

### Record

1. Open the acid track from Tutorial 10 (or any song), in **Song** mode.
2. Set Squelch-03's **Cutoff** to where you want it at the start, about 15%.
3. Press **● Rec**. It turns red and the display says *Armed: press Start to record*.
4. Press **Start** and perform: ride Cutoff, Reso and Env mod through the sections, stomp the Tape Echo on and off, mute Pulsar-16 for a few bars. The display counts the time and the moves.
5. Press **Stop** to end the take. The display shows its length and moves, and **Play take** lights up.

### Play it back

1. Press **Start**. Pulsar first puts every knob back where it was when you started recording, then replays your moves exactly.
2. The panels don't move on their own during playback; you hear the moves, but the knobs stay where you left them.
3. Press **Stop**. The engine goes back to the values the panels show.
4. Press **Play take** to turn playback off and play the song without the take; press it again to turn it back on.

### Redo, clear, keep

- To try again, press **● Rec** and **Start**: the new take replaces the old one. A take with no moves leaves the old one in place.
- **Clear** throws the take away.
- You can still change knobs while a take plays; those changes aren't recorded unless you're recording.
- The take is saved in the song file with **File › Save**, so it's there next time you open the song.

### Export with the take

With **Play take** on, **File › Export Audio…** includes the take: the export window says so and how many moves it has. Your filter rides and live notes are in the WAV, on the exact samples where you played them. Turn **Play take** off to export without it.

**Tips:**

- Record the whole song in one pass for the most natural result; a take starts at the beginning of the song.
- In Live mode, a take records your pad choices along with everything else, so you can perform an arrangement and your knob rides at the same time.

## Tutorial 13: Orbit-1, a lead line

You write a two-bar lead melody on Orbit-1, the SH-101-style monosynth, shape its sound, play it live, and bring it into a song.

**The panel:**

- **Step editor** on the left, as on Squelch-03: a one-octave keyboard, **Rest**, **Oct down**, **Oct up**, **Accent**, **Tie** and **‹ ›**. A tie runs the note into the next step without restarting it (a red bar under the step).
- **Page** buttons show 16 steps at a time. Patterns run up to 64 steps; set the length at the top. **Follow** makes the page track the playhead while the song plays.
- **Gate** sets how long each untied note lasts, as a share of a step; **Tune** shifts everything by semitones.
- **Patch:** Classic lead, Square lead, PWM lead, Acid lead, Sub bass and Noise sweep.
- **The sliders**, as on the original: **Mod** (LFO rate and wave: triangle, square, random, noise), **VCO** (vibrato, pulse width, and what moves the width: by hand, the LFO or the envelope), **Range** (16' to 2', octaves), **Source** (pulse, saw, sub, noise, and the sub's mode), **VCF**, **Env** (with Env or Gate for the amp) and **Porta** (portamento time, and Off, On or Auto).

### Write the melody

1. Open the track from Tutorial 4, or start a new song. Set Orbit-1's **Length** to **32**: pages 1–16 and 17–32 light up.
2. Stop the transport so each note plays as you enter it. Click **step 1** and enter the line below: press any extras first, then tap the note; the selection moves on by itself. Press **›** for a rest. Step 17 is on page 17–32, which opens as you get there.

| Steps | Notes (extras in brackets) |
| --- | --- |
| 1–8 | G (Accent) · rest · G · A# · C high (Tie) · C high · rest · A# |
| 9–16 | G (Tie) · F · rest · D# · F (Tie) · G · rest · rest |
| 17–24 | G · rest · G · A# · C high · D (Oct up, Tie) · D# (Oct up) · rest |
| 25–32 | D (Oct up) · C high (Tie) · A# · rest · G (Accent, Tie) · G · rest · rest |

"C high" is the top key of the keyboard. All the notes come from C minor, so the line sits over the Nova-6 chords.

### Shape the sound

1. Press **Start**. With **Classic lead** and **Porta** on **Auto**, the tied notes glide into the next one while the others jump: the SH-101 way of phrasing a lead.
2. Raise **Porta Time** for longer slides; set **On** to glide between every note, or **Off** for none.
3. **Vibrato:** raise **VCO Vib** a little, with **Mod Rate** around 5 for a gentle wobble.
4. Try **PWM lead**: the pulse width sweeps with the LFO for a thick, moving tone. Switch the PWM source to **Env** and each note's width follows its envelope instead.
5. Move **Range** to **4'** to lift the line an octave, or **16'** to drop it.
6. **Gate** at about 30% makes untied notes short and plucky; tied notes still hold.

### Play it live

Click anywhere on Orbit-1's panel: the **⌨ Keys** badge moves to it, and **A** to **K** on the computer keyboard play Orbit-1 instead of Nova-6. **Z** and **X** shift the octave. Hold one key and press another: with Porta on Auto the pitch glides, and letting go of the second key drops back to the first, as on a real monosynth. Click Nova-6 to give it the keys back.

### Bring it into the song

1. On the **Song** tab, every section card now has an **Orbit-1** row. Set its **Bank** to **A** in Groove and Drop, and **—** in Intro and Break, so the lead comes in with the full groove.
2. On the **Mixer** tab, Orbit-1 has its own strip. A little **Echo** (about 25%) and **Hall** (about 30%) suit a lead; pan it slightly opposite Nova-6.
3. Record a **take** (Tutorial 12) while you ride **VCF Freq** or play the lead live, and Export Audio includes it.

Songs saved before Orbit-1 existed open with it empty and sitting out every section, so nothing changes until you add it.

### Arpeggiate and transpose

The **Arp & transpose** box sits under Gate and Tune.

1. Click Orbit-1's panel so it has the keys. Set **Arp** to **Up**, **Rate** to **1/16** and **Oct** to **2**.
2. With the transport stopped, hold **A**, **G** and **U** (C, G and A#). Orbit-1 climbs through the three notes over two octaves at the song tempo. Try **U&D**, **Down** and **Rnd**.
3. Turn on **Hold** and let go: the arp keeps running. Press a new chord with nothing held and it replaces the old one. Turn Hold off to stop it.
4. Press **Start**. The lead from earlier plays as normal; hold some keys and the arp takes over on the beat, then hands back to the pattern when you let go.
5. Turn on **Key transpose**. Now the keys move the pattern instead of playing: **A** (C) is no shift, **F** (F) is +5, **G** (G) is +7. Try C for two bars, F for two, G for two, back to C. The **−** and **+** buttons nudge the shift, and **0** resets it.

All of these are recorded in a take (Tutorial 12), so a transpose change played live comes back on playback and in Export Audio.

## Tutorial 14: Orbit-1 from a blank panel

You clear Orbit-1 down to a single raw oscillator, then build three classic SH-101 sounds from it by hand: a bass, a lead and a noise sweep. Every slider shows a number from 0 to 10, as on the original.

Click Orbit-1's panel so it has the **⌨ Keys**, and play **A** to **K** after each step to hear what changed. Your settings are saved with the song. Clicking a patch button replaces them, so stay off the patch buttons once you start.

### 1. The blank panel

Set everything to this, section by section:

| Section | Settings |
| --- | --- |
| Source | Pulse 0 · Saw 10 · Sub 0 · Noise 0 |
| Range | 8' |
| VCO | Vib 0 · PW 5 · Man |
| Mod | Rate 5 · Tri |
| VCF | Freq 10 · Res 0 · Env 0 · Mod 0 · Kybd 0 |
| Env | A 0 · D 0 · S 10 · R 0 · Env |
| Porta | Time 0 · Off |
| Knobs | Gate 50% · Tune 0 |

Play a few keys. This is the raw sawtooth: buzzy, flat, switching on and off like an organ. Every SH-101 sound starts from here and is made by taking things away and adding movement.

### 2. A bass

1. **Range 16'** drops everything an octave.
2. **Sub 8**, mode **−1 oct**: a square wave an octave below adds weight. Pull **Saw** to **6** so the two balance.
3. **VCF Freq 2**: the filter closes and the sound goes dark and muffled.
4. **VCF Env 6**: now each note opens the filter and it closes again. Set **Env D 3** and **S 2** so the opening is short: that is the "pluck". Set **R 1**.
5. **Res 3** gives the pluck a little bite. **Kybd 5** opens the filter more on higher notes so they don't sound dull.

Play low notes with **Z** pressed once or twice. Compare it with the **Sub bass** patch later; you've just built a close relative.

### 3. A lead

Start again from the blank panel in step 1, then:

1. **Source:** **Saw 0**, **Pulse 8**, **Sub 3**. With **VCO PW 6** and the switch on **LFO**, the pulse width sweeps and the tone moves and thickens. **Mod Rate 4** sets how fast.
2. **VCF Freq 5**, **Res 3**, **Env 3**, **Kybd 6**.
3. **Env A 1**, **D 5**, **S 7**, **R 3**: a soft start and a tail that rings on after the key.
4. **VCO Vib 1** adds a slight wobble to the pitch.
5. **Porta Auto**, **Time 3**: hold one key and press another and the pitch glides; play them separately and it jumps.

This is the sound of Tutorial 13's melody, built by hand.

### 4. A noise sweep

Start from the blank panel again, then:

1. **Source:** **Saw 0**, **Noise 10**.
2. **VCF Freq 1**, **Res 9**, **Env 10**, **Kybd 10**. **Env D 6**, **S 0**, **R 4**. Each key fires a whistling sweep that falls away, pitched by the key because of **Kybd**.
3. **Mod** switch to **Rand**, **Rate 7**, and **VCF Mod 3**: the filter jumps about at random, the bubbling computer sound from old sci-fi.
4. For a laser **zap**, set **Env D 2**: the sweep gets very short.

One more trick: turn **Noise** down to **1** and **Res** up to **10**. The filter starts ringing on its own as a pure whistle, and the trace of noise is just enough to start it. With **Kybd 10** it follows the keyboard in tune, and **VCF Freq** sets how high it sits.

### 5. The Gate switch

On any of these, flip **Env** to **Gate** at the end of the Env section. The volume now just switches on and off with the key, while the filter still follows the envelope. That gives the snappy, organ-like articulation of many 101 basslines.

## Tutorial 15: Play a sequence through the changes

You make a 3-minute Hi-NRG track in the style of the late-70s Munich sound: an octave-bouncing synth bass and a four-to-the-floor beat. The bass plays one 16-step pattern all the way through; you change its key live with **Key transpose**, the SH-101 trick that makes one bar of sequence carry a whole song.

Only two boxes play: Pulsar-16 and Orbit-1. Everything else is — in every section.

### 1. Set up

- File › New Song (⌘N). Set **Tempo** to **124** and **Swing** to **0%**.
- **Orbit-1** sound (or start from the bass in Tutorial 14): **Range 16'**, Source **Saw 8**, **Sub 4** (−1 oct); VCF **Freq 3**, **Res 4**, **Env 5**, **Kybd 5**; Env **A 0**, **D 3**, **S 3**, **R 1**; **Porta Off**; **Gate 40%**.

### 2. Build the banks

| Box | Bank | Steps | Role |
| --- | --- | --- | --- |
| Pulsar-16 | A | BD 1, 5, 9, 13 · CP 5, 13 · OH 3, 7, 11, 15 · CH all even steps (Level 35%) | Main beat |
| Pulsar-16 | B | BD 1, 5, 9, 13 · CH all even steps (Level 35%) | Kick and hats |
| Pulsar-16 | C | CH all even steps (Level 35%) · CP 5, 13 | Break, no kick |
| Orbit-1 | A | All 16 steps C: odd steps with **Oct down**, even steps plain; **Accent** on 1, 5, 9 and 13 | The octave bass |
| Orbit-1 | B | C (Oct down) on 1, 4, 7, 11 and 14 only | Sparse bass for the break |

For Orbit-1 bank A, click step 1, then for each odd step press **Oct down** (and **Accent** on 1, 5, 9, 13) before tapping **C**; for each even step just tap **C**. The low and high Cs bouncing in 16ths are the whole groove.

### 3. Make the sections

| Section | Bars | Pulsar-16 | Orbit-1 |
| --- | --- | --- | --- |
| Intro | 8 | B | — |
| Bass in | 8 | B | A |
| Main | 32 | A | A |
| Break | 8 | C | B |
| Main 2 | 32 | A | A |
| Outro | 8 | B | A |

Press **+ Song** on each card in that order. The song is 96 bars, about 3 minutes 6 seconds at 124 BPM.

### 4. Learn the changes

Click Orbit-1's panel to give it the keys, turn on **Key transpose**, and press **Z** once so the octave shows **−1**. Now four keys give the four chords of the track:

| Key | Transpose | Chord root |
| --- | --- | --- |
| **K** | 0 | C |
| **Y** | −4 | G# |
| **U** | −2 | A# |
| **G** | −5 | G |

Press **Start** in Pattern mode and practise: two bars of **K**, two of **Y**, two of **U**, two of **G**, round again. Press a key just before the bar line; the change takes effect on the next step, so a little early is right on time. The **Transpose** readout shows where you are, and **0** resets it.

### 5. Record the take

1. Switch to Song mode, press **● Rec**, then **Start** (Tutorial 12).
2. **Intro** and **Bass in**: stay on **K**.
3. **Main**: play the changes, two bars each, four times round.
4. **Break**: hold on **Y** for the whole 8 bars; the sparse bass on G# hangs there until Main 2.
5. **Main 2**: back to **K** on its first bar, then the changes again. For a lift in the last 16 bars, press **X** (octave 0) and play the same four keys, **K**, **Y**, **U**, **G**: the bass jumps up an octave.
6. **Outro**: press **Z** (back to octave −1), then **K**, and let it run out.

Play the take back to check it. Every transpose you pressed is in it, at the moment you pressed it.

### 6. Mix and export

- **Mixer:** Orbit-1 **Echo** about **20%** with Tape Echo Time **3/16**, **Hall** about **15%**, Low **+2 dB**. Pulsar-16 Hall about **10%**.
- **Glue:** about **3 dB** of reduction, Release fast, so the bass pumps against the kick.
- File › Export Audio…, The song, once through, 24-bit. The take is included, so the export follows your changes.

## Tutorial 16: Your first patch

For a slower introduction with sound clips, try [Your first cables](first-cables.md). Each experiment begins with an empty case.

For a quick listen, open [Seven Steps](../songs/Seven%20Steps.pulsar.json), choose **Modular** (⌘4) and press **Start**. Four hits spread across seven steps pick out different notes from an eight-step tune. Listen for the low note moving around the beat.

For the lesson, save your work and choose **File › New Song**. Open **Modular**. Leave the sequencer on A and bring Output Level 1 down to about 20%. Keep Start running during these experiments. Stop silences the whole case.

Each coloured socket sends a signal. Each white socket receives one. Click the sender and then the receiver, or drag between them. Click a connected input to unplug it. You can send one output to several places. A new cable replaces the old one at an input. The **Load wiring** buttons change cables only, so you can check your work without losing your knob settings or tune.

### 1. Why won't it shut up?

Connect **VCO A Saw → Output In 1**. Bring the level up slowly. Hear that buzz? Turn Tune, then replace Saw with Square. The pitch stays put but the sound becomes hollow. Try to hum the note while you change the cable.

A VCO is a voltage-controlled oscillator. It keeps making a wave. It knows nothing about keys or rests. Turn Tune back to 0 and reconnect Saw. **Drone** loads this one cable.

### 2. Make a note

1. Click **Output In 1** to unplug it. Connect **VCO A Saw → VCA A In**, then **VCA A Out → Output In 1**. Expect silence. The voltage-controlled amplifier (VCA) is shut.
2. Connect **Sequence Gate → VCA A CV**. CV means control voltage. The gate jumps up to 5 volts and back down on each occupied step. You hear the same note pulsing.
3. Connect **Sequence Pitch → VCO A Pitch**. Now you hear the tune. Change a step to the dash for a rest. Try C2 and C3 on adjacent steps. The extra volt doubles the frequency, so the second note sounds an octave higher.
4. Connect **Sequence Gate → Envelope A Gate**, then **Envelope A Out → VCA A CV**. This replaces the abrupt gate with a shape. **Notes** loads the finished wiring.

Turn Attack up slowly. At some point the note barely gets going before the gate ends. Bring it back to 4%. Raise Release until the gaps disappear, then return it to 4%. Attack is the rise, Decay the fall from the peak, Sustain the level held while the gate stays high and Release the fade after it falls.

### 3. Give the note a bright edge

Start from **Notes**. Connect **VCO A Saw → Filter In** and **Filter Low → VCA A In**. Low is the low-pass output. Turn Cutoff down from 80% to 32%. The buzz recedes as the filter removes higher frequencies.

Connect **Sequence Gate → Envelope B Gate** and **Envelope B Out → Filter CV**. Each note starts bright and quickly darkens. Increase B's Decay. Compare that with increasing A's Release. One changes the way the note darkens, the other changes how long you hear it. **Pluck** restores these cables.

#### Where did the notes go?

Connect **LFO Sine → Filter CV** in place of Envelope B. Leave **Cutoff** at 32% and set the LFO **Rate** near 0.2 Hz. Listen for at least ten seconds. You may hear the tune brighten, fade into silence and then sweep back in. Watch the step lights during the quiet part. The sequence keeps going.

The low-frequency oscillator (LFO) sends a smooth wave from −5 V to +5 V and back. At zero volts the filter follows the Cutoff knob. Positive voltage opens it further. Negative voltage closes it. At the bottom of this sweep, the filter cuts out so much of the sound that even the lowest notes can disappear.

Leave the cable in place and raise **Cutoff** to about 70%. Can you hear more of the tune through the quiet part? You've moved the whole sweep upwards. Now try making the sweep narrower.

#### Use Mix to tame the sweep

1. Unplug **Filter CV**. Connect **LFO Sine → Mix A**, then **Mix Out → Filter CV**. Leave Mix B unplugged.
2. Set the **A** knob on Mix to **+10%** and bring **Cutoff** back to about **40%**. Mix now passes a tenth of the LFO signal, so the filter receives just −0.5 V to +0.5 V. Listen for the same note sounding dull on one pass and bright on the next.
3. Slowly raise **A** towards **+50%**. The sweep gets deeper. Its speed stays the same.
4. Turn **A** back to **0%**. The sweep stops. Keep turning to **−10%**. The sweep returns, but now the filter closes as the LFO voltage rises.

You've used Mix as an **attenuator**, a control that reduces a signal. Because it can also turn the wave upside down, it's called an **attenuverter**. The same mixer can shape a control voltage here and blend two sounds in the next patch.

### 4. Build a lead like Orbit-1

Load **Pluck**. Send Sequence Pitch to VCO B Pitch as well. Connect VCO A Saw to Mix A, VCO B Saw to Mix B and Mix Out to Filter In. Set both Mix controls back to **+50%**. Set both oscillators to 0, then move B slightly sharp. That slow swelling is the two waves falling out of step and meeting again. **Twin saw** loads this wiring.

For a square wave one octave below, replace Mix B with VCO B Square and set its Tune to −12. Compare this with the sub oscillator in Tutorial 14. You can now tune the lower voice to other intervals too.

To use an existing Orbit-1 line, enter the melody in Tutorial 13, mute Orbit-1 in the Mixer and load the **Orbit-1** wiring. Studio In supplies its pitch and gate. If Orbit-1 has no notes, this patch is silent.

### 5. Let rhythm choose the melody

Load **Three in eight**. Set Length to 8, Hits to 3 and Rotate to 0. The lit dots mark steps 1, 4 and 7. Both envelopes now listen to that rhythm. The sequence still supplies the pitches.

Change Length to 7. The rhythm comes round one step earlier than the tune. It takes 56 steps for both to return to the start together. Try four hits, add a little Echo and Hall on the Modular mixer strip and you're close to **Seven Steps**. A dash in the pitch sequence holds the last pitch here, because the Euclidean gate decides when to play.

Save the song. For a performance, record a take while turning Cutoff and swapping the cable at Filter CV. The take remembers those moves. Editing a note changes the song itself.

### Trigger a recording

Choose **File › New Song**, open **Modular** (⌘4) and choose **Blank**. Click **Samples** above the case to find **Sample A** and **Sample B** on rail 6. Use **Load…** to choose a recording up to **128 MiB**. Click **Use clip** to keep the whole recording up to **15 minutes**, or trim it with **From** and **Length** in seconds. If a previous version kept only 15 seconds, load the original recording again. Each player connects to its own Output input if free. In a custom layout, **Samples** unfolds the players’ rails and adds any missing player without moving the others.

Press **Start** and tap **Hit** to play a phrase, or connect any gate to **Trig**. Each new pulse restarts the sound. **Cut** stops it until the next trigger. Enable **Loop** with Trig empty to start an ambience with the transport. With Trig connected, the loop waits for a pulse. Hits, cuts and loop changes go into takes. The two recordings are shared by all banks. Saving a song or a patch includes the audio.

Try [Trigger a passing car](first-cables.md#trigger-a-passing-car) from scratch or open [Roadside](../songs/Roadside.pulsar.json) for a wind loop and a car every eight seconds.

### Arrange your case

Load **Notes** and choose **Edit layout**, then **Show wired**. The spare panels go back to the library. You can trace the whole voice from Sequence to Output. The music keeps playing.

1. Drag the amber **VCO A** handle beside Sequence. The cables move with it. With the handle focused, use the left and right arrows to change position or up and down to change rails.
2. Click **⧉** on VCO A. The copy has its own Tune control and starts unplugged. Connect **Sequence Pitch** to its Pitch input and its **Saw** to **Output In 2**. Bring up Level 2 slowly. Detune the copy a little to hear the two voices beat against each other.
3. Choose **+ Rail**, pick an available module in the library and click **Add module**. The case has room for four VCOs, four envelopes, four VCAs and three each of LFO, Filter, Mix and Slew Limiter. The copy button appears while a matching slot is free.
4. Click **×** to return a module to the library. If it has cables, click **Unplug?** to confirm. To hide a whole rail and keep it playing, click its rail number instead.
5. Click **Done**. Zoom with **−** and **+** or click the percentage to return to 100%. Scroll with the trackpad or drag the empty part of a rail header to pan.

**Restore layout** brings back the starting six rails and puts any extra modules on a seventh. It keeps the current wiring. Loading a wiring lesson also brings back any missing panels it needs.

**Follow a silent patch.** With Start running, point at a socket to see its voltage and connections above the case. Follow the oscillator to VCA In, then check VCA CV. If the oscillator is moving but CV stays at zero, follow that cable back to the envelope and check its gate. Use the scope to catch short pulses.

**Keep a patch.** Saving a song includes the layout. To reuse the case in another song, open **My patches**, enter a name and click **Save patch**. The patch stays on this Mac. Loading it replaces the layout, cables, controls, Conductor settings and all eight Sequence banks. Your mixer levels, mutes and song order stay as they were.

## Tutorial 17: Conducting a sequence

You can play the same eight notes over and over and still surprise yourself. Here you'll give one clock to the melody and another to the filter. Listen for which notes jump out.

Save your work, choose **File › New Song** (⌘N), open **Modular** (⌘4) and leave the tempo at 120. Select **Pluck** and press **Start**. If you're working in an existing song, **Solo** beside Mute isolates the case provided no other strip is soloed. The panel's **Solo** and **Mute** each control both outputs. In the Mixer you can still adjust Modular and Modular 2 separately. If just one strip has a setting on, the panel shows **1/2**. Click once to switch it on for both, then again to switch it off for both. **Blank** removes the cables. It leaves the other instruments playing.

### 1. Give the notes a clock

Find **Conductor-8**. The eight small screens show what the eight numbered sockets are sending. Click a screen to edit that output. Click or drag from its **socket** to make a connection.

1. Choose screen **1**. Check that Shape is **Gate**, Rate is **×2** and Level is **5 V**.
2. Connect **Conductor-8 1 → Sequence Clock**. The tune should slow to half speed. The sequencer used to advance four times a beat. Now it advances twice.
3. Set Rate to **×1**. Tap your foot with the notes. Try **×4**, then return to **×2**.
4. Change **Width** from 50% to 10%. The notes become shorter, but the next note arrives at the same time. Return to 50%.

A gate switches between low and high voltage. The jump up starts a step. The drop ends the gate. Unplug Clock and the sequencer follows Pulsar's sixteenths again.

| Rate | At 120 BPM | Cycles per bar |
| --- | --- | --- |
| ÷4 | Once every two seconds | 1 |
| ×1 | Twice a second | 4 |
| ×2 | Four times a second | 8 |
| ×3 | Six times a second | 12 |
| ×4 | Eight times a second | 16 |

### 2. Open the filter on a different rhythm

Keep output 1 at ×2 on Sequence Clock. Leave Envelope A alone so it still controls the volume.

1. Connect **Conductor-8 3 → Envelope B Gate**. This replaces Sequence Gate at that input. Output 3 starts at **×3**. Count two notes against three openings of the filter per beat.
2. Connect the same **3 → Oscilloscope In**. You can send a signal to two places. Choose **2 s** on the scope. After two seconds you should see twelve high stretches across the screen.
3. Change output 3 to **×2**. Each note gets the same bright start. Now try **×1.5**. Which notes have the most bite?
4. Return to **×3**. Raise **Phase** to 25%. Each filter pulse arrives a quarter of its own cycle later. Return to 0%.

**Clockwork** loads this wiring. Like the other wiring buttons, it keeps your current settings. If the notes stop, check that output 1 is a Gate with Chance at 100% and Level above 1 V.

### 3. Bring the tune back early

Connect **Conductor-8 4 → Sequence Reset**. Screen 4 starts at ×1. Stop and restart. You hear the first two notes repeating because every beat resets the sequence, while the clock supplies two notes per beat. When Reset and Clock arrive together, the first note plays immediately.

Set output 4 to **÷2** for four notes, then **÷4** for all eight. Disconnect Reset. The **Euclidean** panel's Clock and Reset work the same way. Try connecting output 1 to its Clock and watch the dots move.

### 4. Give chance a memory

Select output 3. Set **Chance** to 60% and **Repeat** to 12. Each of the twelve pulses in a bar gets a chance to play. The same choices recur next bar. Change **Seed** at the top of Conductor-8 for another pattern. Seed affects all eight channels. Save the song to keep the one you like.

Repeat counts cycles of this output. It repeats the random choices, including the values from the **Random** shape. With Repeat off, the choices keep changing. Stop and restart to hear the same choices from the beginning.

## Tutorial 18: Read the oscilloscope

The oscilloscope draws voltage over time. The newest reading is on the right. The middle line is zero volts. The top and bottom lines are +5 V and −5 V. Connecting an output to the scope lets you inspect it while it continues doing its job elsewhere.

### 1. Watch a filter sweep

Start a new song at 120 BPM, open **Modular** and load **Slow sweep**. Press Start. Select screen **2** and look for **÷4**, **Sine**, **2 V** and **Positive**. The scope receives the same signal as Filter CV.

1. Set the scope to **2 s**. Give it a bar to fill. You should see one smooth hill and valley, staying between 0 and +2 V. Listen for the brightest sound near the top.
2. Switch Range to **Bipolar**. Now the wave dips below the centre line. The negative half closes the filter. Try increasing Level to 5 V. Listen for notes disappearing at the bottom of the sweep.
3. Lower Level to 1 V and try **Triangle**. Move **Peak** to 20%. The short climb and long descent are both visible and audible.
4. Slow the tempo to 90. The sweep still lasts a bar, but a bar now takes longer than two seconds. Change the scope to **8 s**. Three whole cycles should fit once the display fills.

### 2. Find the sound inside a note

Keep the tune playing. Click **VCO A Saw**, then **Oscilloscope In**. This replaces only the cable into the scope. Set the span to **10 ms** and press **Freeze**. The tune keeps going while the trace holds still.

Look for a rising ramp and a sharp drop. Press **Resume**. Higher notes pack more ramps into the same time. Now try **VCO A Square → Oscilloscope In**. Compare the flat tops with the ramps. The tune still sounds the same because the filter is still listening to Saw.

### 3. Trace a silent patch

Load **Notes** and set the scope to **2 s**. Move its input cable along the following path.

| Probe here | What to look for |
| --- | --- |
| Sequence Gate | Rectangles on the occupied steps |
| Envelope A Out | A shaped rise and fall after each gate |
| VCA A Out | Bursts of audio that follow the envelope |

Unplug **Envelope A Gate**. After the release fades, VCA A Out goes flat. Check VCO A Saw at 10 ms. The oscillator is still running. Reconnect **Sequence Gate → Envelope A Gate** to bring the notes back. You've just used the scope to find a missing cable by following the signal.

## Tutorial 19: A whole track, boxes and case together

You build a two-and-a-half-minute track in C minor from Vector-9 drums, a Squelch-03 bass line, a Nova-6 pad and two modular voices. The boxes repeat. The case is the part that keeps changing, and Studio In ties it to the boxes so it never drifts out of the song.

Each instrument gets one job:

| Instrument | Job |
| --- | --- |
| Vector-9 | The steady beat |
| Squelch-03 | The riff that drives the track |
| Nova-6 | One long pad, for the breakdown |
| Modular, Output 1 | A pluck melody that varies itself, clocked by Conductor-8 |
| Modular, Output 2 | A drone that swells after every kick and follows the bass |

### 1. Set up

Save your work and choose **File › New Song** (⌘N). Set **Tempo** to **122** and **Swing** to **10%**.

### 2. Program the boxes

| Box | Bank | What to enter |
| --- | --- | --- |
| Vector-9 | A | BD 1, 5, 9, 13 · CP 5, 13 · OH 3, 7, 11, 15 · CH on every even step (Level 35%) |
| Vector-9 | B | BD 1, 5, 9, 13 only |
| Vector-9 | C | Copy of A, plus SD 13, 14, 15 and 16 |
| Squelch-03 | A | 1 C (Accent) · 2 C · 3 rest · 4 C (Oct up) · 5 rest · 6 D# · 7 C · 8 rest · 9 G · 10 rest · 11 C (Accent, Slide) · 12 A# · 13 rest · 14 C · 15 G · 16 rest |
| Nova-6 | A | **Soft pad** patch, **Deep house** set: pad 1 (Cm9) on step 1, then **Hold previous** to step 16 |

Set Squelch-03's **Cutoff** to about 30%, **Reso** 65% and **Env mod** 45%. Use **Copy** and **Paste** for Vector-9 C (Tutorial 5).

### 3. Patch the case

Open **Modular** (⌘4). Leave the sequencer's eight steps as they are. They're already in C minor. You'll wire two voices. Press **Track** under Load wiring if you get lost: it loads every cable below and keeps your knobs.

**Voice 1, the pluck (Output 1):**

1. **Sequence Pitch → VCO A Pitch.** Turn VCO A **Tune** to **+12** so the tune sits an octave up, out of the bass's way.
2. **VCO A Saw → Filter In**, **Filter Low → VCA A In**, **VCA A Out → Output In 1.**
3. **Sequence Gate → Envelope A Gate** and **Envelope A Out → VCA A CV.** Set Envelope A to Attack 2%, Decay 25%, Sustain 0%, Release 15%.
4. **Conductor-8 1 → Sequence Clock.** Output 1 is ×2 by default, so the tune plays in eighth notes. On screen **1**, set **Chance** to **75%** and **Repeat** to **16**. A quarter of the notes now drop out, and the same gaps come back every two bars.
5. **Conductor-8 2 → Filter CV.** Output 2 is a slow sine, one cycle per bar. Set **Cutoff** to about 30%: the pluck brightens and darkens across each bar.

**Voice 2, the drone (Output 2):**

1. **VCO B Saw → VCA B In** and **VCA B Out → Output In 2.**
2. **Studio In Squelch-03 Pitch → VCO B Pitch.** The drone now plays whatever note the bass plays. Turn VCO B **Tune** to **+7** so it sits a fifth above.
3. **Studio In Vector-9 BD → Envelope B Gate** and **Envelope B Out → VCA B CV.** Every kick fires the envelope, so the drone sounds only after each kick.
4. Set Envelope B to Attack **20%**, Decay **30%**, Sustain **0%**, Release **20%**. With the slow attack, the drone swells in after each kick instead of hitting with it. That's the pumping sound of side-chained house, done with a cable.

**One last cable: Studio In Song Section → Sequence Reset.** Each time a new section starts, the pluck tune goes back to its first note, so every section starts the melody the same way.

Press **Start** in **Pattern** mode to check the parts together. The drone stays silent until Vector-9 plays a kick, and it follows the 303 note by note.

### 4. Make the sections

On the **Song** tab, press **Clear order** under Song order. This removes the four starter entries and keeps the section cards. Rename those four cards and add three with **+ New section**. Leave **Fill** at none except where shown. The **Modular** row's bank chooses the sequencer bank, and **—** silences both case outputs.

| Section | Bars | Vector-9 | Squelch-03 | Nova-6 | Modular | Fill (Vector-9) | Echo | Hall |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Intro | 8 | — | — | — | A | none | on | on |
| Groove | 16 | A | A | — | A | C | on | off |
| Build | 8 | B | A | — | A | C | on | off |
| Drop | 16 | A | A | A | A | C | on | on |
| Breakdown | 8 | — | — | A | A | none | on | on |
| Drop 2 | 16 | A | A | A | A | C | on | on |
| Outro | 8 | B | — | — | A | none | on | off |

Set Pulsar-16 and Orbit-1 to **—** in every section. Press **+ Song** once on each card in the order above. Check that Song order shows **7 parts · 80 bars**. That’s about 2 minutes 37 seconds at 122 BPM.

Listen to what Studio In does as the song moves on. In the Intro and the Breakdown there are no kicks, so the drone falls silent by itself and the pluck plays alone. When the drums return, the drone comes back, already following the bass. You haven't programmed any of that into the sections.

### 5. Mix

| Strip | Settings |
| --- | --- |
| Vector-9 | Level 80%, Low +2 dB |
| Squelch-03 | Level 70%, Echo 15% |
| Nova-6 | Level 45%, Hall 40% |
| Modular (the pluck) | Level 55%, Pan L20, Echo 35%, Hall 20% |
| Modular 2 (the drone) | Level 40%, Pan R20, Low −4 dB, Hall 25% |

Set **Tape Echo** Time to **3/16** so the pluck's echoes land off the beat. Pan the two case voices apart so they don't sit on top of the bass in the middle.

### 6. Perform it as a take

The case is most alive when you play it. Choose **Song** mode, press **● Rec**, then **Start**, and work the case as the song runs:

1. **Intro:** turn the pluck's **Cutoff** up from 20% to 35%.
2. **Build:** on Conductor-8 screen **1**, lower **Chance** to about 50%. The melody thins out and the tension rises. Put it back to 75% for the Drop.
3. **Drop:** change screen **1**'s **Rate** to **×4**. The pluck doubles its speed and still lands on the beat.
4. **Breakdown:** change **Seed** for a new pattern of gaps, and raise Envelope A's **Decay** so the notes ring into the pad.
5. **Outro:** bring **Cutoff** back down until the pluck fades into the kick.

Press **Stop**. With **Play take** lit, press **Start** to hear it back. **File › Export Audio…** with **The song, once through** includes the take (Tutorial 12).

**More whole tracks:** [One More Turn](#tutorial-28-one-more-turn-how-a-groove-evolves) builds tension with a single acid riff. [Ghost Circuit](#tutorial-29-ghost-circuit-a-beat-that-plays-two-voices) turns drums into a tune. [Glass Harbour](#tutorial-30-glass-harbour-a-melody-in-the-spaces) trades a melody between instruments. [Night Crossing](#tutorial-31-night-crossing-a-changing-tune-inside-a-fixed-groove) puts a changing tune over a steady beat. Each includes a finished song you can open in Pulsar.

**Try next:** move the drone's pitch cable from Squelch-03 Pitch to **Nova-6 Pitch**, so the drone follows the pad's lowest note in the breakdown. Or patch **Vector-9 OH** to Envelope B Gate in place of BD, so the drone swells on the off-beats.

## Tutorial 20: Catch a voltage

How do you get a tune out of a hiss? Imagine taking a photograph of the noise every time a light flashes. **Sample & Hold** takes that photograph. It remembers one voltage until the next flash.

1. Choose **File › New Song**, open **Modular** (⌘4), load **Steps** and press **Start**. Leave the tempo at 120 and set the scope to **2 s**. Listen for four changes of pitch per second. Some jumps sound decidedly out of tune. That's useful here.
2. Find **Noise** on the green rail. Its **White** output goes to **Sample & Hold Signal**. Click **White**, then **Oscilloscope In**. The scope fills with a fuzzy band. Try **10 ms** to see the detail. The notes keep playing because the scope is just another listener.
3. Connect **Sample & Hold Out → Oscilloscope In** and return to **2 s**. The fuzz becomes a staircase. Each time **Conductor-8 output 1** goes high, Sample & Hold catches the voltage on **Signal**. Its display shows the value it caught. The same pulse starts Envelope A so you can hear the note.
4. Click **Sample & Hold Clock** to unplug it. You'll hear the same pitch over and over. The envelope is still getting pulses. Connect **Conductor-8 output 1 → Sample & Hold Clock** again and the tune starts moving.
5. Turn Noise **Range** down from ±1 V towards zero. The staircase gets shorter and the pitches gather around C3. At zero they settle on one note. Return to **±1 V** to hear the full range again.

**Try another source.** Connect **Conductor-8 output 2 → Sample & Hold Signal**. Its slow sine wave becomes a pattern of steps going up and down. Load **Steps** again to restore the noise cable. Wiring buttons leave your knob settings alone.

## Tutorial 21: Tune the staircase

Choose **File › New Song** (⌘N), open **Modular** (⌘4) and load **Tuned**. Noise supplies changing voltages. Each clock pulse makes Sample & Hold pick one and keep it until the next pulse. Check that the Quantiser shows **C** and **Minor**. Press **Start** if the transport is stopped.

The new cable path is **Sample & Hold Out → Quantiser Pitch**, then **Quantiser Out → VCO A Pitch**. The oscillator goes up an octave for each extra volt. A semitone is one twelfth of a volt. The Quantiser finds the nearest note in the scale and sends out the voltage for that note.

1. Set **Conductor-8 Seed** to **1** and Noise **Range** to **±1 V**. Press **Stop**, then **Start**. With the default clock, the first catch is about +0.65 V. That's 7.8 semitones above C3. The nearest note in C minor is eight semitones up, A♭3. The display uses sharps, so you'll see **G#3**. Slow output 1 to **÷2** if you need longer to read it.
2. Switch between **Steps** and **Tuned**. The pulse stays steady. Listen for the way some slightly different voltages now land on exactly the same note.
3. Stop and restart the transport a couple of times. Listen for the same opening each time. Change **Seed** to **2** and restart. You have a different tune with the same timing and scale.

**If you hear only one note**, check Noise Range and the two cables into Sample & Hold. **If you hear silence**, load Tuned in a new song and press Start. A quantiser produces pitch instructions. The oscillator and amplifier turn them into sound.

## Tutorial 22: Same voltages, different scales

Choose **File › New Song**, open **Modular** (⌘4), load **Tuned** and leave Seed at **1**. For each comparison, play the first bar, stop, change just the scale and start again. Watch the voltage on Sample & Hold and the note beside the scale selector.

The **Notes** line under the Quantiser selectors lists every note the scale allows, starting at the root. It updates even when playback is stopped. The illuminated display beside the selectors shows the single note coming out now, including its octave.

Try switching between **C Minor pentatonic** (C D# F G A#) and **C Major pentatonic** (C D E G A). They share C and G. If the incoming voltage lands close to either one, you can change scales and hear exactly the same note. Watch which notes change as you play the bar again.

| Choose | Listen for |
| --- | --- |
| C Minor | Your starting tune. Hum its first few notes. |
| C Minor pentatonic | Five possible notes per octave. More voltages land on the same note. |
| C Dorian | Like natural minor with a raised sixth. The first catch now lands on G instead of A♭. |
| C Major | The third, sixth and seventh are higher than in natural minor. Listen for which notes stay put. |
| C Chromatic | All twelve semitones are available. Compare this with Steps to hear what rounding alone does. |

Now choose **Minor** and change the root from **C** to **D**. You're moving the set of allowed notes under the same incoming voltages. Some notes move up, others down and some stay where they were. To shift **every** note by the same interval instead, leave the scale alone and turn **VCO A Tune**.

## Tutorial 23: Glide between notes

Choose **File › New Song**, open **Modular** (⌘4), load **Glide** and press **Start**. Set the scope to **2 s**. The **Slew Limiter** sits between the Quantiser and VCO A. The Quantiser shows the destination note. Beside Rise and Fall, the Slew Limiter shows its output voltage as it climbs (↑), falls (↓) or reaches the target (=). For a clear comparison, drag **Rise** all the way up and **Fall** all the way down, then swap them. If the slides are hard to hear, connect **VCO A Saw → Output In 1** to hear the pitch continuously. Load **Glide** again to bring back the envelope.

1. Turn **Rise** and **Fall** all the way down. Compare **Glide** with **Tuned**. Both should give you abrupt pitch changes. Return to **Glide**.
2. Set **Rise** to about **250 ms/V** and leave **Fall** at zero. Listen for a slide upwards and an immediate jump down. Look for sloping climbs and vertical drops on the scope.
3. Swap the settings. Now the pitch dives slowly and springs back up. If you lose the end of a slide as the envelope closes, slow Conductor-8 output 1 to **×1**.
4. Turn both controls up to **1,000 ms/V**. A one-octave jump needs a whole second. When a new note arrives sooner, the glide changes direction from wherever it has got to. The pitch can spend most of its time between the scale notes.

**One last experiment.** Load **Tuned**. Connect **Sample & Hold Out → Slew Limiter In**, then **Slew Limiter Out → Quantiser Pitch**. The scope still watches the Quantiser. Now a slow glide crosses a series of allowed notes, like running a finger along a keyboard. Load **Glide** to hear the smooth version again.

### The Machine Composes

Open [The Machine Composes](../songs/The%20Machine%20Composes.pulsar.json) with **File › Open** and press **Start**. The low voice on the left opens with D, G, A. Listen for a higher A on the right just before the next bar. That's the first reply.

In **Modular** (⌘4), follow Conductor-8 output 1 to the two clocks. Count eight pulses per bar. The Euclidean gate fires on **1, 4 and 7**. Each hit catches a fresh noise voltage and opens Envelope A. The Quantiser picks the nearest note in D minor pentatonic. VCO A plays it through a filter that brightens and darkens over two bars.

VCO B follows the same pitch through the Slew Limiter, one octave higher. Only **Gate** is connected on the Sequence. Every C3 in its banks tells the high voice *when* to answer. Change one to another note and the pitch stays the same. Change it to a dash and that reply disappears.

| Bars | Listen for |
| --- | --- |
| 1–2 | One late reply, then two |
| 3–6 | Echo joins the replies. In bar 6 every call gets an answer |
| 7–8 | The echo drops out and the voices leave more space |
| 9–14 | The replies fill the gaps, sometimes in pairs |
| 15–16 | The texture thins to a final D and its octave |

**Try another melody.** Stop, change the Conductor-8 seed and start again. The answers keep their rhythm. Restore **5135** and restart for the original opening. The song order loops after 16 bars while the noise keeps changing. Stop and Start takes you back to the first draw.

For a 40-second performance plus the reverb tail, choose **File › Export Audio…** and **The song, once through**. Both 44.1 and 48 kHz give the same notes.

## Tutorial 24: Combine rhythms with logic

Choose **File › New Song** (⌘N), open **Modular** (⌘4) and load **Crossbeat**. Loading a wiring changes the cables and keeps your knob settings.

Press **Start**. On rail 6, **Logic** listens to Conductor-8 outputs 1 and 3. One pulses twice per beat, the other three times. Watch the scope at **2 s**. At 120 BPM that's a whole bar. The first sound arrives a little *after* the downbeat. Why?

| A | B | Outputs at 5 V |
| --- | --- | --- |
| Low | Low | None |
| High | Low | OR and XOR |
| Low | High | OR and XOR |
| High | High | AND and OR |

1. Both clocks start high. **XOR** waits until exactly one is high. The instant the faster clock falls, XOR rises and opens Envelope A. A falling edge on one cable can start a note on another.
2. Click **AND**, then **Envelope A Gate**. Patch **AND** to **Oscilloscope In** as well. Listen for the downbeat returning. Only the overlaps get through.
3. Repeat with **OR**. Two overlapping pulses become one longer gate. Watch how many separate attacks survive as you increase output 3's **Width**.
4. Send output 1 to **both** Logic inputs. With identical gates, AND and OR copy the clock and XOR stays silent. Put XOR back on the envelope to check.

Any voltage of at least 1 V counts as high. Try an LFO sine on B. Part of each wave lets the clock through AND.

## Tutorial 25: Switch between phrases

Choose **File › New Song** (⌘N), open **Modular** (⌘4) and load **Phrases**. Press **Start** and count four beats per bar. The first bar plays the eight notes of Sequence A. The next plays eight draws from the Quantiser. The first tune comes back in bar three. Listen for a different answer in bar four.

1. Follow **Song Bar → Sequential Switch Clock**. The first rising edge selects A, the next B, then A again. The display tells you which input reaches **Out**. **B on** is a separate gate that stays high throughout B.
2. Set the scope to **8 s**. Look for matching staircases in bars one and three. Conductor-8 output 1 clocks both pitch sources and opens Envelope A. Both sources keep running while the switch listens to the other one.
3. Patch **Conductor-8 output 4 → Switch Clock**. At ×1 the sources now trade every beat. Connect **Song Bar → Switch Reset**. Change output 4 to **×1.5** and then **÷3**. Reset cues A for the next clock, even when both edges arrive together. Between edges the current input keeps playing.
4. Unplug Reset and Clock. The switch now follows the studio sixteenths. Try swapping the two pitches for two gates and sending Out to **Envelope A Gate**.

Reload **Phrases** and restart. For a fixed answer, patch **Sequence Pitch → Voltage A In** and **Voltage A Out → Switch B**. Set **Amount** to +100% and **Offset** to +1 V. Every second bar now repeats the same phrase an octave higher.

## Tutorial 26: Build a self-generating ambient piece

Choose **File › New Song**, set **72 BPM**, open **Modular** (⌘4) and load **Drift**. Imagine a line of long notes where each new note grows out of the previous one. The clock chooses when, the noise chooses the pitch and a slower wave moves the colour.

1. Set Conductor-8 output **4** to **÷2**, Gate, **75% Width**. Each note has two beats to breathe. It clocks Sample & Hold and opens Envelope A. Choose **D** and **Minor pentatonic** on the Quantiser. Set Noise Range near **±0.5 V** for small moves.
2. On Envelope A try **Attack 45%, Sustain 70%, Release 55%**. Set Slew **Rise** near **600 ms/V** and **Fall** near **300 ms/V**. Press Start. Watch the pitch curve on the scope at **8 s**.
3. Follow **Conductor-8 output 2 → Voltage B → Filter CV**. Choose **÷8** on output 2. Its positive sine runs from 0 to 2 V. Set Voltage B **Amount** to **−50%** and **Offset** to **+1 V**. The result sweeps from 1 V down to 0 V as the original rises. The voltage display lets you check the endpoints.
4. Try Amount at zero. The sweep stops and Offset alone sets a steady voltage. Restore −50%. Leave Mix free for a second voice.
5. In Mixer, turn on **Hall** and raise the Modular strip's Hall send gradually. Return to Modular and reduce output 4 **Chance** to about **70%**. The rests give the reverb room. Listen for a minute before changing the seed.

Save the song. Stop and restart to hear the same opening. Export **32 bars** for a little under two minutes of music plus the tail.

## Tutorial 27: Perform a Berlin School track

Choose **File › New Song**, set **108 BPM**, open **Modular** (⌘4) and load **Berlin**. Use the starter Sequence on bank A. Its eight sixteenths repeat twice a bar. Set **Voltage A Amount** to **+100%** and **Offset** to **+1 V**. The Sequential Switch alternates the original pitch with its octave on each bar pulse.

**Find the accent.** Sequence Gate opens Envelope A on every note. Logic AND passes that gate to Envelope B only on a Euclidean hit. Envelope B opens the filter. Turn Cutoff down near **25%**, set Euclidean **Length 7**, **Hits 3** and listen. The accents walk across the eight notes. Try **Length 8** to lock them in place, then return to seven.

**Prepare the space.** On Mixer enable Tape Echo, keep feedback low and raise the Modular Echo send until you hear a quiet answer between notes. Return to Modular. Practise the moves below, then stop, press **● Rec** and **Start**. Each return to the lower octave marks another two bars.

| Bars | What to play |
| --- | --- |
| 1–4 | Leave the filter low. Listen for the octave changes. |
| 5–8 | Slowly raise Cutoff to 45%. Lengthen Envelope B Decay. |
| 9–12 | Move Rotate by two steps. Bring Voltage A Offset down to zero so both phrases meet. |
| 13–16 | Restore +1 V. Shorten Decay and close the filter gradually. |

Press **Stop**. **Play take** lights up automatically. Press **Start** to hear the moves again. Save the song with its take. Export **16 bars** to keep the performance and the echo tail. For a second arrangement, try Logic **XOR** in place of AND on Envelope B. The notes that used to be dark now carry the accents.

## Tutorial 28: One More Turn, how a groove evolves

Open [One More Turn](../songs/One%20More%20Turn.pulsar.json) with **File › Open**. Press **Start** and listen from **1:28 to 2:16**. Tap a foot when the kick disappears. Keep tapping through the gap at the end of bar 64. When the full kit comes back, does the bass seem to hit harder?

There's only **one bar of bass** in this track. Its notes, accents, level and filter stay exactly the same for 3 minutes 12 seconds. You're going to make that bar feel different ten times.

The starting point is a question suggested by Gene Hunt's *Living in a Land* on Trax. How long can you keep a groove going before you need another riff? Hunt talks about the record in [this interview](https://909originals.com/interview/postcards-from-88-gene-hunt/). The music and timings below belong to our own Chicago acid exercise.

### 1. Learn the bass with your hands

Choose **File › New Song** (⌘N). Stay in Pattern mode. Set **120 BPM**, **Swing 6%**. On Vector-9 bank A put **BD on 1, 5, 9, 13**. Leave everything else empty.

On Squelch-03 bank A, enter this line. Select each numbered step and tap the note. Use the lower C on the little keyboard. A dash means rest.

| Count | Beat 1 | Beat 2 | Beat 3 | Beat 4 |
| --- | --- | --- | --- | --- |
| Steps | 1 2 3 4 | 5 6 7 8 | 9 10 11 12 | 13 14 15 16 |
| Notes | C – C D# | – C G – | – C A# G | – C – D# |

- Put **Accent** on 1, 7 and 11. Raise step 10 with **Oct up**.
- Put **Slide** on 3 and 11. They're the notes you slide *from*.
- Keep the saw. Set **Cutoff 29%, Reso 68%, Env mod 48%, Decay 32%** and **Drive 19%**.

Press **Start**. Count the four kicks aloud. Only the first has a bass note starting with it. The high C arrives just after kick three. The D# on 16 pulls you straight back to C on 1. Try making step 16 a rest for four bars. Put it back. That's the tiny pickup that makes the loop keep asking for another turn.

### 2. Build the kit one row at a time

Use **Copy**, select the destination bank, then **Paste**. Each bank below starts as a copy of the one named. Set the voice levels once, **CH 27%** and **OH 35%**.

| Vector-9 bank | Copy | Change |
| --- | --- | --- |
| A | — | The four kicks you already have |
| B | A | Add CH on every even step |
| C | B | Add CP on 5 and 13 |
| D | C | Add OH on 3, 7, 11 and 15 |
| E | D | Remove all four kicks |
| F | Empty | CH on 2, 4, 6, 8 and CP on 5 only |

Play B for four bars. Switch to C, then D. The closed hats expose the swing. The clap gives the bar a backbeat. The open hats pick up both accented notes on 7 and 11. Now switch to E. The clap still tells you where beats two and four are. That's why you can take the kick away for quite a long time.

### 3. Let one accent drift

Leave Vector-9 on D. Open **Modular** (⌘4), choose **Blank** and scroll down to Logic. We'll add a short breath of noise to an occasional open hat.

1. Patch **Studio In Vector-9 OH → Logic A** and **Euclidean Gate → Logic B**. Set Euclidean **Length 7, Hits 1, Rotate 0**. Leave Clock and Reset empty.
2. Patch **Logic AND → Envelope A Gate** and **Logic AND → Oscilloscope In**. Set the scope to **8 s**.
3. Set Noise **Range** to **±3.5 V**. Patch **Noise White → VCA A In**, **Envelope A Out → VCA A CV**, **VCA A Out → Output In 1**.
4. Set Envelope A to **Attack 0%, Decay 5%, Sustain 0%, Release 2%**. Press Start. Solo Modular if the extra hit is hard to pick out. Clear Solo afterwards.

The hat arrives every four steps. The other gate arrives every seven. Once they meet, they meet again **28 steps later**, every seven beats. Count the beats between the little flashes on the scope. The accent walks backwards by one beat in the bar each time. Change Length to **8** and it vanishes. The gate now lands on 1 and 9, where there are no open hats. Restore **7**.

### 4. Arrange 96 bars

Stop. Open **Song** (⌘3) and press **Clear order**. Rename the four existing cards and add six with **+ New section**. Use Squelch-03 **A** throughout. Set Pulsar-16, Nova-6 and Orbit-1 to **—** throughout. Keep both pedals on, all M buttons off and all fills at none except the one shown. Press **+ Song** once per card in this order.

| Start | Section | Bars | Vector-9 | Modular | Listen for |
| --- | --- | --- | --- | --- | --- |
| 0:00 | Floor | 8 | A | — | Memorise the pickup |
| 0:16 | Ticks | 8 | B | — | Swing becomes obvious |
| 0:32 | Clap | 8 | C | — | Beats two and four settle |
| 0:48 | Open | 8 | D | — | Hats underline the bass accents |
| 1:04 | Drift | 16 | D | A | The extra hiss moves around the bar |
| 1:36 | Weightless | 8 | E | A | The bass carries the low end alone |
| 1:52 | Hold back | 8 | B, **Fill F** | — | Kick returns without the clap or open hats |
| 2:08 | Return | 16 | D | A | Everything comes back at once |
| 2:40 | Peel | 8 | C | — | Listen to the bare accents again |
| 2:56 | Floor again | 8 | A | — | Exactly the opening pattern |

On **Mixer** set Vector-9 to **79%** and Squelch-03 to **68%**. Turn both sends down to zero on those strips. Set Modular to **35%, Pan R16, Echo 0%, Hall 16%**. Save. Select **Song** mode and press Start.

### 5. Find the moment that makes the return work

At **1:36** you lose the kick. At **1:52** you get it back. Why wait another eight bars for the full kit? Try this short listening test.

1. Stop and make a working copy with **Save As**. Clear the order and add just **Weightless → Hold back → Return**. You have a 64-second experiment. Return starts at **0:32**.
2. Listen once with Fill F. At **0:31** the drums fall away for two beats. Hear the little high C and the pickup exposed.
3. Set the Vector-9 fill on Hold back to **none**. Restart. The same notes now have kicks under them. Which return feels bigger?
4. Restore F. This time change Hold back's main bank to D. The entire kit comes back at **0:16**. Listen to what that costs you at **0:32**.

You can spend the return of the kick and the return of the hats separately. Try that trick on one of your own loops.

### 6. Play one control

Reopen the full 96-bar version. On Rack press **● Rec**, then **Start**. Leave the first 32 bars alone. Only touch Squelch-03 **Cutoff**.

- From **1:04**, take 16 bars to climb from 29% to about 48%. Move a little, listen for two bars, then move again.
- At **1:36**, hold still. Let the missing kick do the work.
- At **1:52**, close down to 22%. Leave the two-beat gap alone.
- At **2:08**, let the full kit play for another four bars. At **2:16**, open towards 55%. Ease back to 29% by **2:56**.

Stop at **3:12**. **Play take** lights up. Press Start to hear your ride. Stop, turn Play take off and set Cutoff back to **29%** for the unchanged version. Compare the impact at 2:08. If the drums already give you enough lift, save the filter move for later. With your preferred version selected, choose **File › Export Audio… → The song, once through**.

## Tutorial 29: Ghost Circuit, a beat that plays two voices

Open [Ghost Circuit](../songs/Ghost%20Circuit.pulsar.json). At **1:04** the drums disappear. Listen past the bass for two sounds left behind. A clipped square wave and a little burst of air still play the kick and snare pattern. The last bar of the break gives the trick away.

### 1. Program the boxes

Start a new song at **120 BPM, Swing 8%**. Set up these Pulsar-16 banks. Leave unlisted steps empty.

| Bank | BD | SD | CH | OH |
| --- | --- | --- | --- | --- |
| A | 1, 4, 7, 11, 13 | 5, 13 | Every odd step | 8, 16 |
| B | 1, 7, 11 | 5, 13 | 3, 7, 11, 15 | — |
| C | Copy A | Add 7, 11, 15, 16 to A's snare row | As A | As A |

Set Squelch-03 **Cutoff 28%, Reso 52%, Env mod 42%**. Use plain notes, with no slides, accents or octave shifts. Leave the other steps as rests.

| Bank | 1 | 4 | 5 | 7 | 9 | 11 | 13 | 15 | 16 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | C | D# | C | G | C | A# | G | D# | D |
| B | F | G | F | C | F | D# | C | D# | F |

Return both panels to A. Start in Pattern mode. Count **one, four, five, seven, eleven, thirteen**. Those are the steps with a kick or snare. On 13 they land together. Stop.

### 2. Give the hits different jobs

Open Modular and load **Blank**. Connect **Pulsar-16 BD → Logic A** and **Pulsar-16 SD → Logic B** on Studio In. Patch **XOR → Oscilloscope In** and select **2 s**.

1. **The pitched hits.** Connect **Squelch-03 Pitch → VCO A Pitch**, set Tune to **+12** and patch **VCO A Square → Filter In** and **Filter Low → VCA A In**. Set Cutoff to **46%**.
2. Connect **XOR → Envelope A Gate**, **Envelope A Out → VCA A CV**, **VCA A Out → Output In 1**. Set Attack, Decay, Sustain and Release to **0%, 10%, 0%, 3%**. Start. Expect five notes per bar. Step 13 has gone missing because both inputs are high.
3. **The shared hit.** Set Noise Range to **±3 V**. Patch **White → VCA B In**, **AND → Envelope B Gate**, **Envelope B Out → VCA B CV**, **VCA B Out → Output In 2**. Set Envelope B to **0%, 4%, 0%, 2%**.
4. Solo the case. Change Pulsar-16 to C and wait for the bar line. The hiss moves from one hit to three, on **7, 11 and 13**. The square wave gives up 7 and 11 to make room. Switch back to A and clear Solo.

### 3. Make a drum break with the drums muted

On Song, **Clear order**, rename the four cards and add two. Set Vector-9, Nova-6 and Orbit-1 to **—** throughout. Keep Hall on. Use the **M** button on the named row of the section card. Keep its bank selected so Studio In still gets the pattern.

| Section | Bars | Pulsar-16 | Squelch-03 | Modular | Section mute | Echo |
| --- | --- | --- | --- | --- | --- | --- |
| Footsteps | 8 | B | A | A | Squelch-03 | Off |
| Circuit | 16 | A, Fill C | A | A | — | On |
| Lift | 8 | A | B | A | — | On |
| Hollow | 8 | A, Fill C | B | A | Pulsar-16 | On |
| Return | 16 | A, Fill C | A | A | — | On |
| Exit | 8 | B | A | — | — | Off |

Press **+ Song** on each card. Check **6 parts · 64 bars**. In Hollow, try replacing Pulsar-16 A with **—** for one pass. Now neither gate gets a trigger until the fill. Restore A with M on. That's the difference between taking away the sound and taking away the player.

### 4. Mix and perform

On Mixer keep Tape Echo at **3/16**. Enter these levels and sends.

| Strip | Level | Pan | Echo | Hall |
| --- | --- | --- | --- | --- |
| Pulsar-16 | 77% | C | 0% | 9% |
| Squelch-03 | 63% | C | 8% | 0% |
| Modular | 47% | L20 | 24% | 12% |
| Modular 2 | 36% | R25 | 8% | 35% |

Choose Song mode, save, press **● Rec** and **Start**. At **0:48** open Filter Cutoff towards 60%. In Hollow at **1:04** lengthen Envelope B Release to 12%. Hear the three longer splashes at **1:18**. Snap Release back to 2% at **1:20** when the kit returns. At **1:52** the case drops out. Leave the last eight bars to the boxes. Stop at **2:08**, press Start to replay the take and export **The song, once through**.

## Tutorial 30: Glass Harbour, a melody in the spaces

Open [Glass Harbour](../songs/Glass%20Harbour.pulsar.json). Listen at **0:24**. A low pluck follows the chords for one bar. In the second bar it jumps up and plays a tune. At **0:48** you finally hear the instrument that's been feeding it that tune. This is a slow, spacious dub arrangement. The trick is to let one instrument pick the notes and another decide when you hear them.

### 1. Put the harmony and the answer on separate boxes

Choose **New Song**, set **80 BPM** and leave Swing at zero. A bar takes exactly three seconds. Set Nova-6 to **Soft pad**, **Deep house**, **Chord** mode. On Orbit-1 choose **Square lead**, Arp off. Keep both lengths at 16.

| Bank | Nova-6 step 1 | Nova-6 step 9 | Orbit-1 steps 1, 5, 9, 13 |
| --- | --- | --- | --- |
| A | Pad 1, Cm9 | Pad 3, Abmaj7 | G, D#, C, G |
| B | Pad 2, Fm9 | Pad 4, Gm7 | C, D#, D, A# |

After each Nova chord, press **Hold previous** seven times. Leave Orbit-1's other steps empty and use the normal octave. The four Orbit notes land on the beats.

On Vector-9 put **OH on 3, 7, 11, 15** in bank B. Copy B to A and add **BD on 1 and 9**, **CP on 5 and 13**. Return all three boxes to A. In Pattern mode, listen for the high lead note first and the hat half a beat later. We're going to play each lead note twice, with different sounds.

### 2. Make one voice borrow two tunes

Open Modular and load **Blank**. Find Sequential Switch on rail 6.

1. Patch **Studio In Nova-6 Pitch → Switch A** and **Orbit-1 Pitch → Switch B**. Connect **Song Bar → Switch Clock** and **Song Section → Switch Reset**. The bar swaps the player. The first bar of each section starts on A.
2. Patch **Switch Out → VCO A Pitch** and also **Switch Out → Oscilloscope In**. Set the scope to **8 s**. Leave VCO A Tune at zero.
3. Connect **VCO A Saw → Filter In**, **Filter Low → VCA A In**, **VCA A Out → Output In 1**. Set Cutoff to **32%**. Send **Conductor-8 output 2 → Filter CV** for one slow sweep per bar.
4. Patch **Vector-9 OH → Envelope A Gate**, **Envelope A Out → VCA A CV**. Set Attack, Decay, Sustain and Release to **3%, 22%, 10%, 14%**.

Solo Modular and press Start. Watch **A → Out**. You should hear **C, C, G#, G#** on the hats, the lowest notes of those two chords. On **B → Out** you hear **G, D#, C, G**. Orbit-1's pitch stays at the last note during the rest. The hat gives that pitch a fresh attack.

**Check it by ear.** Move Envelope A Gate from OH to **Orbit-1 Gate**. The pluck now lands on the beat. On the B bar it nearly merges with the original lead when you clear Solo. Put OH back. That half-beat of air makes an answer from a copy.

### 3. Put weight under the answer

Connect **Nova-6 Pitch → VCO B Pitch** as a second cable from the same output. Turn Tune to **−12**. Patch **VCO B Saw → VCA B In** and **VCA B Out → Output In 2**.

Connect **Switch B on → Envelope B Gate** and **Envelope B Out → VCA B CV**. Set Envelope B to **48%, 40%, 65%, 22%**. The B on socket stays high for a whole bar. The low voice swells in once, then follows the chord change halfway through without starting a new envelope. Clear Solo.

### 4. Mix for depth

Keep the low voice in the centre. Pan the two versions of the lead slightly apart. Keep Tape Echo at **3/16**.

| Strip | Level | Pan | Echo | Hall |
| --- | --- | --- | --- | --- |
| Vector-9 | 56% | C | 0% | 22% |
| Nova-6 | 47% | C | 10% | 45% |
| Orbit-1 | 34% | R18 | 22% | 22% |
| Modular | 55% | L25 | 38% | 30% |
| Modular 2 | 31% | C | 0% | 14% |

### 5. Reveal the source

Clear the Song order. Rename the four cards and add two. Each lasts **8 bars**. Leave Pulsar-16 and Squelch-03 at **—**, all fills at none and Echo and Hall on. Use **M** on the section card for the last column.

| Start | Section | Vector-9 | Nova-6 | Orbit-1 | Modular | Mute |
| --- | --- | --- | --- | --- | --- | --- |
| 0:00 | Mist | — | A | — | — | — |
| 0:24 | Lights | B | A | A | A | Orbit-1 |
| 0:48 | Crossing | A | A | A | A | — |
| 1:12 | Far bank | A | B | B | A | — |
| 1:36 | Still water | B | B | B | A | Vector-9 |
| 2:00 | Home | B | A | A | A | Orbit-1 |

Add the six cards with **+ Song**. Check **48 bars**. Listen in Song mode. In Still water, the hat has disappeared from the mix but the answer still lands exactly where it was. In Home, the hat returns and the lead disappears, leaving its reflection.

### 6. Perform the space between notes

Save. Press **● Rec** and **Start**. In Lights, raise the Modular Echo send slowly from 38% to 50%. Bring it down to 20% as Crossing begins so you can hear the lead enter. In Still water, briefly turn the send up on the last pluck of a B bar, then down again. The echo already in the pedal rings on. Restore 38% for Home.

Stop at **2:24**. Replay the take and listen to the last six seconds with your eyes closed. Can you still tell which bar is A? Export **The song, once through** and let the Hall tail finish.

## Tutorial 31: Night Crossing, a changing tune inside a fixed groove

Open [Night Crossing](../songs/Night%20Crossing.pulsar.json). Listen to the opening eight bars. The low pluck makes three attacks per bar. Try singing the rhythm before you try singing the notes. At **0:18** a high voice starts answering. At **1:29** the rhythm section falls away and the same three attacks keep the music moving.

You'll build a **72-bar** track in C minor. You write the bass, the chords and the spaces between the two voices. A seeded noise source chooses their notes. The useful decision here is how much of the music to leave to chance.

### 1. Build a steady floor

Choose **New Song**, **108 BPM**, **Swing 0%**. On Squelch-03 use **Cutoff 25%, Reso 46%, Env mod 32%**. Enter the notes below without accents or slides. On Nova-6 choose **Soft pad**, **Deep house**, **Chord**. Leave unlisted drum and bass steps empty.

| Box | Bank | Pattern |
| --- | --- | --- |
| Vector-9 | A | BD 1, 5, 9, 13 · CP 5, 13 · CH 3, 7, 11, 15 |
| Vector-9 | B | BD 1, 5, 9, 13 only |
| Vector-9 | C | Copy A and add SD 13, 14, 15, 16 |
| Squelch-03 | A | 1 C · 4 C · 7 G · 9 C · 12 D# · 15 A# |
| Squelch-03 | B | 1 F · 4 F · 7 C · 9 F · 12 D# · 15 G |
| Nova-6 | A | Pad 1, Cm9 on 1, then Hold previous through 16 |
| Nova-6 | B | Pad 2, Fm9 on 1, then Hold previous through 16 |

Play the A banks, then try bass B with chord B. The bass attacks stay in the same places. The change from C to F will be your biggest harmonic move. Return to A and stop.

### 2. Give the first voice three chances a bar

Open Modular, choose **Blank** and set Conductor-8 **Seed 37**. Keep output 1 on **×2 Gate**, Chance **100%**. Send it to both **Euclidean Clock** and **Sequence Clock**. Send **Song Bar** to both Reset inputs. Set Euclidean **Length 8, Hits 3, Rotate 0**.

1. Patch **Noise White → Sample & Hold Signal**, **Euclidean Gate → Sample & Hold Clock**, **Sample & Hold Out → Quantiser Pitch**. Set Noise Range to **±0.75 V**, root **C**, scale **Minor pentatonic**.
2. Connect **Quantiser Out → VCO A Pitch**. Leave Tune at zero. Patch **VCO A Saw → Filter In**, **Filter Low → VCA A In**, **VCA A Out → Output In 1**.
3. Send **Euclidean Gate → Envelope A Gate**, then **Envelope A Out → VCA A CV**. Use Attack, Decay, Sustain and Release of **0%, 12%, 22%, 7%**.
4. Set Filter Cutoff to **31%**. Connect **Conductor-8 output 2 → Voltage B In**, **Voltage B Out → Filter CV**. Set Amount to **−50%** and Offset to **+1 V**. Watch the voltage fall as the sine rises.

Solo Modular. Start. Count **ONE two three FOUR five six SEVEN eight**. Each loud count catches a voltage and opens the envelope. Two catches can land on the same note. You'll still hear two attacks. Stop and restart to hear the same opening.

### 3. Write the silences

Leave Sequence **Pitch** unplugged. You're going to use a row of notes purely as a rhythm. In Sequence replace all eight cells in bank A, then enter B and C. Choose **C3** wherever the table shows a note. A dash is the empty option.

| Bank | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A, short answers | – | – | C3 | – | – | C3 | – | C3 |
| B, every gap | – | C3 | C3 | – | C3 | C3 | – | C3 |
| C, no answer | – | – | – | – | – | – | – | – |

1. Patch **Quantiser Out → Slew Limiter In**, **Slew Limiter Out → VCO B Pitch** and **Slew Limiter Out → Oscilloscope In**. Set Rise to **250 ms/V**, Fall near **63 ms/V**. Turn VCO B Tune to **+12**.
2. Connect **VCO B Square → VCA B In**, **VCA B Out → Output In 2**. Send **Sequence Gate → Envelope B Gate** and **Envelope B Out → VCA B CV**. Set Envelope B to **9%, 15%, 20%, 12%**.
3. Start on A. Switch to B at the next bar. Every eighth note now belongs to one voice or the other. Try changing the C3 on step 2 to G3. The reply keeps its pitch because the Quantiser supplies it. Turn step 2 into a rest and the reply disappears. Restore C3.

Select **C**. The low voice keeps playing. Now clear Solo. In a section, **C** leaves that first voice going and **—** removes the entire case. That's how you'll start the track with a single exposed line.

### 4. Arrange the answers

On Song press **Clear order**. Rename four cards and add three. Keep Pulsar-16 and Orbit-1 at **—**. Leave Hall on, Echo on except in Signal, and M off throughout. Fills are on the last bar only.

| Section | Bars | Vector-9 | Squelch-03 | Nova-6 | Modular |
| --- | --- | --- | --- | --- | --- |
| Signal | 8 | — | — | — | C |
| Engine | 8 | B | A | — | A |
| Run | 16 | A, Fill C | A | — | A, Fill B |
| Overpass | 8 | A | B | B | B |
| Suspended | 8 | — | — | B | C |
| Full speed | 16 | A, Fill C | A | A | B |
| Dawn | 8 | — | — | A | A |

Press **+ Song** on each in order. Check **7 parts · 72 bars**. In bar **32** the snare roll and the busy answer arrive together. The roll ends after one bar. The high voice carries its extra notes into Overpass. Listen for that handover.

### 5. Fit the parts together

Keep Tape Echo at **3/16**. Set the mixer as follows.

| Strip | Level | Pan | Echo | Hall |
| --- | --- | --- | --- | --- |
| Vector-9 | 72% | C | 0% | 8% |
| Squelch-03 | 61% | C | 10% | 0% |
| Nova-6 | 40% | C | 10% | 35% |
| Modular | 56% | L22 | 17% | 20% |
| Modular 2 | 32% | R22 | 26% | 33% |

The square wave can sound quite close even at a low level. Bring Modular 2 up from zero until you can follow the answers, then drop it a couple of points. The first voice should still lead.

### 6. Perform a change in range

Save in **Song** mode. Press **● Rec**, then **Start**. Stay on Modular. Use the same seed for the whole performance.

1. Keep Noise Range at **±0.75 V** until Overpass at about **1:11**. Narrow it to **±0.3 V** over eight bars. The voices have fewer notes to choose from.
2. In Suspended at **1:29**, let the low voice repeat itself. Lengthen Envelope A Release to **20%**. Hear the gaps fill even though the high voice is silent.
3. At **1:47** bring Release back to **7%**. Open Noise Range to **±1 V** over the first eight bars of Full speed. Listen to how much further the high voice now has to slide.
4. In Dawn at **2:22**, bring the range back towards zero. The two voices settle on C an octave apart.

Stop at **2:40**. Press Start to hear the take and export **The song, once through**. For another version, turn Play take off, restore Range to **±0.75 V** and try Seed **38**. Listen for the same three attacks, the same replies and a different tune.

## Tutorial 32: Finish a track: loud enough, not crushed

You take a finished song and make its exports sound their best: a mix that isn't leaning on the limiter, Glue set to hold it together without pumping, and files at the right loudness for where they're going. Use any song with a song order; the example **Acid house** works well.

### 1. Give Wall room

1. Open the **Mixer** and press **Start** in Song mode. Watch Wall's gain-reduction bar and the **TP** reading under the master fader.
2. If Wall is taking off more than 2 or 3 dB at the loudest moments, pull the **Master** fader down until it barely moves, often to about **60%**. You are now hearing the mix itself, not the limiter.
3. Check the strips: the loudest box (often the kick or the 303) sets how loud everything else can be. Bring it down a little rather than pushing the rest up.

### 2. Set Glue

1. On **Glue**, start from **Ratio 2:1**, **Attack 10 ms**, **Kick-safe** on and **Mix 100%**.
2. Raise **Squash** until Glue's meter shows **2 to 3 dB** on the busiest bars. The track should sound more of a piece, not smaller.
3. Try **Auto release** on. On a track with long chords or a breakdown it usually breathes less than a fixed release.
4. For more density with the punch kept, turn **Squash** further (4 to 6 dB) and **Mix** down to about **60%**.
5. Compare fairly: stomp Glue off and on while watching **S**. Compression makes things louder, and louder always sounds better at first, so judge with S about the same both ways (nudge the Master if not).

### 2b. Let the kick through

If the kick and bass fight (the low end sounds blurred or Wall works hardest on the downbeats), make the bass step aside for each kick. On the Mixer, find the strip of the box playing your bass line: usually **SQUELCH-03** (or **ORBIT-1** or a modular output if that's your bass). Turn its **Duck** to about **−4 to −6 dB** and **Time** to **150 ms**. The track gets cleaner and Wall has less to do at the same loudness.

Leave Duck off on the drum strips (PULSAR-16 and VECTOR-9): the kick is what sets Duck off, and ducking the drums would make the snare and hats pump with it.

### 3. Read the whole song

1. Press **Stop**, then **Start**, and let the song play through. **I** is its integrated loudness, **LRA** its range.
2. An LRA of **5 to 9 LU** is typical for dance music with breakdowns; much lower means the song never drops back, much higher means the quiet parts may get lost on a phone speaker.

### 4. Export for where it's going

1. **File › Export Audio…**, **The song, once through**, **24-bit**.
2. Export once **As mixed** for your archive. This is the mix exactly as you hear it.
3. Export again at the loudness the place wants:
   - **Streaming · −14 LUFS** for Spotify, Apple Music and YouTube. They turn louder tracks down to about −14 anyway.
   - **Balanced · −11 LUFS** for Bandcamp and downloads.
   - **Club · −8 LUFS** for DJs, if the mix can take it.
4. Read the summary. "Turned up 2.3 dB; Wall took off up to 3.1 dB" is a healthy master. Two notes mean something to fix:
   - **Out of reach**: the mix can't get that loud at −1 dBTP without crushing. Louder needs a fuller mix (more going on between the hits), not more limiting. Choose a lower target.
   - **Wall took off more than 6 dB**: the hits will lose punch. Lower the target, or go back to step 2 and let Glue do more of the work (a little more Squash, Mix lower).

Name the files so you know which is which, such as **Acid house (streaming).wav** and **Acid house (club).wav**.

