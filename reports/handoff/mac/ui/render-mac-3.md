# Smooth frames on a Mac, third run (`render.md`, section 5c)

2026-12-27, 07:05 to 08:45 +04, the Mac session. Apple M5 Max, macOS 26.6, built-in 120 Hz display. **New:** `0c65b09f`, unedited.
**Before:** `5f311d57` with the Mac's two imports (run 2's "after"). Blood `0.0.23 (#219fa5d2)`. Method, scripts and judge as in run 2; all three programs were run again, in turn.

## The four answers

| Question | Wanted | New | Before, today | Swift, today | Met? |
|---|---|---|---|---|---|
| Compiles as written: macOS, iOS simulator, iPhone SDK | 0 errors | **0 errors, 0 warnings** | 20 errors without the imports (run 2) | - | **Yes** |
| Double arc at the first spinner of a process, window in sight | 0 of 60 | **0 in 119 of 120 launches; 1 film cannot be judged** | 9 of 20 | - | **Yes**, but see below |
| Late frames in `push` | 0 or 1 | **0 / 0 / 0** in `all`, **1 / 1 / 1** alone | 5 / 6 / 5 and 7 / 5 / 6 | 13 / 11 / 12 and 10 / 10 / 11 | **Yes** |
| Pictures a second in `ring` (Instruments) | about 120 | **120 / 120 / 120** | 54 | 120 | **Yes** |

**Still wrong: the double arc stays when the window is wholly covered by another as the spinner begins.**

| First hand-over, one still each | New | Before |
|---|---|---|
| Another window of mine over all of the probe's | **8 of 8 double** | 2 of 8 |
| Another window in front, beside it (probe in sight, not active) | 0 of 8 | 2 of 8 |

- Nobody sees it on the display while the window is covered. A picture of the window alone, as these stills are, shows it; other views of a covered window were not tried.
- 1.2 s later, when the probe draws again, it was gone in 8 of 8.
- Uncovered with nothing else happening (`firstq`, filmed for 5 s): new 0 of 4 double, before 1 of 4, there until the film ended.
- Likely cause, not tested: a covered window gets no refreshes, so the 12 frames with the arc beside are never counted to the end.
- I found it because 8 of 18 stills of the new build were double in the first series (before: 5 of 17 that show an arc). The owner was using the Mac then; in all 8 the probe's window was not active. Whether it was covered was not recorded.

**The film that cannot be judged** is number 33 of the first 60: 153 pictures without any arc and one with a whole ring. The owner was at the Mac about then, and the raw film was overwritten.
So I ran 60 more and kept every film, nobody at the Mac: 0 of 60.

## What the hand-over looks like now

- For a median of 117 ms (at most 144) both arcs show. **They do not quite coincide:** the heads agree within 1.2 degrees, but Blood's tail lags by 5.9 degrees (median; at most 10.2), 1.5 points at this size.
- The arc covers 11 % more area meanwhile, so it is a little longer and thicker. When Blood's goes, the tail jumps forward by that much. Measured, 40 hand-overs; not judged by a person's eye.
- **End of a spinner:** 60 ends filmed, no still arc after any. The text that changes with it is right in the still that shows it.
- 34 steps of run 2's picture probe, new against before: they differ only where a spinner is, or by at most 60 pixels at the edge of a sliding page.

## The ring that macOS turns

- Place, size and colour as Blood drew it: centre within 0.03 pt, radius 14.09 against 14.11 pt, area 2 % smaller. Clockwise from the top, round ends.
- 20 first hand-overs: no jump seen. At the wrap after 30 s it starts again from a dot; a full circle was never shown at the start.
- Right with the track under it and digits in its hole, which changed each second; with a menu over it and gone; after hide and show; at 150 % zoom and back.

## Losses

- **`ring`, window server: 18.4 %, against 12.2 before.** That is the price of 120 pictures in place of 54. Swift takes 19.9, so it is not a loss against Swift.
- **`spin`, window server: 19.8 %, Swift 7.2.** Step 7's cap brings it to 13.1.
- **`push`** costs a little more than before: app 10.9 % (9.8), window server 21.4 % (18.7). Swift: 26.1 and 31.9.
- **Memory:** 362 MB in `ring` and 226 to 230 MB in `spin`, though the app draws about one frame a second. Swift: about 18 MB in both. Not better than before (362 and 218).
- `ring`: the one frame a second takes 32.2 ms to the display by the recorder, not 24.7.
- `resize`: as many late gaps by the program's own times as before (126 / 128 / 119). These are hand-over times, not the display's; Instruments was not run for it.

