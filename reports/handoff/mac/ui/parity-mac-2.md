# The Blood app beside the Swift app, after the mends

2026-12-28, Mac. Branch `vulti-wip/mac-parity`, head `2d29ce84`, on main `351817e8`, toolkit `93b6799b`. Compared with a Swift test build of `848ffe78` (red palette), which was pictured anew for this:
`reference/` is still amber. States, windows and data as in `parity-mac.md`. Points and "Swift → Blood" as there. The comparison pictures are of `3639cc65`; the merge after it changed no screen by its diff, but was not pictured.

## The 15 worst

| # | What | Before | After | Mended |
|---|---|---|---|---|
| 1 | Get field once a letter is typed | jumped to y 72 (−240) | stays: button 552, 312, 96 x 60 on both | yes |
| 2 | Focus ring | none | 2 pt in the primary colour | yes |
| 3 | Magnifier and clear sign in the field | none | there; words at 256 (Swift 255.5) | yes |
| 4 | Placeholder | full text colour, some monospaced | grey, regular | yes |
| 5 | Disabled filled buttons | words could hardly be seen | ground and words as Swift | yes |
| 6 | Choose your key, Choose image, Upload a picture | filled, 240 x 56 | quiet word with sign and chevron; 379, 323 on both | yes |
| 7 | Unlock, Scan, Add vault | no signs, medium, up to 28 off | signs, semibold, same places | yes |
| 8 | Shield and VULTI | wrong shield, name 70 wide | Swift's shield, letters 4 apart, y 150 on both | yes |
| 9 | Inbox, copy, eye signs | small, thin | same symbols and sizes; strokes still a little thinner | yes, but for the toolkit's strokes |
| 10 | Backup notice | peach, 78 high, bare words | Swift's box, buttons at 108 and 197 | yes |
| 11 | Passkey sign, retired and decoy tags | mid-row; no retired tag | at the right end; both tags | yes |
| 12 | Page of a site's accounts | two plain rows | Swift's head and rows (rows at 138 and 201 on both) | yes |
| 13 | "Let an agent change them" | not there | there | yes; the prompt's box is 15 too high, see below |
| 14 | + menu | no Secret key, no icons | as Swift | yes |
| 15 | Login and item rows | dates cut, boxes low | as Swift | yes |

## States within tolerance

79 states are pictured now (76 before: `import-passwords`, `keep-backup` and `second-device` are new; my copy was put on those three pages directly, not walked there).

| Window, look | Strict, before | Strict, after | Near, before | Near, after | No row without a named cause, after | Rows, before → after |
|---|---|---|---|---|---|---|
| 900 light | 0 of 76 | **0 of 79** | 0 | 9 | 71 | 6608 → 1705 |
| 900 dark | 0 of 76 | **13 of 79** | 0 | 20 | 77 | 2104 → 286 |
| 460 light | 0 of 76 | **0 of 79** | 0 | 3 | 72 | 6393 → 1548 |
| 460 dark | 0 of 76 | **33 of 79** | 0 | 34 | 79 | 1936 → 197 |

- **Strict** is the order's own measure: 0.5 pt and 2 of 255. No light state meets it. Nearly every light state has words, and the toolkit draws their strokes thinner and paler.
- **Near**: 1 pt and 12 of 255.
- **No row without a named cause**: every row left falls under one of the causes below. A script sorts them by rules I wrote (state, element, property), after I had looked at the pictures; it is a judgement, not a measurement.
- Dark has fewer rows because only colours are compared there: the reference has element frames for light only.

## What is not exact, and why

**The toolkit** (not edited). The smallest change that would do is given.

| What is seen | Would need |
|---|---|
| Strokes of words and signs thinner and paler (1102 rows) | Glyph coverage blended as AppKit does, not in linear light |
| Second and later lines of a text up to 1 pt high each | The paragraph's line height from the run's own pitch (`mac/metal_mac.m`, about line 3946) and that pitch in the frame-cache key |
| Health: the agent prompt's box 180 high for Swift's 165, and Copy prompt 15 lower | Probably the measured and the drawn line breaks differ by a line; cause not proven. Seen with the long path of my test build |
| Note tools in the narrow window: Swift scrolls them sideways at 42 each; ours are narrowed to fit | Sideways scrolling of a box. Without it the last tools could not be reached |
| A sheet in the narrow window is 460 wide, not 470, with the window's three lights over it | Sheets as windows of their own |
| Ends of capsules are circular | Continuous corners for capsules |
| Dots of a hidden password smaller; the ring of glass buttons in the dark | The system's dot size; a light gradient on the ring |
| Menus open when the button is let go; Swift's when it is pressed | Opening on press |

**Kept on purpose.** Numbers 1–9, 11, 12 and 22–26 of `visual-differences.md` are as they were; none of them is a thing these pictures show, so no row carries one. The "software key" line (15) was left out of my pictures.
The title bar with "Vulti Blood" on the locked screens is Swift's only.

**Not faults of the screens**: other data (Password health 5 → 6, last used, dates); a help sign already read in some reference pictures, which moves the list by 7.5; pages scrolled by another amount; the system's alerts, which my copy shows as
stand-ins; the reference's `help` picture is of another state.

**Open**
- Swift's empty Secret key form has Save enabled; ours is disabled. Left: an empty key should not be saved.
- Swift's Add vault picture has no focus ring though its source asks for the focus; ours has it.
- Password health says 6 where Swift says 5. Both count reused, weak and old passwords; my vault has logins dated over a year back where Swift's has none (`login-health-old` shows "Unchanged for over a year" only in ours). So most likely data; not traced to the sixth login.
- Input states (hover, pressed, typed, focus, menus, alerts) were compared by eye against Swift pictures in the amber palette; their colours in red are not measured.

## Tests

| | Before (`863b0f25`) | After (`2d29ce84`) |
|---|---|---|
| Fast tests | 505 run, 1 failed | 559 run, 1 failed: the same (`d_doors_tests`, "a socket that another process answers on…") |
| Walks (`walk.sh`) | 489 lines well, 0 not | 489 well, 0 not |
| Slow tests | not run | 12 run, 0 failed |
| Texts in no table (`words.py`) | 2 of 832 | 7 of 875 at `a0ca7fc7`; main at `0a38fac5` had the same 7 |

## Files

- `parity-mac-2/`: Blood's pictures, named as the reference ones, without `login-code` (it shows a one-time code). `picture-gallery` and `export-csv-ask-light` are made smaller to stay under 300 kB.
- `parity-mac-2/differences.tsv`: every row before and after. `owner` is A to D, or toolkit. **`mended at` is given by rule** (kind of state and element against the commits' messages), not measured commit by commit.
