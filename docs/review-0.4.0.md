# Pulsar Native 0.4.0 design and code review

Reviewed on 30 December 2026 at `b59fc5c`, covering the hardware panels and recording changes in PR #5.

**Recommendation** — Keep the new visual direction. Fix the three recording issues before the next release, then address timeline navigation and small-window legibility.

## Findings

### 1. High — Replace can leave a note sounding

[Performance.swift, lines 158–162](../app/squelch/Performance.swift#L158-L162)

Replace removes events by time without checking whether a note crosses the start of the pass. A temporary test reproduced the following sequence.

1. Record an Orbit-1 note from step 12 to step 18.
2. Replace steps 16–24 on Orbit-1, moving a control at step 17.
3. Inspect the merged take. The note-on at step 12 remains, but the note-off at step 18 is gone. The note can continue sounding during playback.

**Suggested fix** — Release notes held at the start of the replacement interval and reconcile note pairs at both boundaries. Test Nova-6 and Orbit-1 with notes crossing each boundary and spanning the entire pass.

### 2. High — Song skips confirmation before replacing every lane

[SongPanel.swift, line 128](../app/squelch/SongPanel.swift#L128) · [Launcher.swift, lines 73–76](../app/squelch/Launcher.swift#L73-L76) · [Performance.swift, lines 271–277](../app/squelch/Performance.swift#L271-L277)

With an existing take, Replace selected and no lanes armed, Studio asks for confirmation. Song calls `recordTake()` directly. Recording even one move can erase previous moves on every lane within the pass.

Loading a session clears the armed lanes but retains Replace mode. This can carry the risk into another song.

**Suggested fix** — Route both Record buttons through the same confirmation logic and reset the mode to Add when loading a session. Check that cancelling leaves the take and transport untouched.

### 3. Medium — Old volume automation can override a replacement fade

[Performance.swift, lines 221–225](../app/squelch/Performance.swift#L221-L225) · [Performance.swift, lines 158–162](../app/squelch/Performance.swift#L158-L162)

An armed instrument accepts level and mute moves, but Replace classifies the old moves as Mixer events. The old automation can therefore survive the pass.

A temporary test started with a Nova-6 level of 0.1 at step 18. With only Nova-6 armed, a replacement pass over steps 16–24 set the level to 0.8 at step 17. The merged take still contained the old 0.1 event at step 18, immediately undoing the new setting.

**Suggested fix** — Use the same ownership rule for accepting and replacing moves. Test level and mute changes while checking that unrelated mixer channels remain untouched.

### 4. Medium — Short sections can become difficult to select

[SongPanel.swift, lines 55–59](../app/squelch/SongPanel.swift#L55-L59)

The timeline caps magnification at three times the scale needed to fit the whole arrangement. In a 1,000-bar arrangement, a one-bar section gets at most 2.76 points of width. Selecting, double-clicking or dragging it precisely becomes difficult.

**Suggested fix** — Enforce a minimum clickable width using the existing horizontal scroll view, or add horizontal zoom. Test a one-bar section between long sections at the smallest supported window size.

## Design assessment

The shared instrument colours make it easy to follow a part from Studio through Mixer and Song. The individual panels have distinct personalities while the controls remain familiar across windows.

| Panel | Assessment |
| --- | --- |
| [Studio](native/studio-launcher.png) | The VU meter and miniature instrument fronts give the launcher a clear identity. |
| [Squelch-03](native/squelch-panel.png) | The oversized cutoff knob makes the primary control immediately obvious. |
| [Mixer](native/mixer-panel.png) | Consistent channel strips and clear signal flow make this the strongest improvement. Check small labels at minimum width. |
| [Nova-6](native/nova6-panel.png) and [Vector-9](native/vector9-panel.png) | Cream controls and coloured surfaces distinguish the instruments. Slightly softer textures would help the smaller labels stand out. |
| [Modular](native/modular-panel.png) | Individual module faces make the signal path easier to follow. |
| [Song](native/song-panel.png) | The timeline brings the arrangement and recorded moves together well. The dense lower panel needs a legibility check on smaller displays. |

## Engineering and maintainability

The shared controls in [Deck.swift](../app/squelch/Deck.swift) and [Bakelite.swift](../app/squelch/Bakelite.swift) help keep the panels consistent. The redesign preserves engine timing and keeps recording and playback separate. The updated guide and screenshots make the new workflows easier to learn.

Several panel files approach 900 lines. Extract repeated groups of controls and their layout dimensions as the panels evolve, especially where absolute positioning makes changes difficult to check across windows.

## Verification and limits

Ten existing native suites passed on the local build — `takes`, `passes`, `windows`, `arrangement`, `rack-layout`, `vector`, `nova`, `orbit`, `mixer` and `squelch`.

Temporary checks compiled against the reviewed Swift source confirmed the merged event sequences in findings 1 and 3. Those checks did not measure audio output and were not added to the repository. Findings 2 and 4 come from code inspection. The visual review used rendered panels. Full interactive usability and VoiceOver testing remain outstanding.

## Response — 0.4.1

All four findings were confirmed in the code and fixed on `0.4.1-review-fixes`.

| Finding | Fix | Check |
| --- | --- | --- |
| 1. Hanging notes | A held note is released where the pass starts. A release whose note was wiped goes too. | Nova-6 and Orbit-1 notes crossing the start, the end and the whole pass, in `passes` |
| 2. Missing confirmation | Both Record keys call `pressRecord`. Loading a session goes back to Add. | Refusing leaves the take and transport alone, in `passes` |
| 3. Old volume moves | `TakeRow.belongs(to:)` is the one rule for recording, playing back and replacing. | Level and mute, with other channels untouched, in `passes` |
| 4. Narrow sections | Every part is at least 44 points wide on the timeline. | One bar between 64-bar parts at the smallest window, in `passes` |

Panels now stop shrinking at 85% of their opening size instead of 70%, which keeps 12-point labels above 8 points on screen. The enamel texture and the size of the panel files are unchanged.
