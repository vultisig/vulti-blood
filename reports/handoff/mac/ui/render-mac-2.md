# Smooth frames on a Mac, second run (`render.md`, section 5b)

2026-12-27, 02:20 to 04:32 +04, the Mac session. Apple M5 Max, macOS 26.6 (25G72), built-in 120 Hz display. Before: `e6f49289`.
After: `5f311d57` with one mend (below). Blood: `blood 0.0.23 (#219fa5d2, store vintage #ce5d0f30)`. Same method, scripts and judge as the first run.

## Outcome

**1. A stale picture was seen, in "after" only: a double arc at the spinner's hand-over to macOS.** The first time a new process shows a spinner,
Blood's last drawn arc sometimes stays on screen, still, under the arc macOS turns. It looks like a closed ring that does not move, until the next
frame is drawn (in the probe: the rest of the 1.2 s step).

| Hand-over | After | After, never holding a frame back (`if (false &&`) |
|---|---|---|
| First in a process | **8 of 32 launches** (films 1 of 4 and 2 of 14; stills 5 of 14, judged by eye) | 6 of 13 (films 2 of 3 and 4 of 10) |
| Later in the same process | 0 of 60 | 0 of 40 |

So holding frames back does not cause it. From reading only, not tested: an earlier frame queued with `presentDrawable` may reach the display after
the frame that is presented with the window's transaction, and nothing draws afterwards.

**2. No frame wrongly held back was found.** 34 pictures of one probe were compared pixel by pixel, after against never holding back and after against before.
They differ only where the spinner is.

**3. The three forecasts:** two are met. The third is missed by a little, though Blood no longer loses to Swift there.

**4. One new loss:** `push` now has 4, 6 and 6 late frames in 5.5 s, where it had none.

**5. "After" does not compile on macOS as written.** Two imports mend it.

| Forecast | First run | Forecast | Before | After | Swift | Verdict |
|---|---|---|---|---|---|---|
| Hand-over to display | 32.1 ms | 24.4 ms | 32.0 to 32.3 ms in most runs, 24.7 to 24.9 in 6 of 30 | **24.3 to 24.9 ms in every run that has times** | 24.5 ms in 4 of the 6 scenes worked out | **Closed** |
| Window server in `type` | 40 % | 7 to 10 % | 35.6 % | **9.1 %** | 6.6 % | **Closed**; Swift is still a little lower |
| `ring`, the app's CPU | 9.2 % | 4 to 5 % | 8.3 % | **5.4 %** | 5.3 % | **Not closed**, missed by 0.4 points; level with Swift |
| `ring`, window server | 39 % | 17 % | 36.1 % | **19.6 %** | 22.8 % | **Not closed**, missed by 2.6 points; lower than Swift |

- The two latencies start at different points: Blood's at hand-over, Swift's at the start of its commit (Instruments).
- In `ring` Blood now shows about 60 pictures a second and Swift 120 (Instruments). Half of Blood's frames equal the one before and are held back. That is part of the saving.
- Two system dialogs lay over both windows throughout. They cover about 22 % of Blood's window and 12 % of Swift's, which bears most on the window server's figures.

## The late frames in `push`

| | Before | After | After, never holding back | Swift |
|---|---|---|---|---|
| Late frames, by each program's own times | 0 / 0 / 0 | **4 / 6 / 6** | 1 / 0 / 0 | 10 / 6 / 10 |

A frame-by-frame list of one more run (`push-late.txt`, 7 late) shows the pattern: after a pause in which frames were held back, the first frame is on time and the
second comes 16.7 ms later, not 8.3. It then takes about 33 ms to the display instead of 24. So the let-pass tick, or starting again after a pause, does show as a late frame.
Swift's times here are its main thread's, not the display's. Instruments cannot settle this scene for "after": it counts the held-back pauses as gaps too.

The lists: `list1000` 0 / 1 / 1 late (before 1 / 0 / 1), `list10000` and `wheel1000` none.

## Scene `spin`

| | Before | After | Swift |
|---|---|---|---|
| App CPU | 8.0 % | **0.1 %** | 0.6 % |
| Window server | 35.1 % | 22.4 % | **8.6 %** |
| Frames drawn by the app in 5.5 s | 661 | 6 | not comparable |
| Pictures on the display | 120 a second | 120 a second, by macOS | 30 a second |
| Memory ten seconds in | 225.7 MB | **218.5 MB** | 17.6 MB |

