# Pulsar Native 0.2.5 — Song Arranger test sheet

**Allow 10–15 minutes for checks 1–5.** Start with Roadside. It has one section and two embedded recordings, so you can check timing without wiring a patch. Checks 6–8 cover a second song, a blank arrangement and recovery.

Use **Pass**, **Fail** or **Skipped** for each check. Print this sheet or save a working copy of the Markdown file for your notes.

**Date** __________   **Tester** __________   **macOS** __________   **Audio output** __________

## Open a safe copy

1. Save any work in progress. Quit the previous build and open **target/Pulsar Native.app**. Choose **Pulsar Native → About Pulsar Native** and check the version is **0.2.5**. Start with the volume low.
2. Press **⌘O** and open [Roadside.pulsar.json](../../songs/Roadside.pulsar.json) from the project’s **songs** folder. Immediately use **⇧⌘S** to save **Roadside Test.pulsar.json** in a separate folder. Make all changes to this copy.
3. Press **⌘6** and scroll down. Look for **Sample A** (passing-car.wav), **Sample B** (wind.wav) and **Conductor 1–4**. Output 4 on the Conductor should feed **Trig** on Sample A. The two sample outputs should feed Out 1 and Out 2.
4. If you see only the car with an empty Trig socket, **Play** on Sample A will audition it. **Start** alone cannot trigger that patch. Save any edits separately and reopen the project’s **songs/Roadside.pulsar.json** before continuing.
5. Press **⌘8**. Choose **Song** and click **Start**. Listen through the first loop, then stop.

**Expect** one Roadside block, 8 bars at 120 BPM. Modular uses A and the other five banks show Off. Listen for wind and a passing car, then another car about eight seconds in. The bar counter should return to 1 after about 16 seconds. If you see **Local session**, check the file opened before reporting an empty order.

**Result** __________   **Notes** ________________________________________

## Build a three-part arrangement

1. Select **Roadside** in the section list. Click **Duplicate** and rename the copy **Passing cars**. Set it to **4 bars**, enable **Tempo** and set **132 BPM**. Choose **B** for Modular’s **Last Fill**. Turn **Echo** on.
2. Click **+ Song** once. Click the **Roadside** section name, then **+ Song** once more.
3. Change Roadside to **7 bars**. Check both Roadside blocks change and the total drops to **18**. Put it back to **8 bars**.

**Expect** two sections, three blocks and **20 bars**. The two Roadside blocks share one section. Passing cars stays at four bars. The picture shows the intended order. Your title and pedal settings may differ.

![Roadside for eight bars, Passing cars for four and Roadside for eight](song-panel.png)

**Result** __________   **Notes** ________________________________________

## Check playback and Live cues

1. Start in **Song**. Watch the solid playing block move from Roadside to Passing cars after eight bars. The readout should change from **120** to **132 BPM**. Roadside’s **Keep** setting carries the current tempo forward when it returns.
2. While Roadside plays, click the **Passing cars** name. The editor should change immediately and playback should stay on Roadside.
3. Halfway through a bar, click **Cue** beside Passing cars. It should start on the next bar in **Live** and loop after four bars. Cue Roadside and check the same transition.
4. Choose **Song**. The order should restart at the first block on the next bar. Close the Song window and reopen it with **⌘8**. Playback should continue. Stop.

**Listen for** gaps, clicks, double triggers or a late change. Roadside triggers samples, so changing the sequencer fill may be inaudible. Check 6 uses a drum fill.

**Result** __________   **Notes** ________________________________________

## Move, repeat and remove blocks

1. Drag the last Roadside block onto Passing cars. Expect **Roadside / Roadside / Passing cars**.
2. Select the middle block. Click **Remove**. Expect **Roadside / Passing cars**, **12 bars** and both section names still available.
3. Select Passing cars and press **⌘D**. Expect **16 bars**. Use **⌘←** twice to move the selected copy to the front, then **⌘→** twice to return it to the end. Press **⌘Delete** to remove that copy.
4. Start Song playback. Select Roadside and press **Repeat**. Playback should stop when the order changes. Remove the extra occurrence.

**Expect** two blocks totalling **12 bars**, Roadside first. Click a block before testing shortcuts so the name field has no text cursor.

**Result** __________   **Notes** ________________________________________

## Save, reopen and check deletion

1. Select Passing cars. Set Vector-9 to **C** and mute Squelch-03 with **M**. Press **⌘S**. The unsaved dot should disappear. Quit normally, reopen Native and open your test copy with **⌘O**.
2. Check the two blocks and 12 bars. Passing cars should retain 132 BPM, Modular fill B, Echo on, Vector-9 C and the Squelch mute. Check both recordings still play.
3. Select Roadside, click **Repeat**, then **Delete…**. The warning should count two occurrences. **Cancel** should preserve all three blocks. Repeat the deletion and confirm it. Only Passing cars should remain, lasting four bars.
4. Save this shortened version **under another name** with **⇧⌘S**. Reopen it and check that deleted blocks stay gone. Open the original 12-bar test copy in the full studio and compare the order, banks, fill, mute and pedals.

**Expect** Vector-9, Nova-6 and Orbit-1 settings to survive saving. These instruments play only in the full studio. Stop one app before starting playback in the other.

**Result** __________   **Notes** ________________________________________

## Check an existing drum arrangement

Open [Ghost Circuit.pulsar.json](../../songs/Ghost%20Circuit.pulsar.json) in Native. Choose Song and start from the beginning. Press **⌘1** to watch Pulsar-16 alongside **⌘8**. Leave the patterns untouched.

| When | Expected result |
| --- | --- |
| Start | 6 parts, 64 bars, 120 BPM |
| Footsteps, bars 1–8 | Drums B, Squelch muted |
| Circuit, bars 1–15 | Drums A, Squelch unmuted |
| Circuit, bar 16 | Drums switch to fill C for one bar |

**Result** __________   **Notes** ________________________________________

## Start from an empty song

Choose **File → New Song**. Press **⌘8**. Click **+ New Section**, name it **Night drive**, set four bars and click **+ Song**. Choose Song and start. Switch to Pattern, then back to Song. Stop, resize the window and reopen it.

**Expect** one four-bar block. The name should accept the space without starting playback. The empty drum and bass patterns may be silent. Check that every control remains reachable and the section survives closing the window.

**Result** __________   **Notes** ________________________________________

## Optional recovery drill

**Use a disposable copy only.** Save all other work in Native first. Skip this check if you have unsaved work you need to keep.

1. Open the saved 12-bar test copy. Rename Passing cars to **Recovery test**. Leave the edit unsaved, check the dot appears and wait five seconds.
2. Force Quit **Pulsar Native only**. Relaunch it and choose **Recover**. Check that the edited name and order return.
3. Save the recovery under a new name. Reopen the 12-bar test copy. It should still say **Passing cars**.

**Result** __________   **Notes** ________________________________________

## Report a problem

Copy this block for each failure. Include a screenshot of **⌘8** if the readout and the sound disagree.

- **Check number and song** —
- **Mode, section, bar and BPM** —
- **Steps to reproduce** —
- **Expected** —
- **Saw or heard instead** —
- **Happens every time or intermittently** —
- **Still happens after reopening** —
- **Impact** — data loss, crash, wrong playback, confusing control or visual issue

**Overall**   Passed ____   Failed ____   Skipped ____   **Most important fix** ____________________
