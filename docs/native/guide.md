# Pulsar Native tutorials

For **Pulsar Native 0.2.2** on Mac. Start with a beat and a bass line, then use them to play a second synth and trigger a recording. Each lesson tells you what to listen for. You can also go straight to [playing a sample](#play-a-recording).

Open this guide from **Help → Pulsar Native Tutorials**. Keep it beside the instrument you’re playing. Click back into a Pulsar window before using keyboard shortcuts.

## Find your way around

| Press | Window | What you can do |
| --- | --- | --- |
| ⌘0 | Studio | Set the pace and balance the whole session |
| ⌘1 | Pulsar-16 | Write a drum pattern |
| ⌘3 | Squelch-03 | Play and edit a bass line |
| ⌘6 | Modular | Connect signals and play samples |
| Space | Any of the four | Start or stop everything together |

![Studio launcher with the shared transport, tempo, swing, master level and three instrument buttons](studio-launcher.png)

**Before changing anything**, remember that Native saves your edits locally. The drum and bass lessons use spare banks. Check yours first. Modular has one current patch. Take a screenshot of its wiring before replacing it if you want to rebuild it later. Loading another recording into a sample slot replaces the app’s copy. Your original file stays where it was.

**Coming from Pulsar Studio?** Click an instrument name in Studio to bring its window forward. Closing a window leaves the instrument playing. Use its **Mute** button to silence it. The Studio **Master** knob controls the whole mix. Song files, arrangement, the full mixer and export are still in Pulsar Studio.

## Start a groove and hear swing

1. Press **⌘0**. Drag **Master** down to a comfortable starting level. Drag knobs vertically and double-click a knob to restore its starting value.
2. Check the three **Mute** buttons. A coral button means muted. Leave Modular muted and unmute drums and bass.
3. On a fresh install both instruments have a pattern in **A**. Click **Start**. The strip under the title counts the 16 steps. If you have already edited A, use the next two lessons to build your own patterns.
4. Drag **Tempo** to **120**. Press **⌘3** and check the BPM display. Change it there and look back at Studio. Both windows control the same clock.
5. Move **Swing** from zero to about **30%**. Listen for pairs of short and long gaps. If your pattern plays only on odd-numbered steps, add a closed hat on step **04** in the next lesson to hear the delay clearly.

Close the bass window while the groove plays. You should still hear the bass. Press **⌘3** to bring it back, then **Space** to stop.

## Build a beat on Pulsar-16

![Pulsar-16 showing the sixteen columns, voice rows and large Step Input keys](pulsar16-panel.png)

1. Stop playback and press **⌘1**. Pick an unused bank, for example **B**. Set **Length** to **16**. Start with an empty grid. **Clear** erases the selected pattern after confirmation.
2. Click **BD Bass drum** to hear it. Click the large **Step Input** keys **01**, **05**, **09** and **13**. Those four cells light up in the BD row.
3. Add the remaining hits below by clicking cells in the grid. Each click switches a cell on or off.

| Row | Steps to light | Listen for |
| --- | --- | --- |
| BD Bass drum | 01, 05, 09, 13 | Four steady beats |
| SD Snare | 05, 13 | The second and fourth beats |
| CH Closed hat | 03, 04, 07, 11, 12, 15 | Two quick pairs between kicks |
| AC Accent | 01, 09 | Extra weight on the first and third beats |

Press **Space**. Take out hats **04** and **12**, then put them back. The extra hats make the swing easier to hear. The accent row affects every voice playing on that step. It makes no sound by itself.

**Try a variation.** Stop, click **Copy**, choose another unused bank and click **Paste**. Add **CP Clap** on **13**. Start playback and switch between the two patterns. The new pattern comes in at the next bar. The letter beside the instrument in Studio shows which bank is playing and an arrow marks a queued change.

## Write a Squelch bass line

![Squelch-03 with the piano, articulation buttons, length, banks and numbered steps](squelch-panel.png)

1. Stop and press **⌘3**. Choose an empty bass bank. Drum and bass banks are independent. **⌥1–8** picks A–H for whichever of these two windows is in front.
2. Set **Length** to **08** with the minus button. Select step **01**. Use the piano to enter **C**, **C**, **G**, **C**, **D♯**, **F**, **G**, **C**. Use the leftmost C for the low note. Each piano click plays a preview while stopped and advances one step.
3. Click numbered step **04**, then **Rest**. Do the same on **07**. A dash marks each gap. Use the left and right arrows to move without writing notes.
4. Select step **01** and click **Accent**. On **05** click **Slide** to glide into F. On **08** click **Oct +** to lift the last C.
5. Start the groove. Choose **Saw**, then **Square**. Sweep **Cutoff** slowly and raise **Resonance** a little. Listen for the bright edge moving through the sound. Turn **Accent** up to bring out the first note.

**Want the original demo?** Select a spare bass bank and choose **Pattern → Load Tutorial 3 into Squelch**. This replaces that bank with the 16-step line from the original studio guide.

## Make seven steps move against sixteen

Use the beat and eight-step bass line from the previous lessons. Set Swing to zero for this experiment.

1. Stop, check that Pulsar-16 has **Length 16**, then change Squelch to **Length 07**.
2. Press **Space**. Listen to the accented C against the bass drum. The C moves to a different part of the beat each time the bass pattern starts again.
3. Watch the two playheads. At **120 BPM**, both return to step one together after **112 steps**, or **seven bars**. That takes **14 seconds**.
4. Return the bass to **08**. Its first note now lands twice in every drum bar.

## Patch a second voice

![Modular starter rack with the six coloured Follow SQ leads between the five panels](modular-panel.png)

Press **⌘6**. If you want to keep your current wiring, photograph it first. **Follow SQ** and **Drone** replace all leads. **Clear** removes all leads. These controls leave the knobs alone.

1. Choose **Follow SQ**, click **Unmute** if shown and start playback with a sounding Squelch pattern.
2. In Studio, mute Squelch. You should still hear the Modular voice following the bass notes. The mute silences the bass audio while its pitch and gate still reach **Studio CV**.
3. Click **Studio CV → Sine**, then **Filter → CV**. Listen for a repeating sweep. Turn **LFO Rate** to change its speed. Click the connected **CV** input to remove just that lead.
4. Hover over a socket to trace the signal. Drag a plug from one input to another to move it. Press **Esc** to cancel. For keyboard patching, open **Patch**, choose an input and then its source.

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

## Play a recording

**Try this first.** [Save the passing car recording](../audio/passing-car.wav) to Downloads, or use your own audio file. If the link opens a player, use its download control or save the link from the browser’s shortcut menu.

1. Press **⌘6** and choose **Modules → Sample A**. The panel appears at the end of the rack. Scroll down to find it. If it’s already in the rack, use that panel.
2. Click **Load** and select the file. Wait for its name and duration. Native accepts files up to **128 MiB** and keeps the first **15 minutes** as mono audio.
3. Click **Out 2** on Sample A. This replaces the lead at Output’s second input. Raise the **Out 2** knob, check **Master** in Studio and unmute Modular.
4. Click **Play** on Sample A. It starts the shared transport if necessary. **Cut** stops the recording while the beat carries on. If the synth masks the recording, turn down **Out 1** for now.
5. Switch **Loop** on and press **Play**. Listen for the car coming round again. Switch Loop off and click **Cut** before the next experiment.

**Make the drums play the sample.** Start the four-kick beat. Click **Studio CV → Kick**, scroll to **Sample A** and click **Trig**. Each kick restarts the recording. If you only hear the beginning, unplug **Trig** and press **Play** again. That lets the whole recording play.

Sample B works the same way. To hear both together, connect one player’s **Out** to **Out 1** and the other to **Out 2**. Clicking **Out 2** on both players in succession replaces the first connection.

## Give Modular its own melody

1. Choose **Follow SQ** to restore the six leads from the earlier patch. This disconnects any sample leads. Raise **Out 1** again. Mute Squelch in Studio so you can hear the new melody clearly.
2. Add **Sequence** from **Modules**. Connect its **Pitch** to **VCO A → Pitch** and its **Gate** to **Env + VCA → Gate**. These replace the two leads from Squelch.
3. In Sequence, choose **Bank A**. Click one of the eight step keys, then choose a note or **Rest** in the menu beside the bank. Try alternating **C2** and **G2**. Press Space if stopped.
4. Add **Conductor 1–4**. Connect its output **1** to **Sequence → Clock**. Select channel **1**, choose **Gate** and compare **×1** with **×2**. The melody doubles its pace while the drums stay steady. Use **•••** to cycle through the other settings.
5. Add **Scope**. Connect **VCO A → Saw** to **Scope → In** and select **10 ms**. The saw still feeds the filter. One output can feed several inputs.

**Arrange the rack.** Use the **5 across** menu at the bottom to choose between three and eight panels per row. Drag a coloured heading onto another panel to swap them. The leads follow. To put away an added panel, unplug all its leads and click its minus button.

## Find a missing sound

| What happens | What to check |
| --- | --- |
| Nothing plays | Bring Studio forward with **⌘0**. Check Start, Master and the coral mute buttons. If you see **Retry audio**, check the Mac’s audio output and click Retry audio. |
| The clock runs but a pattern is silent | Check the selected bank for notes or lit cells. A bank change during playback waits for the next bar. |
| A lead is visible but the case is silent | Trace backwards from Out 1 or Out 2. A VCA needs both audio and a control signal at CV. Check that Modular is unmuted. |
| A recording plays only its first instant | Unplug Trig and click Play. A repeated gate restarts the sample each time. |
| A module is missing from the menu | Look further down or across the rack. The menu lists panels you can still add. |
| A studio signal stays silent | Orbit, Nova, Vector and arrangement inputs are reserved for future native windows. |
| Space scrolls the guide | Click a Pulsar window first. |