- **Memory is not at rest** in this scene: 218.5 MB is neither the 49 MB wanted nor 355. About 177 MB of it is unmapped graphics memory. My own probe with a spinner and no messages at
  all held 41.0 to 41.4 MB. The scene redraws once a second, which may be what keeps the memory; the two programs differ in other ways too, so this is not proven.
- **Place, size, colour, direction:** same centre (within 0.1 pt), radius 14.1 pt, same colour, clockwise, same speed. The coloured area is about 6 % smaller (1,051 against 1,118 pixels): the edge is drawn slightly differently.
- **Hand-over:** apart from the double arc above, no gap and no jump: at most 2.7 degrees off an even turn in the first 0.15 s (before: 7.7).
- It is right after hide and show, after zoom to 150 % and back, with a menu over it and gone, and when covered. While a page slid in, no whole ring was seen.

## Typing 300 letters at once (milliseconds, five runs)

| | Plain field | Secret field |
|---|---|---|
| After | 45 / 50 / 138 / 48 / 47 | 172 / 179 / 53 / 188 / 197 |
| Before | 47 / 43 / 49 / 1108 / 44 | 2142 / 1500 / 1988 / 1890 / 2151 |
| Swift | 218 / 219 / 221 / 212 / 218 | 161 / 157 / 157 / 157 / 145 |
| After, `--at-once` | 2515 to 2529 | 2509 to 2517 |
| Before, `--at-once` | 2515 to 2538 | 2507 to 2512 |

"After" is within the 0.3 s wanted in both fields. "Before" drew nearly a frame per letter in the secret field. Without pacing the fault remains in both: a frame per letter, 2.5 s.
Measured with a small probe of mine (`probes/typep/`), the letters posted the same way to both programs.

## Everything measured

### `ui-frames all` and `swift-frames all`, three runs each, milliseconds