## CPU in per cent, median of 15 samples

**Do not compare the window server's figures with run 2's.** The two dialogs that covered the windows then are gone, and its share fell for all programs.

| Scene | Program | App | App, run 2 | Window server | Window server, run 2 |
|---|---|---|---|---|---|
| ring | before | 5.0 | 5.4 | 12.2 | 19.6 |
| ring | **new** | **0.1** | - | 18.4 | - |
| ring | Swift | 5.2 | 5.3 | 19.9 | 22.8 |
| type | before | 4.7 | 5.1 | 6.1 | 9.1 |
| type | **new** | 4.9 | - | **5.9** | - |
| type | Swift | 10.8 | 11.0 | 5.8 | 6.6 |
| spin | before | 0.1 | 0.1 | 19.3 | 22.4 |
| spin | **new** | 0.1 | - | 19.8 | - |
| spin | Swift | 0.6 | 0.6 | 7.2 | 8.6 |
| push | before | 9.8 | - | 18.7 | - |
| push | **new** | 10.9 | - | 21.4 | - |
| push | Swift | 26.1 | - | 31.9 | - |

## Step 7: spinners capped at 60

`CAFrameRateRangeMake(30, 60, 60)` for spinners only, in scratch (`cap.diff`), three rounds in turn:

| `spin` | Window server | Pictures shown in 5.2 s |
|---|---|---|
| New | 19.4 % | 624 (120 a second) |
| **New, capped** | **13.1 %** | 393 to 399 (about 76 a second) |
| Swift | 7.0 % | 156 (30 a second) |

A third less, not half: about 165 of the gaps were still 8.3 ms. Why was not looked into. One first hand-over filmed with the cap: no double arc.

## Instruments, three rounds

| Scene | Program | Pictures shown in 5.2 s | Longest gap, ms | Gaps over 8.3 ms | Over 16.7 ms | Hand-over to display, ms |
|---|---|---|---|---|---|---|
| ring | before | 282 / 282 / 283 | 25.0 | 276 / 276 / 275 | 65 / 65 / 65 | 24.7 |
| ring | **new** | 624 / 624 / 624 | 8.3 | 0 / 0 / 0 | 0 / 0 / 0 | macOS moves it |
| ring | Swift | 622 / 623 / 623 | 16.7 | 2 / 1 / 1 | 0 / 0 / 0 | 32.8, from the start of its commit |
| push | before | 524 / 523 / 523 | 200.0 | 14 / 15 / 15 | 6 / 6 / 6 | 24.7 |
| push | **new** | 620 / 620 / 621 | 16.7 | 4 / 4 / 3 | 0 / 0 / 0 | 24.5 |
| push | Swift | 546 / 546 / 550 | 225.0 | 17 / 15 / 11 | 4 / 4 / 4 | 32.8 / 24.5 / 24.5, from the start of its commit |
| spin | before | 623 / 624 / 623 | 16.7 | 1 / 0 / 1 | 0 / 0 / 0 | macOS turns it |
| spin | **new** | 624 / 624 / 624 | 8.3 | 0 / 0 / 0 | 0 / 0 / 0 | macOS turns it |
| spin | Swift | 156 / 156 / 157 | 33.3 | 155 / 155 / 156 | 155 / 155 / 155 | - |

In `push` the pauses of "before" and Swift, with nothing new to show, count as gaps too. About 3 gaps a recording is the method's floor (run 2).

## `ui-frames all` and `swift-frames all`, three runs each, milliseconds

