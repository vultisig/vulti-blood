# Text and signs drawn as AppKit draws them: toolkit `21d224eb` beside `e83a66ea`

2026-12-28, Mac. App: `vulti-wip/mac-parity` `2d29ce84` merged with main `96535024` in a clone (no conflicts). Same script, states and red Swift pictures as `parity-mac-2`.
"Before" is `e83a66ea`, "after" is `21d224eb` with the shader library built here.

## Verdict

**NOT GOOD for the pin as committed.** The drawing itself is right: words now match Swift. Four things stand in the way:

1. The commit carries the old shader library. The new one is in `text-mac/`.
2. Two of the 9 `mac_smoke_tests` fail (9 of 9 passed before).
3. One of the 3 `mac_text_tests` does not compile on a Mac.
4. The first frame of a page opened for the first time takes 0.6 ms longer (7.7 → 8.3 ms). All other speed is level. By the letter of decision 40 that keeps it out; whether 0.6 ms once per page counts is for the lead or the owner.

With 1 to 3 done and 4 accepted, it is good.

**How far from exact:** 53 of 316 pictures pass the strict measure; 46 did before. In light it is 3 of 158. Words are no longer the reason; signs, switches, glass and the comparison itself are.

## Build

- `sh pkg/ui/mac/build-metallib.sh` in the worktree: rc 0; `--check`: rc 0. The app builds with both toolkits, no errors, no mends.
- `shaders.metallib`: 112,457 bytes, sha256 `7afb796a8e49c53061b0fd3605db625029619b35d8be28cdf6c5f325d4ad861a`. `shaders_metallib.inc`: sha256 `d578de5a418bb8a993ded670af652f60aa2cc3276363c7f8bb81062a67a4f475`.
- Tools: Apple metal 32023.922 (metalfe-32023.922.4), Xcode 27.2 (27B52), Apple clang 21.0.0.
- Nothing is committed in the toolkit. The two files are changed, uncommitted, in the worktree `DEV/Vulti/blood-fork-wt/ui-text-21d2`.

## Strict measure

| Window, look | Strict, before | Strict, after | Near, before | Near, after | Rows, before → after |
|---|---|---|---|---|---|
| 900 light | 0 of 79 | **1 of 79** | 9 | 10 | 1704 → 1583 |
| 900 dark | 13 of 79 | **16 of 79** | 20 | 20 | 285 → 227 |
| 460 light | 0 of 79 | **2 of 79** | 3 | 3 | 1548 → 1433 |
| 460 dark | 33 of 79 | **34 of 79** | 34 | 35 | 197 → 160 |

Strict: 0.5 pt and 2 of 255. Near: 1 pt and 12 of 255. "Before" repeats last night's figures to within one row, so the two runs can be compared.

## Ink, Blood over Swift (1.000 is the same)

| | Light, before | Light, after | Dark, before | Dark, after |
|---|---|---|---|---|
| 6 words × 3 sizes × 4 weights | 0.877 | **0.998** (0.997 to 0.999) | 0.779 | **0.991** (0.989 to 0.993) |
| Red words, 13 pt | 0.845 | 0.978 | 0.818 | **0.943** |
| Words in the app's list (6) | 0.851 | 0.997 | 0.723 | 0.992 |
| Signs in the app's list (6) | 0.896 | 0.951 (0.894 to 1.039) | 1.140 | 1.007 (0.897 to 1.136) |

- The render session's 1.18 and 1.35 hold for regular text at 11 and 13 pt: Swift has 1.18 times the old ink in light, and 1.36 to 1.43 times in dark.
- **Red in the dark is 6 % short** because there are only 4 stroke weights. With 32 (`UI_GLYPH_WEIGHTS`, tried in a scratch copy) it is 0.997. Red in light stays at 0.978 with either, so its cause is another one.
- **Lines of a paragraph** (13 pt, line height 16): Swift 463.0, 479.0, 495.0, 511.0; before 463.5, 479.0, 494.0, 509.5; after the same as Swift. In the probe the first line's ink starts 0.5 higher than before. That is the thicker stroke, not a move: glyphs grow by up to 1 pixel at the top and none at the bottom.

## Speed

Times in ms, medians, before and after in turns.

| | Before | After | Runs each |
|---|---|---|---|
| App, scrolling the list: work a frame | 0.929 | 0.916 | 5 |
| the same, 95th percentile | 1.217 | 1.201 | 5 |
| **App, first opening of a login's page: first frame** | **7.679** (quarters 6.661, 8.026) | **8.291** (8.183, 8.472) | 14 |
| of it, submit | 5.501 | 6.023 | 14 |
| Start to first frame shown | 234.6 (215 to 251) | 242.3 (239 to 246) | 6 |
| The first frame's own work | 17.0 | 16.9 | 6 |
| Memory with the list open | 283 MB | 282 MB | 5 |

`ui-frames --seconds 6 push pages rows letters`, work a frame: median (p99), then late frames over 8.3 ms.

| | Before, 5 turns | After, 5 turns | Before, 9 more turns | After, 9 more turns |
|---|---|---|---|---|
| push | 0.510 (0.975), 2 | 0.561 (9.228), 15 | 0.558 (1.012), 6 | 0.554 (1.011), 5 |
| pages | 0.337 (0.979), 1 | 0.349 (0.963), 1 | not run | not run |
| rows | 0.346 (1.088), 3 | 0.370 (1.075), 1 | 0.370 (8.053), 7 | 0.365 (1.146), 2 |
| letters | 0.602 (1.013), 3 | 0.647 (1.001), 3 | 0.635 (0.993), 2 | 0.622 (1.029), 4 |

