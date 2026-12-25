# Your first cables

**Archived guide for the previous interface.** For the current app, see the [Pulsar Native tutorials](native/guide.md).

If you've plugged two things together, turned a knob and heard absolutely nothing, try **[Where did the sound go?](#where-did-the-sound-go)**. You'll make that happen on purpose and fix it with one cable.

Each of these four experiments starts with a new song and an empty case. Pick any one. The first three recordings change halfway through. For [Trigger a passing car](#trigger-a-passing-car), use the supplied clips or your own sounds. Stop Pulsar while you listen, then try to make the change yourself.

[Studio tutorials](tutorials.md) · [Modular workshop](modular-workshop.md)

## Which cable carries the tune?

**Aim** — make one steady sound play four different steps. You'll use two cables. One carries the sound and the other tells it how high to sing.

### Start with an empty case

Save anything you want to keep. Choose **File › New Song** (⌘N), then **Modular** (⌘4). Under **Load wiring** click **Blank**. Leave the tempo at **120**. On rail 4 find **Output** and drag **Level 1** down to **20%**. Press **Start**. Silence is right. No cable reaches the output yet.

### Find a sound you can trust

On rail 4 find **VCO A**. VCO means voltage-controlled oscillator. Think of a key held down on a synth. This oscillator makes a continuous sound as soon as the transport runs.

1. Click the coloured **Saw** socket on VCO A, then the white **In 1** socket on Output. That's what **VCO A Saw → Output In 1** means. You should hear a steady buzz.
2. Drag **Tune** up a little. The buzz rises. Bring it back to **0**. You've proved that this oscillator reaches the speakers.
3. Click **VCO A Square** and then **Output In 1**. Hear the more hollow tone? The new cable replaced Saw. Put **Saw** back into **In 1**.

**Still silent?** The transport button should now read **Stop**. Check that the cable ends at **In 1** and you turned up **Level 1**. In Mixer (⌘2), look at the **Modular** meter. If it's moving, check the master level and the Mac's chosen audio output before changing the patch.

### Give the Tune knob a job you can't do by hand

On rail 3 find **Sequence**, select **A** and set all eight little menus from left to right. The dash is an empty step. A new song comes with some example notes, so replace all eight. **Blank** clears cables only.

| Step | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Note | C3 | – | G3 | – | C4 | – | G3 | – |

The lights move but the buzz stays put. Look at the cables. How could the oscillator know what you've just written?

Connect **Sequence Pitch → VCO A Pitch**. Listen for low, middle, high, middle. The new cable does the fast tuning for you. Turn Tune up a little and the *whole* melody rises with it. Return Tune to 0.

<audio controls preload="none" aria-label="Steady saw, then the four-step tune" src="audio/drone-pitch.wav"></audio>

[Listen to the comparison](audio/drone-pitch.wav) · 0–2 seconds, Saw alone · 2–4 seconds, Pitch connected.

**Why are there no gaps?** On a dash, Pitch holds its last value. The oscillator keeps humming because its Saw goes straight to Output. To prove which cable does which job, click the white **VCO A Pitch** input to unplug it. You lose the tune but keep the buzz. Now unplug **Output In 1**. That's the cable that was carrying the sound.

## Where did the sound go?

**Aim** — make a little bass pattern with real gaps between the notes. You'll put a volume control in the sound's path, then let a rhythm operate it. Four cables in all.

### Make one sound first

Save your work and choose **File › New Song** (⌘N). Open **Modular** (⌘4), click **Blank** under Load wiring and leave tempo at **120**. On rail 4 turn **Output Level 1** down to **20%**. Press **Start**.

Click the coloured **Saw** on **VCO A**, then the white **In 1** on **Output**. You should hear a continuous buzz. The arrow in the instructions below means click the coloured output first, then the white input.

**Get this buzz working before moving on.** Check that the transport button reads Stop, Output In 1 has a cable and Level 1 is up. With this one cable working, you know the oscillator, mixer and speakers can all do their jobs.

### Put a volume control in the way

On rail 4 find **VCA A**. A voltage-controlled amplifier is like a mixer fader you can move with a signal. Its **In** socket takes the sound. Its **CV** socket takes the instruction for how far to open. CV means control voltage.

1. Connect **VCO A Saw → VCA A In**. You still hear the buzz. Saw now feeds two places. You're still listening to the direct cable.
2. Connect **VCA A Out → Output In 1**. This replaces the direct cable. **Expect silence.** All the sound now has to pass through the VCA, and with nothing at CV its fader is all the way down.
3. Turn **VCO A Tune** up and back to 0. Still silent. You've changed the pitch of a sound behind a closed fader.

**Prove it.** Put **VCO A Saw → Output In 1** back for a moment. There's the buzz. Restore **VCA A Out → Output In 1**. It's quiet again. You've narrowed the problem down to one module without guessing or turning everything up.

### Let a rhythm open it

Find **Sequence** on rail 3. Choose **A** and set its eight menus to **C3, –, G3, –, C4, –, G3, –**. Each note sends a short on signal called a **gate**. Each dash leaves the gate low.

Connect **Sequence Gate → VCA A CV**. You should hear four short sounds per second, all on **one pitch**. Imagine tapping the mute button in time. The VCA only knows when to let sound through.

Now connect **Sequence Pitch → VCO A Pitch**. The taps become a tune.

<audio controls preload="none" aria-label="Repeated pulses, then the same rhythm with changing pitch" src="audio/pulse-tune.wav"></audio>

[Listen to the comparison](audio/pulse-tune.wav) · 0–2 seconds, Gate alone · 2–4 seconds, Gate and Pitch with C4 on step 5.

Try changing step 5 from C4 to C3. The high note drops. Change it to a dash and that tap disappears altogether. Restore C4.

### Fix it by ear

Click a connected white input to remove its cable. Try one fault at a time and put the cable back before the next one.

| What you hear | What to check | Cable to put back |
| --- | --- | --- |
| A continuous buzz, no gaps | Is the oscillator going straight to Output? | VCA A Out → Output In 1 |
| The rhythm is right but every note sounds the same | Who tells the oscillator which note to play? | Sequence Pitch → VCO A Pitch |
| Silence, even though the steps are moving | What opens the amplifier? | Sequence Gate → VCA A CV |
| Still silent with the gate connected | What sound is going into the amplifier? | VCO A Saw → VCA A In |

If you're unsure whether Gate is working, connect **Sequence Gate → Oscilloscope In** on rail 1 as well. Choose **2 s**. Look for eight short raised blocks across the display once it fills. With that picture and no sound, check the two audio cables either side of VCA A.

## Why does this knob do nothing?

**Aim** — make a steady low buzz brighten on every beat, like opening the filter on a bass synth and letting it fall back. You'll use a filter, an envelope and a row of triggers. The pitch stays put.

### Get a steady buzz

Save your work, choose **File › New Song** (⌘N) and open **Modular** (⌘4). Click **Blank** under Load wiring. Leave tempo at **120**. On rail 4 drag **Output Level 1** down to **20%**. Press **Start**.

Click the coloured **Saw** on **VCO A**, then click the white **In 1** on **Output**. You should hear a steady buzz. If it's quiet, check that the transport is running and that you're using **In 1** with **Level 1**.

### Try the knob before connecting it

Find **Filter** on rail 4. Move **Cutoff** from about 25% up to 75% and back. Nothing changes. Trace the only cable with your eyes. The sound goes straight past the filter.

1. Click **VCO A Saw**, then **Filter In**. This sends a copy of the buzz to the filter. Turn Cutoff. You still hear the original because that's what's connected to Output.
2. Click **Filter Low**, then **Output In 1**. Now you're listening to the filtered copy. **Low** lets the low frequencies through and takes away some of the high ones.
3. Sweep **Cutoff** slowly between **25%** and **75%**. You should hear the edge return as you turn up. Leave it at **25%**. If the low hum is hard to hear, try **35%**.

### Make the case turn it for you

On rail 3 find **Envelope A**. An envelope makes a movement once each time you trigger it. **Attack** sets how long it takes to rise. **Decay** sets how long it takes to fall towards **Sustain**, the level it holds. We want a quick lift and a fall all the way back, so set **Sustain to 0%**. Leave Attack at **4%**, Decay at **14%** and Release at **4%**.

Connect **Envelope A Out → Filter CV**. Still a steady hum. The envelope knows *where* to send the movement. It needs something to tell it *when* to start.

On **Sequence**, rail 3, choose **A** and enter **C3, –, C3, –, C3, –, C3, –**. Connect **Sequence Gate → Envelope A Gate**. Listen for four little bright accents per second.

<audio controls preload="none" aria-label="Steady filtered saw, then four filter accents per second" src="audio/dark-bright.wav"></audio>

[Listen to the comparison](audio/dark-bright.wav) · 0–2 seconds, Cutoff at 25% · 2–4 seconds, the envelope firing on steps 1, 3, 5 and 7.

### Test your prediction

To get one accent per beat, clear steps 3 and 7. Only 1 and 5 should now contain C3.

Change C3 on step 1 to C4. Should the pitch jump? Listen. Only **Gate** leaves Sequence. The filter receives a movement every time there's a note, whatever its name. The oscillator has no pitch cable, so the hum stays on the same note.

**If the hum never brightens**, turn Cutoff by hand. If that works, check **Sequence Gate → Envelope A Gate** and **Envelope A Out → Filter CV**. If turning Cutoff does nothing, check **VCO A Saw → Filter In** and **Filter Low → Output In 1**. You can use that same test on a much bigger patch. Find out whether the knob works by hand before investigating what's supposed to move it.

## Trigger a passing car

**Aim** — play a recording once, let the clock trigger it for you, then lay a continuous sound underneath. You need no previous patch. Use the practice files [Passing car](audio/passing-car.wav) and [Wind](audio/wind.wav) in **docs/audio**. Both are synthesised sound effects. You can use your own recordings instead.

### Make a sound by hand

1. Save your work. Choose **File › New Song** (⌘N), leave tempo at **120**, open **Modular** (⌘4) and choose **Blank**. On rail 4 set Output **Level 1** near **40%** and **Level 2** near **20%**.
2. Click **Samples** above the case to find **Sample A** and **Sample B**. Their usual home is rail 6. On **Sample A**, click **Load…**, choose **passing-car.wav** and leave **From** at 0 and **Length** at 5. Click **Use clip**. Look for the cable from **Sample A Out** to **Output In 1**. Pulsar connects it when that input is free.
3. Press **Start**. Expect silence. Loading a sound puts it in the player. It still needs a tap to start it. Click **Hit** once. The car approaches, passes and recedes. Leave it for five seconds. It won't come back on its own.
4. Try two taps a second apart. The second tap starts the recording again. **Cut** stops the current sound. A new tap will play it again.

### Let the clock tap the button

Click the coloured **Bar** socket on the **Song** panel on rail 5, then the white **Trig** on **Sample A**. Listen for a few bars. Where did the passing car go?

A bar here takes two seconds. The car takes five. The next pulse restarts the recording before it passes you. Changing the time *between* pulses lets you hear more of the recording.

On rail 1 click screen **4** on **Conductor-8**. Choose **Gate**, rate **÷16**, Level **5 V** and Chance **100%**. Connect its coloured **4** socket to **Sample A Trig**. This replaces the bar cable. Stop and Start. The car should pass once every eight seconds, with three seconds of quiet.

### Put wind underneath

Stop. Use **Sample B → Load…** to open **wind.wav**. Click **Use clip**. Check **Sample B Out → Output In 2**. Turn **Loop** on for B and leave its **Trig** empty. Press Start. The wind starts with the transport and repeats while the car comes and goes. Turn **Level 2** down until you miss the wind, then bring it up a little.

**Try speech.** Stop, load a spoken phrase into A and use **From** and **Length** in seconds to keep just the words you want. Unplug A's Trig by clicking the white socket. Press **● Rec**, **Start** and use **Hit** to place the words in the gaps. Stop and replay with **Play take** lit. Choose the recording before making the take. Replacing a clip changes every hit on that player.

**If it's silent**, check the transport reads Stop, the player's display shows a duration and its Out has a cable to the matching Output input. Try Hit. If that works, check the trigger cable. A patched Loop waits for a trigger. A section with Modular set to **—** leaves the whole case out.

Each player keeps up to **15 minutes** in mono. Start with a WAV file up to **128 MiB**. Save the song to keep the actual clips. Anyone you share it with gets the audio too.

**Hear the finished patch.** Open [Roadside](../songs/Roadside.pulsar.json) with **File › Open…**. Press Start. Listen for the second car at eight seconds. The recordings live inside the song. The **Samples** button brings missing players back without resetting your layout or changing the patch.