| Scene | Program | Frames | Unchanged | Over 8.3 | Over 16.7 | Judder p99 | Latency median | Latency p99 | Work median |
|---|---|---|---|---|---|---|---|---|---|
| list1000 | before | 659 / 657 / 659 | 0 / 0 / 0 | 2 / 0 / 1 | 0 / 0 / 0 | 0 / 0 / 0 | 24.5 / 24.42 / 24.48 | 32.44 / 24.73 / 32.41 | 0.37 / 0.4 / 0.37 |
| list1000 | new | 660 / 659 / 658 | 0 / 0 / 0 | 0 / 1 / 1 | 0 / 0 / 0 | 0 / 0 / 0 | 24.5 / 24.45 / 24.51 | 24.73 / 32.39 / 32.24 | 0.36 / 0.39 / 0.38 |
| list1000 | Swift | 661 / 660 / 660 | - / - / - | 0 / 0 / 0 | 0 / 0 / 0 | - / - / - | - / - / - | - / - / - | - / - / - |
| list10000 | before | 660 / 660 / 660 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 24.48 / 24.47 / 24.46 | 24.73 / 24.72 / 24.74 | 0.36 / 0.37 / 0.38 |
| list10000 | new | 660 / 660 / 660 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 24.5 / 24.47 / 24.47 | 24.73 / 24.74 / 24.72 | 0.36 / 0.38 / 0.38 |
| list10000 | Swift | 661 / 661 / 661 | - / - / - | 0 / 0 / 0 | 0 / 0 / 0 | - / - / - | - / - / - | - / - / - | - / - / - |
| wheel1000 | before | 660 / 661 / 660 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 24.5 / 24.46 / 24.48 | 24.73 / 24.75 / 24.73 | 0.45 / 0.46 / 0.46 |
| wheel1000 | new | 661 / 661 / 661 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 24.5 / 24.5 / 24.47 | 24.73 / 24.73 / 24.72 | 0.46 / 0.45 / 0.47 |
| push | before | 656 / 657 / 657 | 120 / 121 / 121 | 5 / 6 / 5 | 0 / 0 / 0 | 8.33 / 8.33 / 8.33 | 24.44 / 24.45 / 24.41 | 32.67 / 32.74 / 32.72 | 0.43 / 0.42 / 0.45 |
| push | new | 660 / 660 / 660 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 24.44 / 24.43 / 24.41 | 24.73 / 24.69 / 24.69 | 0.42 / 0.43 / 0.45 |
| push | Swift | 647 / 649 / 649 | - / - / - | 13 / 11 / 12 | 1 / 1 / 1 | - / - / - | - / - / - | - / - / - | - / - / - |
| ring | before | 661 / 661 / 661 | 361 / 363 / 363 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 24.73 / 24.73 / 24.73 | 24.92 / 24.84 / 24.83 | 0.03 / 0.03 / 0.03 |
| ring | new | 18 / 19 / 18 | 0 / 0 / 0 | 0 / 1 / 0 | 0 / 1 / 0 | 0 / 16.67 / 0 | 32.25 / 32.24 / 32.2 | 32.49 / 32.55 / 32.42 | 0.88 / 0.88 / 0.89 |
| ring | Swift | 660 / 660 / 660 | - / - / - | 0 / 0 / 0 | 0 / 0 / 0 | - / - / - | - / - / - | - / - / - | - / - / - |
| type | before | 660 / 660 / 661 | 577 / 577 / 578 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 24.24 / 24.25 / 24.27 | 24.5 / 24.5 / 24.61 | 0.14 / 0.14 / 0.14 |
| type | new | 660 / 661 / 660 | 546 / 546 / 546 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 24.31 / 24.28 / 24.3 | 24.76 / 24.61 / 24.62 | 0.14 / 0.14 / 0.14 |
| type | Swift | 661 / 661 / 661 | - / - / - | 0 / 0 / 0 | 0 / 0 / 0 | - / - / - | - / - / - | - / - / - | - / - / - |
| resize | before | 659 / 660 / 658 | 0 / 0 / 0 | 127 / 102 / 135 | 0 / 0 / 1 | - / - / - | - / - / - | - / - / - | 2.31 / 2.24 / 2.4 |
| resize | new | 660 / 660 / 660 | 0 / 0 / 0 | 126 / 128 / 119 | 2 / 0 / 0 | - / - / - | - / - / - | - / - / - | 2.36 / 2.36 / 2.39 |
| resize | Swift | 661 / 661 / 661 | - / - / - | 0 / 0 / 0 | 0 / 0 / 0 | - / - / - | - / - / - | - / - / - | - / - / - |
| busy | before | 634 / 636 / 635 | 350 / 350 / 351 | 2 / 3 / 2 | 2 / 2 / 1 | 0 / 15.91 / 15.93 | 24.73 / 24.72 / 24.73 | 24.92 / 33.13 / 32.76 | 0.03 / 0.03 / 0.03 |
| busy | new | 18 / 18 / 18 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 24.76 / 24.77 / 24.75 | 24.82 / 24.83 / 24.83 | 0.07 / 0.07 / 0.06 |
| busy | Swift | 630 / 630 / 630 | - / - / - | 6 / 6 / 6 | 5 / 5 / 5 | - / - / - | - / - / - | - / - / - | - / - / - |
| spin | before | 6 / 7 / 7 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 21.82 / 20.45 / 23.91 | 23.89 / 22.48 / 24.14 | 0.41 / 0.38 / 0.38 |
| spin | new | 18 / 19 / 19 | 0 / 0 / 0 | 1 / 1 / 0 | 0 / 1 / 0 | 8.33 / 16.67 / 0 | 32.27 / 32.18 / 24.8 | 32.79 / 32.59 / 24.84 | 0.68 / 0.84 / 0.06 |
| spin | Swift | 661 / 661 / 661 | - / - / - | 0 / 0 / 0 | 0 / 0 / 0 | - / - / - | - / - / - | - / - / - | - / - / - |
| solid | before | 660 / 660 / 661 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 24.36 / 24.34 / 24.36 | 24.69 / 24.66 / 24.68 | 0.5 / 0.5 / 0.48 |
| solid | new | 660 / 660 / 660 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 24.36 / 24.35 / 24.34 | 24.65 / 24.67 / 24.67 | 0.49 / 0.5 / 0.51 |
| solid | Swift | 661 / 661 / 661 | - / - / - | 0 / 0 / 0 | 0 / 0 / 0 | - / - / - | - / - / - | - / - / - | - / - / - |
| glass | before | 660 / 660 / 660 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 24.36 / 24.33 / 24.33 | 24.67 / 24.66 / 24.68 | 0.49 / 0.51 / 0.51 |
| glass | new | 660 / 660 / 660 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 0 / 0 / 0 | 24.34 / 24.34 / 24.34 | 24.64 / 24.69 / 24.68 | 0.52 / 0.51 / 0.5 |
| glass | Swift | 659 / 659 / 659 | - / - / - | 1 / 1 / 1 | 0 / 0 / 0 | - / - / - | - / - / - | - / - / - | - / - / - |

