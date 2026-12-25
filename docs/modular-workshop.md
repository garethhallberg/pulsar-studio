# Modular workshop

**Archived guide for the previous interface.** For the current app, see the [Pulsar Native tutorials](native/guide.md).

**New to patching?** [Your first cables](first-cables.md) has four independent experiments. Each starts with a blank case and includes a recording so you can check the sound.

What would you miss if the riff stopped? In *Undertow* it's three high notes. You'll teach the case to answer them, take them away for a minute and bring them back over a different beat.

Open [Undertow](../songs/Undertow.pulsar.json) for the four-minute song or [Undertow Hour](../songs/Undertow%20Hour.pulsar.json) for the [hour-long jam](#play-an-hour). Keep the [cue sheet](#hour-cue-sheet) beside the case while you play. Both use the same patch. [Back to the studio tutorials](tutorials.md).

## Listen before patching

In Pulsar Studio choose **File › Open…** (⌘O), find **Undertow.pulsar.json** in the project's **songs** folder and use **Save As…** (⇧⌘S) to make a working copy. Press **Start** in **Song** mode. Leave your hands off the controls for the first minute.

| Time | What to listen for |
| --- | --- |
| 0:00 | A low sound just left of centre. Tap its rhythm on your knee. The pitches wander but you can keep tapping. |
| 0:20 | A high note on the right, just before the bar turns round. The last bar of the opening hinted at it. |
| 0:40 | Two kicks per bar. Sing the high part as **D, G, A**. Wait a bar. Sing it again. |
| 1:00 | The kick doubles its pace. Does the tune feel faster? The case is running at exactly the same speed. |

Stop. If you can tap the low rhythm and sing the high part, you already know which two things to protect when you start experimenting.

**Short route.** If you're comfortable with cables, go straight to [the arrangement](#arrange-four-minutes). To learn the case, stay with the same two voices through the next three lessons. For help making a sound from an empty case, see [Your first patch](tutorials.md#tutorial-16-your-first-patch).

## Write the gaps

Open a fresh copy of [Undertow](../songs/Undertow.pulsar.json) with **File › Open…**. Use the Sequence like a drum machine first. Each step can fire an envelope, just as a lit pad fires a drum. In this patch a second cable tells the oscillator which pitch to play.

1. Stop, go to **Song** (⌘3) and choose **Pattern**. In **Modular** (⌘4), select **C** on **Sequence**. Pulsar-16's panel is on an empty H, so you can hear the two parts alone.
2. In **Mixer** (⌘2), mute just **Modular 2**. Press Start. Count **1 and 2 and 3 and 4 and**. The low notes fall on **1**, the **and of 2**, and **4**.
3. Unmute **Modular 2**. Tap your other hand on the **and of 1**, **3** and the **and of 4**. That's the high part. Notice the little pause before the second low note.
4. Back on Sequence, change step **5** from G3 to **–**. Keep tapping where G3 used to be. Now put G3 on **6**. Hear how it crowds the next low note? Move it back to 5 and clear 6.

| Count | 1 | and | 2 | and | 3 | and | 4 | and |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Step | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
| Low voice | hit | · | · | hit | · | · | hit | · |
| High voice, bank C | · | D3 | · | · | G3 | · | · | A3 |

### Trace the two rhythms

**Conductor-8 output 1** sends eight pulses per bar to both **Sequence Clock** and **Euclidean Clock**. **Song Bar** resets both. On **Euclidean**, Length 8 and Hits 3 spread three gates round that circle. **Euclidean Gate → Envelope A Gate** starts the low notes. **Sequence Gate → Envelope B Gate** starts the high ones.

Try **Rotate 1** on Euclidean. The low part lands on 2, 5 and 8 too. The two hands have become one heavier sound. Restore **Rotate 0**. You've just found a possible climax for later.

**If the screen and the sound disagree**, look for **Playing** on Sequence. In Song mode the section chooses the playing bank. The bank you click is the one you're editing. Pattern mode lets you audition the bank directly, with changes on the next bar.

## Give the tune an answer

Open a fresh copy of [Undertow](../songs/Undertow.pulsar.json). In **Song** (⌘3) choose **Pattern**. In **Modular** (⌘4) select Sequence bank **C**. Solo **Modular 2** in Mixer (⌘2). Press **Start**, return to Modular and watch **Sequential Switch** for four bars. The same three attacks come round every bar. Every other bar plays the written tune, D3, G3, A3 on steps 2, 5 and 8.

### Make the comparison yourself

Click a coloured output and then a white input to patch a cable. Connecting to an occupied input replaces that cable. Leave the two Envelope Gate cables alone.

1. Patch **Sequence Pitch → Slew Limiter In**. Now you get D, G, A every bar. Change the last A3 to F3, hear the different ending and put A3 back.
2. Patch **Quantiser Out → Slew Limiter In**. The attacks stay in place. The high part now follows the low melody an octave up, with a little slide. Try singing the next three notes before they happen.
3. Check **Sequence Pitch → Sequential Switch A**, **Quantiser Out → Sequential Switch B** and **Song Bar → Sequential Switch Clock**. Restore **Sequential Switch Out → Slew Limiter In**. Stop and restart. The first bar selects A, the second B, then A again.
4. Turn Solo off. Let it play for eight bars. On B bars the low voice is giving the high voice its notes. Listen for the last high note echoing the pitch of the low note immediately before it.

**Switch A and B are sockets.** You can leave Sequence on bank C for this whole experiment. Its Gate still plays on both bars. A dash removes an attack even when the Quantiser is choosing the pitch.

### Where the new notes come from

Follow **Noise White → Sample & Hold Signal**. Each Euclidean hit clocks Sample & Hold, freezing one value from the noise until the next hit. **Sample & Hold Out → Quantiser Pitch** brings that value to a note in **D minor pentatonic** (D, F, G, A, C). **Quantiser Out** feeds VCO A directly as well as Switch B. VCO B is tuned up 12 semitones.

Take **Noise Range** from **±0.80 V** down to **±0.25 V**. Leave it there for four bars. The low line has less room to roam. The written D, G, A still covers the same distance. Open Range back up. That's a way to make a passage feel larger without raising a fader.

For a closer look, set **Slew Limiter Rise** near **600 ms/V** and **Fall** near **0**. Listen for the high voice scooping upwards and jumping down. Return to about **102** and **58 ms/V**. Leave the seed at **5135** while comparing versions. Stop and Start will give you the same draws at the same settings.

### Build the switch into an older patch

Open a copy of [The Machine Composes](../songs/The%20Machine%20Composes.pulsar.json) and select Pattern. Its Sequence is full of C3s because only the Gate was wired. Give bank C steps 2, 5 and 8 the notes D3, G3 and A3. Turn off **Show wired** if the switch is hidden.

Connect **Sequence Pitch → Switch A**, **Quantiser Out → Switch B**, **Song Bar → Switch Clock**, then **Switch Out → Slew Limiter In**. Leave Quantiser Out connected to VCO A as well. One output can feed several inputs. You have given the existing second voice a memory of your tune with four cables.

## Make a family of phrases

Open a fresh copy of [Undertow](../songs/Undertow.pulsar.json), choose **Pattern** in Song (⌘3) and press **Start**. Open **Modular** (⌘4). Pulsar-16 is on empty bank H. Each bar the Sequential Switch alternates between written notes and generated pitches. Sequence controls the rhythm of the high voice on both bars. Play each Sequence bank for at least two bars so you hear both sides of the switch. The table shows every populated step. Leave all other cells on **–**.

| Bank | Steps and notes | Try it when… |
| --- | --- | --- |
| A | All rests | You want the low part alone |
| B | 8 D3 | You want a pickup into the next bar |
| C | 2 D3, 5 G3, 8 A3 | It's time to state the tune |
| D | 2 D3, 5 G3, 8 F3 | The listener expects the A |
| E | 2 D3, 3 F3, 5 G3, 6 A3, 8 D3 | You want two quick pairs |
| F | 3 A3, 6 G3 | You want to dodge all three familiar attacks |
| G | 2 A2, 5 C3, 8 D3 | You want the familiar rhythm in a lower register |
| H | 2 A3, 3 G3, 5 F3, 6 D3 | You want a busy bar with room at the end |

**Try C → D → C.** Wait four bars between clicks. If you can't hear the F, give it another bar. Only the written half of the switch plays that pitch. Next try **C → F → C**. This time both halves change immediately at the bank boundary. You can alter the contour of a tune or move its rhythm independently.

**Write your own hook.** In your copy, replace C with **2 A3, 5 F3, 8 D3**. Hum it twice. Give D the same first two notes but finish on C3. Leave the other six banks alone and play the song. Which of the old phrases now sounds like a good answer? Keep that one. Change the least convincing one by moving just one attack.

To follow the score below with the original melody, reopen the supplied file. You can also keep your new tune and use the same arrangement.

## Arrange four minutes

Open [Undertow](../songs/Undertow.pulsar.json) and choose **Save As…** to make a working copy. In **Song** (⌘3), look at **Theme** and **Stride**. Both ask for Modular C. One uses a sparse kick, the other adds hats, claps and echo. Tap **Theme** in **Live pads**, press **Start**, then tap **Stride** to switch on the next bar. Then try **Stride** and **Turn**. Now the backing stays put and the tune changes.

### Build the order

On a working copy, stop and choose **Clear order**. Your section cards and banks stay put. Press **+ Song** on the named cards in the order below. Check **12 parts · 96 bars**, choose **Song** mode and Start. Every card lasts eight bars at 96 BPM. A slash in the Modular column separates **Bank / Fill**. Hall stays on and the other four instruments sit out.

| Start | Card | Modular | Pulsar-16 | Echo | Job |
| --- | --- | --- | --- | --- | --- |
| 0:00 | Alone | A / B | — | Off | Let the listener learn the low rhythm |
| 0:20 | Signal | B / C | — | Off | Turn the pickup into a habit |
| 0:40 | Theme | C / D | A | Off | Give the tune a pulse |
| 1:00 | Stride | C / E | B | On | Change the room around the tune |
| 1:20 | Turn | D / H | B | On | Change its last note |
| 1:40 | Hollow | F / A | D | On | Lose the kick and the familiar attacks |
| 2:00 | Low tide | G / A | — | On | Keep the rhythm, lower the tune |
| 2:20 | Theme | C / D | A | Off | Give the listener the opening back |
| 2:40 | Rush | E / H | C | On | Let both parts fill the gaps |
| 3:00 | Turn | D / H | B | On | Ease off the extra hits |
| 3:20 | Home | C / A | C | Off | Bring the tune forward over the busiest kit |
| 3:40 | After | B / A | — | Off | Leave the pickup, then just the low voice |

**A is different from —.** Bank A has eight rests, so the high envelope receives no gates. The low voice carries on. Set the Modular bank on Alone to **—** and restart to hear the whole case sit out. Put A back.

### Fix a fill you can't hear

Listen at the end of Theme. Its eighth bar selects Switch B, so bank D's changed last pitch never reaches the oscillator. C and D have identical gates. This is a useful trap when arranging a patch with two pitch sources.

Change **Theme → Modular → Fill** to **H** and play the Theme pad for eight bars. Hear the two pairs and the missing pickup? The rhythm gets through whichever source the switch selects. Both copies of Theme now have that fill. To keep the first understated, restore D, **Duplicate** Theme, name the copy **Return**, set its fill to H and replace only the second Theme block with Return using **×**, **+ Song** and **‹**.

### Test the middle

On the pads play **Turn → Theme**, then **Turn → Hollow → Low tide → Theme**. Let each play eight bars. If the long route makes you anticipate that first kick, the break is doing its job. If you lose the pulse, shorten Low tide to four bars or keep Pulsar-16 D ticking underneath. Try one change at a time.

## Rehearse six minutes

Open [Undertow Hour](../songs/Undertow%20Hour.pulsar.json) and save a copy. All twelve cards now last **24 bars**. At 96 BPM, four beats take 2½ seconds, so each card is exactly a minute. Two extra pads give you somewhere to go between the big moments.

- **Footfall** puts the half-time kick under the low voice. Modular A fills with B over Pulsar-16 A. Echo is off.
- **Suspended** takes the drums out of Hollow. Modular F fills with G. Echo is on.

### Practise one move per minute

With playback stopped, tap **Signal** in **Live pads**. Leave both recording buttons off. Press Start. During bar **24** tap the next pad. You have the whole bar to cue it. If you miss it, carry on and cue the next change by ear.

| Minute | Pad | Your move |
| --- | --- | --- |
| 1 | Signal | Start with Filter Cutoff near 30%. Take eight bars to reach 40%. Leave it there. |
| 2 | Theme | Count how many times the written tune comes round in eight bars. You should get four. |
| 3 | Stride | Move Euclidean Rotate to 1 for two bars, then back to 0. Listen for the hands separating. |
| 4 | Hollow | Drop Noise Range to ±0.30 V. See how little pitch movement you need once the kick goes. |
| 5 | Rush | Bring Range back to ±0.80 V. Leave the filter alone. Can you still pick out the two quick pairs? |
| 6 | Alone | Let the low voice play for sixteen bars. Fade Output Level 1 over the last eight. Fade Level 2 as well to hide the final pickup. |

Stop and reopen the saved starting copy. On a second run, skip Rush and go from Hollow straight to Alone. Decide which ending you prefer. That's a decision you can make on stage with the pads or in advance with the arranger.

### A longer movement inside one chord

Try **Stride** again. Conductor-8 output **2** sends a triangle wave to **Filter CV**. At **÷8** one sweep takes two bars. Change the rate to **÷64**. Now the filter takes sixteen bars, or forty seconds, to go round once.

For the first eight bars take your hand off Cutoff. For the next eight, gently turn against the sweep, darkening the sound as the wave brightens it. Then let go. If the movement gets lost, reduce **Level** on output 2 from **1.65 V** to about **0.8 V** and listen for your hand again. Restore **÷8** and **1.65 V**. Leave output 1 alone during this exercise. It clocks both rhythms.

### Let the drum machine play the case

Try this on a spare copy, with the **Stride** pad looping. You know what a clap on beats 2 and 4 feels like. Find out what happens when that same clap picks the high notes.

1. Patch **Pulsar-16 CP** in Studio In to **Envelope B Gate**. Now the high voice plays on the backbeat. Keep Sequence Pitch patched to Switch A. On the written bars the oscillator holds the last pitch through a rest.
2. In Mixer mute only **Pulsar-16**. You still hear the backbeat through the case. The triggers survive the mixer mute.
3. Cue **Hollow**. The high voice falls silent because drum bank D has no claps. Patch **Pulsar-16 CH → Envelope B Gate**. The closed hats bring the high part back on the offbeats between the four beats.
4. Restore **Sequence Gate → Envelope B Gate**, unmute Pulsar-16 and cue Stride. Decide whether you want to borrow the backbeat for part of the next performance.

## Play an hour

Open the original **Undertow Hour**, save a fresh copy and choose **Song** mode. Check **60 parts · 1440 bars** at **96 BPM**. The order handles the entrances, breaks and returns. Your hands are free for the case. Leave the Live pads alone during this version, as tapping one switches modes.

Use the position strip even when you're in Modular. **Part 21/60** means twenty minutes have passed. Bars **1, 9 and 17** mark the start of each twenty-second stretch. Try listening for the first stretch, making one move in the second and leaving the last for the listener to hear what changed. Skip the move if a phrase is still holding your attention.

### 0–10 minutes · Let them learn the rhythm

Alone → Signal → Alone → Signal → Footfall → Signal → Theme → Footfall → Signal → Theme

Start with **Noise Range ±0.30 V** and **Cutoff 30%**. Take the first four minutes to open Range to ±0.80 V. When Footfall arrives at **4:00**, resist the urge to open the filter too. Let that kick be the event. Bring Cutoff to 40% when the first complete tune arrives at **6:00**. See if you miss it when Footfall comes back.

### 10–20 minutes · Make the groove lean

Theme → Stride → Theme → Stride → Turn → Stride → Theme → Hollow → Turn → Stride

Listen to the first Stride without touching anything. At **13:00**, use Rotate 1 for two bars, then 0 for six. Repeat once. At **15:00** try the reverse balance, six bars together, two apart. Restore 0 before Theme. The drum pattern gives you a reference. Decide which rhythm makes you move more.

### 20–30 minutes · Lose the downbeat

Turn → Hollow → Suspended → Low tide → Hollow → Low tide → Suspended → Hollow → Alone → Signal

At **22:00** the last hats disappear. Set output 2 to **÷64** and let one whole sweep pass. Raise Slew Rise towards **600 ms/V** during Low tide so the high part bends into place. At **26:00**, lower Output Level 1 from **71%** towards zero. Let the answer hang in the air by itself. Bring Level 1 back **before 28:00** or Alone will be very quiet. Restore Rise to about 102 ms/V.

### 30–40 minutes · Rebuild from the kick

Footfall → Theme → Footfall → Stride → Theme → Turn → Stride → Hollow → Turn → Theme

Return output 2 to **÷8**. Leave the first kick exposed. As Theme arrives, take **Level 2** down from **39%** until you can just hear the tune. Keep it low through the next Footfall. Bring it back over the first eight bars of Stride at **33:00**. For the rest of this passage try doing less. Can you hear the F ending on Turn without looking at the screen?

### 40–50 minutes · Spend the busiest phrase

Stride → Rush → Stride → Home → Turn → Rush → Hollow → Home → Rush → Home

The first Rush of the hour starts at **41:00**. Keep your hands still for the first eight bars. At the second Rush, raise Cutoff from **40%** towards **52%**. At **46:00** pull it back to **30%** as Hollow strips the kick away. At the final Rush try four bars of Rotate 1. Restore 0 and 40% for Home. Which return felt bigger, the brighter one or the one after the gap?

### 50–60 minutes · Leave one sound behind

Home → Stride → Turn → Theme → Hollow → Low tide → Suspended → Signal → After → Alone

From **54:00** narrow Noise Range back to ±0.30 V. During Signal let the single high pickup ring. After takes the echo away. During After fade **Level 2** to zero so the fill in the last bar of Alone stays silent. At **59:00** you're back with the rhythm you tapped at the start. At bar 17 gradually fade **Level 1** to zero. Let the effects die away and press Stop. Song mode loops.

### If the music stalls

| What you hear | Try this before adding a new part |
| --- | --- |
| Everything seems to be changing | Set Range near ±0.25 V, Rotate 0 and let the written tune return twice. |
| You can't tell where the riff starts | Bring Modular 2 back to 39%. Listen on a Theme bar with Switch A lit. |
| The echoes sound like extra notes in the way | Lower the Echo send on Modular 2. Wait for the repeats to clear before changing the rhythm. |
| The next peak feels too small | Rehearse it again with the preceding eight bars quieter. Keep the peak at the same level. |

## Hour cue sheet

**Undertow Hour · Song · 96 BPM · 60 parts**. Arm **● Rec** before Start if you want to keep the moves. Each part lasts a minute. Bar 9 is twenty seconds in, bar 17 is forty seconds in.

| Part | Time | Cue |
| --- | --- | --- |
| 1 | 0:00 | Cutoff 30%. Open Noise Range from ±0.30 to ±0.80 V over four minutes. |
| 7 | 6:00 | First Theme. Cutoff 40%. |
| 14 | 13:00 | Rotate 1 for two bars, 0 for six. Reverse the lengths at 15:00. Finish on 0. |
| 23 | 22:00 | Output 2 rate ÷64. Let the sweep finish. Raise Slew Rise to 600 ms/V. |
| 27 | 26:00 | Fade Level 1 down and back to 71% before 28:00. Rise 102 ms/V. |
| 31 | 30:00 | Output 2 rate ÷8. Dip Level 2 during Theme. Back to 39% at 33:00. |
| 42 | 41:00 | First Rush. Listen for the pairs. |
| 46 | 45:00 | Cutoff 52%, down to 30% a minute later. |
| 49 | 48:00 | Rotate 1 for four bars. Back to 0. Cutoff 40% for Home. |
| 55 | 54:00 | Narrow Range to ±0.30 V. |
| 59 | 58:00 | Fade Level 2 out. |
| 60 | 59:00 | Fade Level 1 from bar 17. Stop as the order ends. |

**Lost your place?** Read the part number in the strip. Return Rotate to 0, Output levels to 71% and 39%, Cutoff to 40% and wait for the next cue.

## Keep the performance

**Try a short take first.** Open a copy of [Undertow](../songs/Undertow.pulsar.json) in Song mode. Find Filter Cutoff in Modular (⌘4). Press **● Rec** in the transport, then **Start**. Close the filter for four bars and open it for four. Stop. With **Play take** lit, press Start and listen. The knobs on screen stay still during replay. Save the version you like before making another take.

For the hour, use the same routine with **Undertow Hour**. Set your starting levels before arming. Record the knobs and faders in one pass. Keep the Sequence cells and section cards fixed while recording. Edits to them change the song for the whole performance. The time shown on a finished take marks its last move, so a long stretch with your hands off can make the take look short.

**Prefer to choose every change live?** In a separate copy, cue the first pad before arming the transport's **● Rec**. Your pad changes and knob moves go into the take. Leave the Song view's **● Record** off. That button appends section entries to the order, which holds 64 parts. A card you leave early still has its programmed length in that list. For an editable arrangement, jot down the best transitions and rebuild them with **+ Song**.

### Make a WAV

For the arranged version, leave **Play take** enabled if you recorded one. Check **Song** mode, then choose **File › Export Audio…** (⌘E) and **The song, once through**. The manual bars box stops at 512. The full order gives you all 1,440 bars. Keep the tempo at 96 BPM for this version. Slowing it down would take the music past the one-hour render limit. An effects tail can add a few seconds.

For a short Live rehearsal, export the number of bars you played, for example **144 bars** for the six-minute exercise. Listen to the first pad change before relying on a longer recording. See [Record a take](tutorials.md#tutorial-12-record-a-take) for the controls.

## Start from your own riff

Open [Undertow](../songs/Undertow.pulsar.json) and save a new copy. Choose Pattern in Song (⌘3), press Start, open Modular (⌘4), select Sequence bank C and patch **Sequence Pitch → Slew Limiter In** while you write. Play a favourite short riff on those eight steps. Try D, F, G, A and C first so the generated answers fit. Leave at least two gaps. If a note lands on 1, 4 or 7, listen to both voices together and decide whether you want that accent.

1. Make **B** the last note of your riff, in its original place. Start the song with that fragment.
2. Give **D** the same rhythm with a different ending. Give **F** only the notes you could sing in the gaps.
3. Restore **Sequential Switch Out → Slew Limiter In**. If you prefer your written tune every bar, keep the direct cable instead. Listen to how that changes the Theme fill.
4. Clear the order in your copy. Try **Signal → Theme → Hollow → Theme → After**. That's 100 seconds. Stop before it loops.
5. Hum what you remember. If it's the answer, make that the new C. If it's the silence before Theme comes back, give Hollow another four bars. Play it again before adding anything else.

For a different way to get the case moving, try [Ghost Circuit](tutorials.md#tutorial-29-ghost-circuit-a-beat-that-plays-two-voices), where drum hits play both voices, or [Glass Harbour](tutorials.md#tutorial-30-glass-harbour-a-melody-in-the-spaces), where the harmony comes from Nova-6.
