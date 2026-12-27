# Smooth frames on a Mac, fourth run (`render.md`, section 5d)

2026-12-27, 10:50 to 14:28 +04, the Mac session. Apple M5 Max, macOS 26.6, built-in 120 Hz display. **New:** `6b9e8120`, unedited.
**Before:** `0c65b09f` (run 3's "new"), run again today; Swift too. Blood `0.0.23 (#219fa5d2)`. vulti-blood main at `f84be38f`. Method and judge as in run 3.

## 1. An old secret after a change: seen in pictures of the window, in both builds alike

**There are pictures with the old text after a change, in two cases where another window was in play. New and before do it equally.** With the window in plain sight I found none beyond 41 ms.

| Case | New | Before |
|---|---|---|
| **Window in sight**, 3 films of 37 changes each: old text at most | **32 ms** | 32 ms |
| **Wholly covered** by another window: old text stays in a picture of the window alone, at most | **605 ms** | 596 ms |
| **Another window comes and goes**, film alone, 2 films each | **up to 1.0 s, until the next change**, in both films | up to 1.0 s, in 1 film of 2 |
| The same, film and a still 0.2 or 0.6 s after each change | 0 of 254 stills old | 0 of 254 |
| The same, stills alone, 0.3 and 1.2 s after | 0 of 148 stills old | 0 of 148 |

- **Covered:** nobody sees it on the display. A picture of the window alone does. Lock took 18 to 362 ms in new, 125 to 595 in before.
- **Comes and goes:** the cause is not known. The film may have missed the picture, or the window may have shown the old text. In six more films each, with the other window going between 79 ms before
  and 18 ms after each change and a still to check against, it did not come back. So I lean to the film, but have not shown it.
- **The changes tried:** code changed, set back, twice at once; password set, revealed, edited, hidden; Lock; wipe; while a spinner and a ring run; light and dark; resize; zoom; changed while hidden, then shown
  (the first picture is the new text); a change every 9 ms.
- **A real 30 s code**, 5 roll-overs: the new code 4 to 12 ms after, the old one never again. **Lock in sight:** 12 to 13 ms.
- When a window is hidden, its fade-out shows the text for 54 to 68 ms, in both. One slow film shows 589 ms at one step while somebody moved the window; the text there was the new one, half cut off.
- **Point 10:** a shown secret, a message a second, nothing changed: **12 of 13 frames `unchanged`** (before: 0 of 13). Memory 32.9 MB (before 220.2), at rest 28.4.
- **To look at, by reading only:** a frame dropped because `nextDrawable` gave nothing is no longer drawn again by itself (`system-mac-6.md`, the failing test). With a changed secret in it, the old one would stay
  until the next frame. Not provoked.

## 2. Torn or missing letters: none that stay

- **47 of 47 stills equal to "before", pixel by pixel:** Latin in 16 sizes, up to 960 Han letters, 288 emoji, 60 to 180 pt, scrolling, typing, zoom 150, 125, 100 and back.
- The picture probe's 34 steps differ only at a spinner and by 22 and 173 pixels at the edge of a sliding page.
- **For one picture, rows can be empty** when hundreds of new letters come at once: whole letters missing, none torn, filled in the next picture (6 to 18 ms). New: 2 times in 3 films; before: 6 in 4.
  The films miss some pictures, so these are least numbers.
- `list10000` and `wheel1000` while scrolling: 121 pictures of new, 1,225 rows read back by text recognition: every number, address and day belongs together. Same in before.
- Both builds print "glyph cache or raster limit reached; drawing missing-glyph boxes" in this test. No box was seen in any picture.

## 3. The other deciding points

| Question | Wanted | New | Before | Swift | Met? |
|---|---|---|---|---|---|
| (c) Double arc, window wholly covered | 0 of 8 | **8 of 8** | 8 of 8 | - | **No** |
| Double arc, other window beside it | 0 | 0 of 8 | 0 of 8 | - | Yes |
| Double arc, first spinner, in sight | 0 | 0 of 20 | - | - | Yes |
| (d) Memory in `ring` | about 230 MB | **229 / 227 / 227** | 362 / 362 / 362 | 17 | **Yes** |
| (d) Memory in `spin` | - | 226 / 230 / 225 | 225 / 225 / 225 | 17 to 18 | no gain |
| (e) Three dots a third apart | 0.333 | **0.333 on a line** | one dot only | - | **Yes** |
| `ring`, pictures a second | 120 | 120 / 120 / 120 | 120 (run 3) | 120 (run 3) | Yes |
| `push`, late frames | 0 or 1 | 0 / 0, alone 0 / 0 | 0 / 0 | 11 / 10, alone 10 / 13 | Yes |
| `mac_smoke_tests` | 9 of 9 | **8 of 9** | - | - | **No** |

- **(c)** The covered double arc is as it was. It is gone in the next stills, as in run 3. "Before" has it too today, so nothing changed here.
- **(e)** Neighbours are 0.333 to 0.344 of the wire apart on the line, 0.331 to 0.346 on the arc, **0.309 to 0.354 on the curve** (0.325 to 0.338 there in the first 50 ms, before macOS has them all).
  No jump found at the hand-over: the dots stay within 2.7 pt of an even run on the line, 4 on the arc and the curve, as later. 3 films each. The film's own times wander by as much.
- **Hand-over of a spinner,** 40 each: Blood's tail lags macOS's by **4.1 degrees** (median, most 5.7). Before, today: 7.6 (run 3: 5.9). Same direction, less. Both arcs show for 122 ms.

## 4. Point 11: the first letter after a rest does come late

Instruments, median ms to the display, three recordings each:

| Letter after | Blood | Swift |
|---|---|---|
| **a rest of 2.6 s** | **29.8 / 31.7 / 27.9** | 23.1 / 24.1 / 24.1 |
| 0.3 s | 23.1 / 22.6 / 22.3 | 23.8 / 22.1 / 24.1 |
| 60 ms | 22.1 / 22.4 / 22.6 | 24.5 / 22.9 / 20.5 |

- **After a rest Blood is 5.6 to 9.0 ms later than after 0.3 s; wanted was under 4.** Swift: -0.8 to 2.0. **Here Swift is better.**
- Not quite the same clock: Blood is timed from the hand-over of its picture, Swift from the start of its commit (Blood commits none that Instruments lists). Blood's own work before that is about 1 ms.
- **`ui-frames pause` cannot say it itself:** it prints `after-rest letters 0`. Its recorder marks all 10 such frames as never shown, though Instruments sees them shown. A fault of the recorder or of
  how these frames are shown; not looked into.
- Both programs compile as written.

## 5. CPU in per cent (15 samples; `type` and `push` 10)

| Scene | Program | App | Window server | Run 3: app | Run 3: window server |
|---|---|---:|---:|---:|---:|
| ring | before | 0.1 | 17.5 | 0.1 | 18.4 |
| ring | **new** | 0.1 | **17.0** | - | - |
| ring | Swift | 5.4 | 19.2 | 5.2 | 19.9 |
| spin | before | 0.1 | 19.5 | 0.1 | 19.8 |
| spin | **new** | 0.1 | **10.8** | - | - |
| spin | Swift | 0.6 | **5.7** | 0.6 | 7.2 |
| type | **new** | 4.8 | 5.2 | 4.9 | 5.9 |
| type | Swift | 11.1 | **4.0** | 10.8 | 5.8 |
| push | **new** | 11.1 | 22.9 | 10.9 | 21.4 |
| push | Swift | 27.0 | 33.5 | 26.1 | 31.9 |

**`spin` now shows 60 pictures a second:** 318 / 313 / 323 in 5.2 s, no gap over 16.7 ms (run 3: 624). Swift: 156 / 157 / 156.

## 6. Memory, MB, ten seconds in

| | New | Before | Swift |
|---|---:|---:|---:|
| `type` | **235** | 364 | 24 |
| `list1000` | 230 | 235 | 24 |
| `ring` | **229 / 227 / 227** | 362 / 362 / 362 | 17 |
| `spin` | 226 / 230 / 225 | 225 / 225 / 225 | 17 to 18 |

At rest, against `7e59718b`: a small window 28.4 (33.1), many letters 53.9 (63.5). **Swift uses about a tenth while anything moves.**

`parts .. upload` was not run again: it does not use the toolkit's renderer and stands in `system-mac-4.md`.

## 7. `ui-frames all`, twice, milliseconds

Late frames as in run 3, but for `resize`: 204 / 149 gaps over 8.3 ms, before 199 / 195 today (run 3: 119 to 128). Both builds, so not this change; why was not looked into. Swift: 0.

| Scene | Program | Frames | Unchanged | Over 8.3 | Over 16.7 | Judder p99 | Latency median | Latency p99 | Work median |
|---|---|---|---|---|---|---|---|---|---|
| list1000 | before | 661 / 661 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 24.47 / 24.45 | 24.84 / 24.61 | 0.38 / 0.39 |
| list1000 | new | 661 / 660 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 24.44 / 24.44 | 24.62 / 24.65 | 0.39 / 0.39 |
| list1000 | Swift | 661 / 660 | - / - | 0 / 1 | 0 / 1 | - / - | - / - | - / - | - / - |
| list10000 | before | 660 / 660 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 24.45 / 24.42 | 24.63 / 24.59 | 0.39 / 0.41 |
| list10000 | new | 660 / 660 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 24.43 / 24.44 | 24.63 / 24.73 | 0.4 / 0.39 |
| list10000 | Swift | 661 / 661 | - / - | 0 / 0 | 0 / 0 | - / - | - / - | - / - | - / - |
| wheel1000 | before | 661 / 660 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 24.44 / 24.45 | 24.7 / 24.6 | 0.49 / 0.49 |
| wheel1000 | new | 660 / 660 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 24.46 / 24.36 | 24.62 / 24.66 | 0.48 / 0.55 |
| push | before | 660 / 660 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 24.41 / 24.4 | 24.61 / 24.63 | 0.44 / 0.45 |
| push | new | 660 / 660 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 24.36 / 24.41 | 24.64 / 24.63 | 0.47 / 0.45 |
| push | Swift | 649 / 650 | - / - | 11 / 10 | 2 / 2 | - / - | - / - | - / - | - / - |
| ring | before | 19 / 18 | 0 / 0 | 1 / 1 | 1 / 0 | 16.67 / 8.33 | 32.24 / 32.04 | 32.58 / 32.53 | 0.81 / 1.05 |
| ring | new | 18 / 19 | 0 / 0 | 1 / 1 | 1 / 1 | 16.67 / 16.67 | 32.21 / 32.23 | 32.37 / 32.47 | 0.84 / 0.81 |
| ring | Swift | 660 / 661 | - / - | 0 / 0 | 0 / 0 | - / - | - / - | - / - | - / - |
| type | before | 660 / 660 | 546 / 546 | 0 / 0 | 0 / 0 | 0 / 0 | 24.25 / 24.29 | 24.63 / 24.8 | 0.14 / 0.13 |
| type | new | 660 / 660 | 546 / 546 | 0 / 0 | 0 / 0 | 0 / 0 | 24.29 / 24.27 | 24.68 / 24.64 | 0.15 / 0.14 |
| type | Swift | 661 / 661 | - / - | 0 / 0 | 0 / 0 | - / - | - / - | - / - | - / - |
| resize | before | 661 / 660 | 0 / 0 | 199 / 195 | 0 / 0 | - / - | - / - | - / - | 4.63 / 4.55 |
| resize | new | 660 / 659 | 0 / 0 | 204 / 149 | 0 / 2 | - / - | - / - | - / - | 4.57 / 2.37 |
| resize | Swift | 661 / 661 | - / - | 0 / 0 | 0 / 0 | - / - | - / - | - / - | - / - |
| busy | before | 18 / 18 | 0 / 0 | 1 / 0 | 1 / 0 | 8.33 / 0 | 32.46 / 24.76 | 32.7 / 24.86 | 0.6 / 0.07 |
| busy | new | 18 / 18 | 0 / 0 | 1 / 1 | 1 / 0 | 8.2 / 4.17 | 32.15 / 20.65 | 32.67 / 24.83 | 0.61 / 0.06 |
| busy | Swift | 630 / 630 | - / - | 6 / 5 | 5 / 5 | - / - | - / - | - / - | - / - |
| spin | before | 18 / 18 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 32.18 / 32.23 | 32.58 / 32.43 | 0.75 / 0.83 |
| spin | new | 19 / 19 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 32.21 / 32.18 | 32.58 / 32.85 | 0.88 / 0.86 |
| spin | Swift | 661 / 661 | - / - | 0 / 0 | 0 / 0 | - / - | - / - | - / - | - / - |
| solid | before | 660 / 660 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 24.3 / 24.28 | 24.46 / 24.46 | 0.54 / 0.55 |
| solid | new | 660 / 660 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 24.32 / 24.33 | 24.68 / 24.48 | 0.52 / 0.51 |
| solid | Swift | 661 / 661 | - / - | 0 / 0 | 0 / 0 | - / - | - / - | - / - | - / - |
| glass | before | 660 / 660 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 24.32 / 24.33 | 24.45 / 24.47 | 0.53 / 0.51 |
| glass | new | 660 / 660 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 24.25 / 24.27 | 24.45 / 24.46 | 0.56 / 0.55 |
| glass | Swift | 660 / 661 | - / - | 1 / 0 | 0 / 0 | - / - | - / - | - / - | - / - |

Swift reports no latency, judder or work of its own.

## 8. Compile and tests

- `clang -Wall -Wextra -Werror` on `shell_mac.m`, `metal_mac.m`, `smoke_mac.m` (macOS) and `metal_mac.m` (iOS simulator and iPhone SDK, 17.4 and 18.0): no output, **nothing mended**. `ios/BloodViewController.m` needs an
  app's generated `BloodApp.h`, so it cannot be judged alone.
- `mac_smoke_tests`: **8 of 9.** The one failure and its cause: `system-mac-6.md`.
- Others: 35 of 35 (display link, shell, system host), 132 of 132 (app, secret, window host, pacing, frames, blur), 9 of 9 (spins, same frame).
- **Ring:** 10 hand-overs; the arc shrinks once, by 35 of its 766 pixels, and by at most 22 in the others. 20 spinner ends, no arc left after any.

## 9. State of the Mac

- Mains power, battery 80 %, screen unlocked, no thermal warning. Load under 4 at the start of each run.
- **Somebody used the Mac at times** (about 10:57 to 11:03, 11:25 to 11:53, 12:02 to 12:08, 12:23, 12:48, 13:05 to 13:31, 13:38 to 13:53). My first probe windows came to the front over them.
  From then on each run waited for two minutes without keyboard or mouse, and was repeated if touched. The early films of section 1 are from before that rule.
- Another session's test program ran at 87 % CPU at about 10:54 to 11:00. An iPhone simulator's processes were running at the end; neither is mine.
- No permission question that I know of. I watch the window list, not the screen.

## 10. Not run

- Uncovering a double arc with nothing else happening (`firstq`): time.
- Instruments for `push`, and for `ring` of before and Swift: run 3 has them.
- The real app at rest (5e) and motion (5f), another display scale, anything a person must judge by eye.
- `cov-1` of both builds ran while somebody was at the Mac and is left out of the figures for "covered".

`render-mac-4/`: results, scripts, `probes/`. SCRATCH and DEV stand for local paths. Worktree `render-4` is left in DEV/blood-fork-wt, unedited. Pictures stay in scratch; the traces are deleted.