- The five turns made push look worse. Nine more did not repeat it. Single runs of either toolkit have 0 to 29 late frames, nearly always one refresh of waiting in submit.
- The longer first frame is in submit, which fits glyphs being drawn anew for each stroke weight. That cause is not proven.
- Start is 8 ms longer in the median, but the ranges overlap; not settled.
- Load was 5 to 6 in the `ui-frames` turns: I waited 15 minutes for less than 4 and it did not come. It was 3 to 4 in the app's series. Nobody was at the Mac in the `ui-frames` turns.
- For `ui-frames` I used a scratch build whose window does not take the front, on both sides.
- One app series is thrown away: the "before" window was covered and got no display times.
- The scroll series cannot count late frames: my wheel events came at less than 120 a second.

## Pulls, clicks, tests

| | Result on `21d224eb` |
|---|---|
| Pulls, helper taking the keys | 120 of 120 kept (30 with a resign in the middle) |
| Pulls, without it | 120 of 120 kept |
| Clicks, helper taking the keys | 200 of 200 kept |
| Clicks, without it | 200 of 200 kept |
| `sysprobe check`, twice | 74 ok, 0 failed; both times |
| App's fast tests | 559 run, 1 failed: the known one (`d_doors_tests`, "a socket that another process answers on…") |
| Walks | 489 well, 0 not |
| `mac_smoke_tests` | **7 of 9** (9 of 9 before) |
| `mac_text_tests` | **2 of 3** |

The three failures, all the toolkit's:

- **`color_emoji=FAILED`** (`mac_smoke_tests.blood:84`). The check wants no new glyphs when a run changes colour; now another colour can mean another stroke weight. With smoothing switched off in a scratch copy it says ok. The test's expectation needs changing.
- **Trim cap, code 2** (`mac_smoke_tests.blood:197`): "BLOOD: vertical off tg=17 bg=19", before 18 and 19. The letters grow by a pixel at the top only; the test allows a difference of 1.
- **"A sign's soft edge…"**: `mac_sign_test.cc` lines 11 and 12, "declaration conflicts with target of using declaration already in scope", for `pow` and `abs`. `sign-test.diff` mends it; then it compiles and passes. It is not applied.

## What is still not exact

Rows left after `21d224eb`, 3403 in all, largest first. "Only thing left" counts the pictures that would be strict without it.

| Cause | Rows | Only thing left in | Whose |
|---|---|---|---|
| The comparison: other data, other scrolling, stand-ins for system alerts, another reference state, places it reads differently | 2127 | (see below) | comparison |
| Signs and words in buttons 0.5 to 4 pt off in place or size | 401 | 9 | toolkit, mostly |
| Ink colour 3 to 5 off (segments `#222122` → `#252425`, some signs) | 171 | 3 | not settled |
| Switches 1 pt narrower and paler, no soft shadow | 149 | 0 | toolkit |
| Note tools do not scroll sideways in the narrow window | 100 | 4 | toolkit |
| Words 0.5 to 1.5 pt off | 98 | 1 | toolkit, mostly |
| Focus and glass of the search field | 77 | 0 | toolkit |
| Ink colour more than 5 off; 32 of 75 are the dark glass ring of Back, which is brighter at two corners in Swift | 75 | 29 | toolkit for the ring, rest not settled |
| Grounds of rows and boxes 3 to 4 off | 72 | 1 | not settled |
| Open: health's weak page, sharing's rows, two labels of secret forms, list by label | 54 | 0 | screens, probably |
| A sheet is in the same window | 37 | 28 | toolkit |
| Caret, focus, small password dots | 37 | 6 | toolkit |
| Save in an empty secret form | 5 | 0 | screens |

- If every comparison cause were gone and nothing else, 111 of 316 would be strict. If everything but the comparison were mended, 165 would be. **So exact cannot be shown with these reference pictures**; they need taking anew with the same data and scrolling.
- The causes are sorted by rules I wrote, after looking at pictures. It is a judgement, not a measurement.
- **Signs are the largest thing left to the eye**: plus, chevrons and note tools are thinner than Swift's. Swift probably draws them as smoothed glyphs; not proven. It is not the toolkit's 0.92 cap on a symbol's box: with the cap lifted nothing changed in 46 pictures.
- **New, and missed by the measure**: the big red shield has pale specks and seams in its fill, and its keyhole is a little wide (`shield-swift-before-after.png`). It was the same before. It is in the toolkit's path filling, or in how the screen gives the path.
- 16 new "open" rows in `open-with-key` and `keep-backup-small` are not faults. The same words are cut into pieces at other gaps now that strokes are thicker.

## Files in `text-mac/`

- `differences.tsv`: every row before and after, with cause and owner. `causes.tsv`: the sums.
- `shaders.metallib`, `shaders_metallib.inc`, `sha256.txt`, `sign-test.diff`
- `ink-words.tsv`, `ink-signs.tsv`, and the probes `textprobe.blood`, `sw.swift`, `sum.swift`, `ink.py`
- `frames-5-turns.tsv`, `frames-9-turns.tsv`, `app-speed.txt`, `first-opening.txt`, `start.txt`
- `pulls-and-clicks.txt`, `sysprobe-1.txt`, `sysprobe-2.txt`, `mac-smoke-tests.txt`, `mac-text-tests.txt`, `app-tests.txt`
- `list-swift-before-after.png`, `shield-swift-before-after.png`

Contact sheets, Swift left and Blood right: `SCRATCH/mac3/e106/sheets/` (1 to 8), and `9-text-close-4x-before-after-swift.png`. In sheet 7 and 8 the Swift pictures are still amber, and Blood's menus are stand-ins drawn in the window.
