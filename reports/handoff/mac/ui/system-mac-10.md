# Pulls and clicks while another program takes the keys: `93b6799b` against `e7ba34a6` (queue entry 94)

2026-12-27, Apple silicon, macOS 26.6. vulti-blood main `274ccd4a` in renamed scratch copies ("Vulti Blood Pull"), Blood 0.0.23, one copy with each toolkit, a made-up vault. Not committed.

## Outcome

- **YES: move ui-all to `e7ba34a6`.** With another program taking the keys it lost 0 of 120 pulls and 0 of 200 clicks; `93b6799b` lost 39 of 120 and 8 of 200.
- **Every one of those 47 losses had a `windowDidResignKey:` between press and release, and with the old toolkit every pull and click that had one was lost.** With the new one all 40 that had one were kept.
- **`sysprobe check` on `e7ba34a6`: 74 ok, 0 failed, twice.**
- **Pulls were also lost without a resign, with both toolkits. All but one of them are my stand-in's fault, not the toolkit's** (below).
- **One loss is unexplained**: a pull with `e7ba34a6`, no resign, at a load average above 100. It did not come again in the 360 later pulls with that toolkit.

## Counts

"Resign": `windowDidResignKey:` came between press and release. A pull drags a loose file's row onto a folder: 10 slow, 10 flicks, 10 in a burst a round, 4 rounds. Clicks: 100 held for 0.1 s, 100 with press and release together.

**1. Another program really takes the keys.** My helper `taker` shows a small panel that takes the keys for 0.08 to 0.4 s, every 0.15 to 0.9 s. Before a press the app is brought to the front if it has lost them.

| | kept, no resign | kept, resign | lost, resign | lost, no resign |
|---|--:|--:|--:|--:|
| Pulls, old | 81 | 0 | **39** | 0 |
| Pulls, new | 90 | 30 | **0** | 0 |
| Clicks, old | 192 | 0 | **8** | 0 |
| Clicks, new | 190 | 10 | **0** | 0 |

Old, by round: 10, 9, 10 and 10 lost. By kind: 28 of 40 slow, 11 of 40 flicks, 0 of 40 in a burst. The longer the button is held, the likelier. No click with press and release together was lost.

**2. The window is only told so.** The same two notifications sent inside the program at random moments, while a person used the Mac. Nobody's keys were taken, so this tests the toolkit's answer to the message and not macOS.

| | kept, no resign | kept, resign | lost, resign | lost, no resign |
|---|--:|--:|--:|--:|
| Pulls, old | 78 | 0 | **42** | 0 |
| Pulls, new | 77 | 43 | **0** | 0 |
| Clicks, old | 174 | 0 | **26** | 0 |
| Clicks, new | 178 | 22 | **0** | 0 |

**3. Nothing takes the keys**, the app is not in front, events as they come out of the queue. No press had a resign in it.

| | kept | lost, place bent | lost, place right |
|---|--:|--:|--:|
| Pulls, old | 118 | 2 | 0 |
| Pulls, new | 119 | 1 | 0 |
| Clicks, old | 200 | 0 | 0 |
| Clicks, new | 200 | 0 | 0 |

## Lost without a resign

**The stand-in.** My pulls are events the program posts to itself. While a person used the Mac, some came out of the queue with another place in the window than they went in with, by up to about 1,800 points in these rounds. The window had not moved. I take it to be macOS moving windows about, as in Mission Control or a change of desktop; that was not shown. The press then lands on nothing. In groups 1 and 2 the kit puts the place right, and no pull or click was lost without a resign. A real mouse's events do not go this way, so entry 90's losses without a resign may be the same fault; its logs do not say.

**The one not explained** (`unexplained-loss.txt`), in an earlier run stopped after its second round. A flick and the next pull were both judged lost, but at the end only one row was left, so one was merely late. Places right, no resign, the program visibly stalled between press and drag, load average 108. Whether the toolkit, the app or the stand-in dropped it is open.

## Limits

- The press and the drag are the program's own events, not a hand on a mouse or trackpad.
- Group 1 ran while the Mac was idle: each round began only after 120 s without input. In two of the ten somebody came back before the end (`real new taps 1`, `real old pulls 1`); the helper pauses then. The window was in front in this group, so a few keystrokes may have reached the test copy.
- `taker` was stopped at the end of each round, so its own count of takes was not printed. That it worked is seen from the window: 77 to 241 resigns a round.
- The helper takes the keys with a panel that does not activate its program. A program that comes to the front as a whole (`taker ... activate`) was not run.
- `sysprobe check` was run on `e7ba34a6` only.
- Left out: rounds from before the kit logged places and waited for a slow app. Of those, three whole ones: old 29 and 28 of 30, new 30 of 30, no resign in any lost. One round with a help sheet over the window and one that was cut short are out as well.

## Files

`system-mac-10/`: `rounds.txt` (each round's sums, with load), `judged/` (each pull and click), `check-1.txt`, `check-2.txt`, `unexplained-loss.txt`; `kitb.m` (the kit in the program), `taker.m`, `pulls.txt`, `taps.txt`, `round.sh`, `master.sh`, `sum.py`, `build.sh`, `pull-app.diff` (the renaming).

**Left behind:** SCRATCH/e94 (5.2 GB, with both copies and the bundle of entry 97) and the toolkit's working tree DEV/Vulti/blood-fork-wt/ui-system-e7ba. The scratch copy's settings, caches and support folder are deleted; it made no keychain item. macOS keeps an empty settings file `sysprobe.plist`.