| Scene | Program | Frames (median) | Unchanged | Late gaps, over 8.3 ms | Judder p99 | Latency median | Latency p99 | Work median |
|---|---|---|---|---|---|---|---|---|
| list1000 | before | 660 | - | 1 / 0 / 1 | 0.0 / 0.0 / 0.0 | 32.0 / 24.9 / 32.1 | 32.4 / 24.9 / 32.4 | 0.90 / 0.09 / 0.90 |
| list1000 | after | 659 | 0 / 0 / 0 | 0 / 1 / 1 | 0.0 / 0.0 / 0.0 | 24.8 / 24.5 / 24.4 | 24.9 / 32.3 / 32.3 | 0.12 / 0.36 / 0.39 |
| list1000 | Swift | 661 | - | 0 / 0 / 0 | - | - | - | - |
| list10000 | before | 661 | - | 0 / 0 / 0 | 0.0 / 0.0 / 0.0 | 32.2 / 32.2 / 32.1 | 32.4 / 32.4 / 32.4 | 0.99 / 0.98 / 1.00 |
| list10000 | after | 660 | 0 / 0 / 0 | 0 / 0 / 0 | 0.0 / 0.0 / 0.0 | 24.8 / 24.6 / 24.4 | 24.9 / 24.9 / 24.7 | 0.11 / 0.26 / 0.41 |
| list10000 | Swift | 661 | - | 0 / 0 / 0 | - | - | - | - |
| wheel1000 | before | 661 | - | 0 / 0 / 0 | 0.0 / 0.0 / 0.0 | 32.2 / 32.2 / 32.2 | 32.3 / 32.4 / 32.4 | 1.12 / 1.07 / 1.09 |
| wheel1000 | after | 660 | 0 / 0 / 0 | 0 / 0 / 0 | 0.0 / 0.0 / 0.0 | 24.9 / 24.5 / 24.4 | 24.9 / 24.9 / 24.9 | 0.11 / 0.47 / 0.48 |
| push | before | 661 | - | 0 / 0 / 0 | 0.0 / 0.0 / 0.0 | 32.2 / 32.3 / 32.2 | 32.3 / 32.4 / 32.4 | 1.01 / 0.99 / 0.97 |
| push | after | 658 | 120 / 121 / 120 | 4 / 6 / 6 | 8.3 / 8.3 / 8.3 | 24.8 / 24.8 / 24.7 | 33.1 / 33.1 / 33.0 | 0.11 / 0.16 / 0.18 |
| push | Swift | 650 | - | 10 / 6 / 10 | - | - | - | - |
| ring | before | 661 | - | 0 / 0 / 0 | 0.0 / 0.0 / 0.0 | 24.7 / 32.2 / 24.7 | 24.8 / 32.5 / 24.8 | 0.15 / 0.97 / 0.16 |
| ring | after | 659 | 358 / 360 / 360 | 2 / 0 / 1 | 0.0 / 0.0 / 0.0 | 24.7 / 24.7 / 24.8 | 24.9 / 24.9 / 24.8 | 0.03 / 0.03 / 0.03 |
| ring | Swift | 660 | - | 0 / 0 / 0 | - | - | - | - |
| type | before | 661 | - | 0 / 0 / 1 | 0.0 / 0.0 / 0.0 | 32.2 / 32.2 / 32.1 | 32.3 / 32.3 / 32.5 | 1.00 / 0.99 / 0.90 |
| type | after | 661 | 578 / 578 / 577 | 0 / 0 / 0 | 0.0 / 0.0 / 0.0 | 24.5 / 24.5 / 24.6 | 24.8 / 24.8 / 24.7 | 0.12 / 0.11 / 0.06 |
| type | Swift | 661 | - | 1 / 0 / 0 | - | - | - | - |
| resize | before | 661 | - | no times | no times | no times | no times | 5.09 / 0.80 / 2.34 |
| resize | after | 660 | 0 / 0 / 0 | 157 / 125 / 61 | - | - | - | 2.42 / 2.21 / 1.50 |
| resize | Swift | 661 | - | 0 / 0 / 0 | - | - | - | - |
| busy | before | 636 | - | 6 / 6 / 7 | 41.7 / 41.7 / 41.7 | 32.2 / 32.2 / 32.2 | 32.4 / 32.4 / 32.4 | 0.99 / 0.99 / 0.98 |
| busy | after | 632 | 345 / 348 / 352 | 3 / 3 / 2 | 8.3 / 0.0 / 0.0 | 24.9 / 24.8 / 24.8 | 32.9 / 32.9 / 24.9 | 0.02 / 0.03 / 0.03 |
| busy | Swift | 630 | - | 5 / 5 / 5 | - | - | - | - |
| spin | before | 661 | - | 0 / 0 / 0 | 0.0 / 0.0 / 0.0 | 32.2 / 24.7 / 24.8 | 32.4 / 24.9 / 24.8 | 0.99 / 0.13 / 0.10 |
| spin | after | 6 | 0 / 0 / 0 | 0 / 0 / 0 | 0.0 / 0.0 / 0.0 | 24.3 / 24.4 / 24.7 | 24.4 / 24.7 / 24.9 | 0.16 / 0.32 / 0.15 |
| spin | Swift | 661 | - | 0 / 0 / 0 | - | - | - | - |
| solid | before | 661 | - | 0 / 0 / 0 | 0.0 / 0.0 / 0.0 | 32.0 / 32.1 / 32.0 | 32.2 / 32.4 / 32.2 | 1.14 / 1.08 / 1.14 |
| solid | after | 660 | 0 / 0 / 0 | 0 / 0 / 0 | 0.0 / 0.0 / 0.0 | 24.8 / 24.7 / 24.6 | 24.9 / 24.9 / 24.7 | 0.15 / 0.19 / 0.24 |
| solid | Swift | 661 | - | 0 / 0 / 0 | - | - | - | - |
| glass | before | 661 | - | 0 / 0 / 0 | 0.0 / 0.0 / 0.0 | 32.0 / 32.1 / 24.7 | 32.2 / 32.4 / 24.8 | 1.12 / 1.09 / 0.19 |
| glass | after | 661 | 0 / 0 / 0 | 0 / 0 / 0 | 0.0 / 0.0 / 0.0 | 24.3 / 24.4 / 24.6 | 24.6 / 24.9 / 24.9 | 0.53 / 0.48 / 0.22 |
| glass | Swift | 660 | - | 0 / 1 / 0 | - | - | - | - |