`push` alone, three runs each:

| Scene | Program | Frames | Unchanged | Over 8.3 | Over 16.7 | Judder p99 | Latency median | Latency p99 | Work median |
|---|---|---|---|---|---|---|---|---|---|
| push | before | 653 / 656 / 655 | 117 / 119 / 119 | 7 / 5 / 6 | 0 / 0 / 0 | 8.33 / 8.33 / 8.33 | 24.43 / 24.44 / 24.39 | 32.75 / 32.72 / 32.72 | 0.45 / 0.43 / 0.47 |
| push | new | 660 / 660 / 660 | 0 / 0 / 0 | 1 / 1 / 1 | 0 / 0 / 0 | 0 / 0 / 0 | 24.42 / 24.43 / 24.4 | 32.42 / 32.39 / 32.38 | 0.44 / 0.43 / 0.45 |
| push | Swift | 650 / 651 / 649 | - / - / - | 10 / 10 / 11 | 0 / 1 / 2 | - / - / - | - / - / - | - / - / - | - / - / - |

- Swift reports no latency, judder or work of its own. Run 2's table is in `render-mac-2.md`; its "after" is this one's "before".
- `ring`, `busy` and `spin`, new: macOS moves the arc, so the recorder sees about one frame a second, plus those of the hand-over.

## Compile and tests

`clang -Wall -Wextra -Werror` on `shell_mac.m` (macOS) and `metal_mac.m` (macOS; iOS simulator and iPhone SDK, targets 17.4 and 18.0): no output, nothing mended. `blood build` works as written.
`ios/BloodViewController.m` was not tried: it needs an app's generated `BloodApp.h`.
Tests: 43 of 43 (display link, smoke, shell, system host), 130 of 130 (app, secret, window host, pacing, frames, blur region), 7 of 7 (same frame, spins).

## State of the Mac

- Mains power, battery 80 %, screen unlocked, no thermal warning. One-minute load under 4 at the start of each run.
- **The two dialogs are gone:** no window lay over the probes when checked at 07:07, and none but my own in the covered test.
- The owner used the Mac during part of the first films and stills. Nobody touched it during the frame, CPU and Instruments series before step 7; not recorded for step 7.
- An App Store window was open at the end. I did not open it.
- No permission question appeared that I know of; I watched the window list, not the screen.

## Runs beyond 5c's list

60 more first launches (one film could not be judged); first launches of "before" (to show that the fault still appears today); the covered and beside tests; "before" and Swift again (the dialogs were gone); memory of `ring` and `spin`.

## Not run

- `push` with `UI_HOLD_AWAKE_S` at `1e9`: only asked for if it was still late.
- The ring's first hand-over in a covered window: the same fault may be there.
- A display with another scale (none attached), `ui-smoke` and the checklist by hand, the real apps, typing 300 letters again.

Files: `render-mac-3/` (results, scripts, `probes/`). SCRATCH and DEV stand for local paths. A new detached worktree, `render-3`, is left in DEV/blood-fork-wt, unedited.