- `spin` for "before" is that commit with the scene copied in from "after". Round 1 of "before" was run again, because a film of mine overlapped it (`before-1again.txt`, `before-spin-1again.txt`; the first ones are kept in the files).
- `resize`, before: no frame has a display time ("lost"). After: times exist but are those of the hand-over, so its late gaps are not the display's. Use Instruments below.
- `busy`: judder p99 fell from 41.7 to 8.3 / 0 / 0, but "after" has only 2 to 6 intervals to judge by.
- `ring` and `type`, after: hardly any intervals either, because frames held back break the series.
- Swift reports no latency or judder of its own. All measures, run by run: `table.md`.

### Instruments: the display's own list of pictures, three rounds

| Scene | Program | Pictures shown | Longest gap, ms | Gaps over 8.3 ms | Gaps over 16.7 ms | Hand-over to display, ms |
|---|---|---|---|---|---|---|
| list1000 | before | 621 / 621 / 621 | 16.7 / 16.7 / 16.7 | 3 / 3 / 3 | 0 / 0 / 0 | 31.9 / 32.1 / 32.1 |
| list1000 | after | 618 / 621 / 621 | 16.7 / 16.7 / 16.7 | 6 / 3 / 3 | 0 / 0 / 0 | 24.6 / 24.6 / 24.6 |
| list1000 | Swift | 620 / 621 / 619 | 16.7 / 16.7 / 16.7 | 4 / 3 / 5 | 0 / 0 / 0 | - |
| list10000 | before | 621 / 621 / 622 | 16.7 / 16.7 / 16.7 | 3 / 3 / 2 | 0 / 0 / 0 | 32.1 / 32.2 / 32.1 |
| list10000 | after | 621 / 621 / 621 | 16.7 / 16.7 / 16.7 | 3 / 3 / 3 | 0 / 0 / 0 | 24.5 / 24.5 / 24.5 |
| list10000 | Swift | 619 / 620 / 619 | 16.7 / 16.7 / 16.7 | 5 / 4 / 5 | 0 / 0 / 0 | - |
| wheel1000 | before | 621 / 621 / 621 | 16.7 / 16.7 / 16.7 | 3 / 3 / 3 | 0 / 0 / 0 | 32.1 / 32.1 / 32.1 |
| wheel1000 | after | 620 / 621 / 621 | 16.7 / 16.7 / 16.7 | 4 / 3 / 3 | 0 / 0 / 0 | 24.5 / 24.6 / 24.6 |
| push | before | 620 / 621 / 621 | 16.7 / 16.7 / 16.7 | 4 / 3 / 3 | 0 / 0 / 0 | 32.1 / 32.1 / 32.1 |
| push | after | 523 / 583 / 524 | 200.0 / 50.0 / 200.0 | 15 / 12 / 16 | 6 / 7 / 7 | 24.6 / 24.6 / 24.6 |
| push | Swift | 558 / 553 / 549 | 216.7 / 216.7 / 216.7 | 16 / 11 / 14 | 8 / 4 / 4 | - |
| ring | before | 622 / 620 / 621 | 16.7 / 16.7 / 16.7 | 2 / 4 / 3 | 0 / 0 / 0 | 32.1 / 32.1 / 32.2 |
| ring | after | 287 / 290 / 293 | 25.0 / 41.7 / 25.0 | 272 / 266 / 267 | 64 / 64 / 64 | 24.6 / 24.7 / 24.6 |
| ring | Swift | 624 / 622 / 623 | 8.3 / 16.7 / 16.7 | 0 / 2 / 1 | 0 / 0 / 0 | - |
| type | before | 622 / 621 / 621 | 16.7 / 16.7 / 16.7 | 2 / 3 / 3 | 0 / 0 / 0 | 32.1 / 32.1 / 32.1 |
| type | after | 86 / 99 / 244 | 66.7 / 70.8 / 66.7 | 85 / 86 / 172 | 77 / 85 / 71 | 24.3 / 24.3 / 24.2 |
| type | Swift | 78 / 89 / 90 | 75.0 / 75.0 / 75.0 | 77 / 76 / 78 | 77 / 76 / 76 | - |
| resize | before | 622 / 622 / 621 | 16.7 / 16.7 / 16.7 | 2 / 2 / 3 | 0 / 0 / 0 | 23.6 / 23.6 / 23.6 |
| resize | after | 622 / 622 / 617 | 16.7 / 16.7 / 16.7 | 2 / 2 / 7 | 0 / 0 / 0 | 23.5 / 23.6 / 23.6 |
| resize | Swift | 609 / 621 / 608 | 16.7 / 16.7 / 16.7 | 15 / 3 / 16 | 0 / 0 / 0 | - |
| busy | before | 610 / 601 / 598 | 50.0 / 50.0 / 50.0 | 6 / 8 / 8 | 3 / 6 / 5 | 32.2 / 32.2 / 32.1 |
| busy | after | 281 / 283 / 280 | 75.0 / 66.7 / 66.7 | 256 / 259 / 258 | 64 / 62 / 67 | 24.6 / 24.7 / 24.7 |
| busy | Swift | 586 / 586 / 588 | 58.3 / 58.3 / 58.3 | 13 / 13 / 11 | 5 / 5 / 5 | - |
| spin | before | 621 / 621 / 621 | 16.7 / 16.7 / 16.7 | 3 / 3 / 3 | 0 / 0 / 0 | 32.2 / 32.2 / 32.0 |
| spin | after | 623 / 622 / 622 | 16.7 / 16.7 / 16.7 | 1 / 2 / 2 | 0 / 0 / 0 | 19.9 / 22.9 / 19.3 |
| spin | Swift | 166 / 166 / 218 | 33.3 / 33.3 / 33.3 | 153 / 152 / 148 | 151 / 152 / 147 | - |
| solid | before | 619 / 621 / none | 16.7 / 16.7 / none | 5 / 3 / none | 0 / 0 / none | 32.0 / 32.0 / none |
| solid | after | 621 / 620 / 621 | 16.7 / 16.7 / 16.7 | 3 / 4 / 3 | 0 / 0 / 0 | 24.5 / 24.4 / 24.5 |
| solid | Swift | none / 619 / 620 | none / 16.7 / 16.7 | none / 5 / 4 | none / 0 / 0 | - |
| glass | before | 621 / 621 / 621 | 16.7 / 16.7 / 16.7 | 3 / 3 / 3 | 0 / 0 / 0 | 32.0 / 32.0 / 32.0 |
| glass | after | 621 / 620 / 621 | 16.7 / 25.0 / 16.7 | 3 / 3 / 3 | 0 / 1 / 0 | 24.5 / 24.6 / 24.6 |
| glass | Swift | 620 / 621 / 620 | 16.7 / 16.7 / 16.7 | 4 / 3 / 4 | 0 / 0 / 0 | - |

- About 3 late gaps a recording is the floor of the method: programs that show none by their own times have them too.
- Where frames are held back (`push`, `ring`, `type`, `busy` after) a gap is mostly a pause with nothing new to show, so these counts do not mean late frames.
- **Swift's latency**, start of commit to display (`swift-latency.txt`): 24.5 ms in `list1000`, `push`, `glass` and `type`; 32.8 in `ring`; 24.6 / 32.8 / 24.5 in `resize`. The other scenes were not worked out.
- Two of the 96 recordings overran and gave no figures: `swift-solid-1` and `before-solid-3`. They were not repeated.

### CPU in per cent: median of 15 samples (three rounds of five)

| Scene | Program | App | Window server |
|---|---|---|---|
| ring | before | 8.3 (rounds 8.3, 8.8, 8.2) | 36.1 (rounds 36.1, 36.0, 36.6) |
| ring | after | 5.4 (rounds 5.2, 5.4, 5.5) | 19.6 (rounds 19.6, 19.1, 19.6) |
| ring | Swift | 5.3 (rounds 5.3, 5.4, 5.4) | 22.8 (rounds 22.5, 23.0, 22.8) |
| type | before | 10.3 (rounds 10.1, 11.0, 10.1) | 35.6 (rounds 35.6, 36.2, 35.5) |
| type | after | 5.1 (rounds 5.1, 5.0, 5.1) | 9.1 (rounds 9.4, 8.6, 9.1) |
| type | Swift | 11.0 (rounds 10.6, 11.3, 11.0) | 6.6 (rounds 6.6, 6.5, 6.8) |
| list1000 | before | 10.6 (rounds 10.5, 10.6, 11.3) | 35.7 (rounds 35.7, 35.5, 35.8) |
| list1000 | after | 11.4 (rounds 10.8, 11.6, 11.4) | 38.6 (rounds 39.3, 37.0, 36.9) |
| list1000 | Swift | 16.1 (rounds 16.2, 16.1, 15.9) | 41.1 (rounds 40.9, 40.7, 41.3) |
| spin | before | 8.0 (rounds 7.6, 8.1, 8.2) | 35.1 (rounds 35.2, 35.0, 35.1) |
| spin | after | 0.1 (rounds 0.1, 0.1, 0.1) | 22.4 (rounds 22.4, 22.8, 21.9) |
| spin | Swift | 0.6 (rounds 0.6, 0.7, 0.6) | 8.6 (rounds 8.6, 8.5, 8.7) |

`list1000`: "after" costs slightly more than "before" and less than Swift's 16.1 %.

## Compile errors and tests

| | Before | After |
|---|---|---|
| macOS `shell_mac.m` | clean | **20 errors, then clang stops**; clean with the mend |
| macOS `metal_mac.m` | clean | clean |
| iOS simulator `metal_mac.m` | the 2 errors of the first run | clean |
| iPhone SDK | clean | clean |

`system_mac.inc` uses `CAShapeLayer` and `CABasicAnimation`, and `shell_mac.m` does not import them. `blood build` fails the same way. The mend, in scratch only (`shell_mac.diff`):

```diff
--- a/pkg/ui/mac/shell_mac.m
+++ b/pkg/ui/mac/shell_mac.m
@@ -26,6 +26,8 @@
 #import <QuartzCore/CAMetalLayer.h>
 #import <QuartzCore/CADisplayLink.h>
 #import <QuartzCore/CATransaction.h>
+#import <QuartzCore/CAAnimation.h>
+#import <QuartzCore/CAShapeLayer.h>
 #import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
```

Tests on "after" with the mend: 41 of 41 (display link, smoke, shell, system host) and 133 of 133 (app, secret, window host, pacing, frames, blur region, same frame, spins). Not run on "before".

## How the pictures were checked

`ui-smoke` and the checklist have no script, so a probe of mine (`probes/still.blood`) went through these steps instead: typing, hover, menu, light and dark, wider and narrower, zoom, late file icons, a late picture,
a picture replaced under the same id, icons thrown out, hide and show, text changed while hidden, spinner, page slide. Only my own window was captured.
In all three builds the content stayed 480 pt wide after the probe widened the window to 600, so that is not from this change.

## State of the Mac

- Mains power, battery 80 %, screen unlocked, no thermal warning. One-minute load at each start: series 2.1 to 3.9, CPU 2.0 to 3.5, Instruments 1.7 to 4.0. It reached 6.3 by the end of one series.
- **Not strictly idle:** another session built things at about 02:20 to 02:28 and at 02:49, and a program of the owner's used about half a core. I waited for the load to fall.
- The two dialogs were left alone.
- Some of the spinner films ran at loads up to 5.6; the double arc came at low and high load alike.

## Runs beyond 5b's list

Made to explain what was seen: the first-hand-over launches and spinner films, one `push` run with a frame list, three `push` runs that never hold back, and three runs of the quiet spinner for memory.

## Not run

- Step 5 (memory in general) belongs to entry 23. Step 6 was not needed: latency is no longer 32.
- A display with another scale: none is attached.
- `ui-smoke` and the checklist themselves, and the real apps.

## Needs the owner

1. Close the two dialogs, then repeat `ring`, `type` and `spin` for the window server's figures.
2. Drag a window edge, scroll by trackpad and click while `ring` turns.
3. Move a window with a spinner to a display with another scale.
4. Go through `ui-smoke` and the checklist by hand, looking for anything stale.

Files: `render-mac-2/` (results, scripts, `probes/`). SCRATCH and DEV stand for local paths. Two new detached worktrees, `render-before` and `render-after`, are left in DEV/blood-fork-wt, unedited.
