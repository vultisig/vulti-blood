# Render's mends on a Mac, sixth run (`render.md` 5i; queue entry 80)

2026-12-27, 17:11 to 17:55 +04, the Mac session. Apple M5 Max, macOS 26.6, built-in 120 Hz display. Toolkit `4c2c2f58`, compared with `d07d9792` ("before"; the binaries built this afternoon).
Upstream Blood 0.0.23 (`#219fa5d2`). vulti-blood main `dc1a95b9`. Not committed.

## Outcome

It compiles on a Mac with no error and no warning (four Objective-C files, `-Wall -Wextra -Werror`).

| 5i | Wanted | Result |
|---|---|---|
| 1. Late frames in `sheet` and `lock` | 0 or 1 | **Not mended: 6 or 7 in each, as before. The mend also costs something new** |
| 2. Swipe back, opaque page | no mixing, no strip | **Mended** |
| 3. A frame without a drawable | 9 of 9; no old text beyond 60 ms | **9 of 9.** Films: 21 and 58 ms, but before is no worse (25 and 60) |
| 4. Double arc in a covered window | 0 of 8 | **Still 8 of 8.** By your own rule: take it out |
| 5. Badge in `pages` | not cut off | **Still cut off on the way back** |
| 6. First letter after a rest | where the time goes | **Neither `tx` nor `keep` changes it** |

## 1. Late frames

Late frames, 6 s a scene. The first three runs were made while the load was falling from 3.9 to 2.0; the second three at a load of about 2, new and before in turn.

| | `push` | `pages` | `sheet` | `rows` | `lock` |
|---|---|---|---|---|---|
| new, runs 1 to 3 | 2 / 0 / 1 | 1 / 1 / 0 | 4 / 6 / 6 | 0 / 1 / 0 | 4 / 5 / 5 |
| before, runs 1 to 3 | 1 / 2 / 0 | 2 / 0 / 1 | 5 / 3 / 1 | 1 / 1 / 0 | 3 / 6 / 3 |
| **new, runs 4 to 6** | | | **7 / 6 / 6** | | **6 / 6 / 6** |
| **before, runs 4 to 6** | | | **6 / 6 / 6** | | **6 / 6 / 6** |

**Why it does not help** (`late-sheet.csv`, `late-lock.csv`): the second frame does go out at once, 0.2 to 0.4 ms after the first, once 1.4 (5 to 8 ms before). It is still shown 16.7 ms after it.
So the time it is handed over is not what decides. An example from `sheet`, in ms from the first hand-over:

| Picture | 1 | 2 | 3 | 4 | 5 |
|---|---:|---:|---:|---:|---:|
| handed over | 0.0 | 0.4 | 8.1 | 25.0 | 33.2 |
| on the display | 23.9 | 40.6 | 48.9 | 57.2 | 65.6 |

**New with the mend:**

- After the two longer rests in `sheet` (about 380 ms) Metal names no time of display for the first picture: 2 "lost" in 6 runs of 6, none before. The two gaps "over 16.7 ms" (400 ms) are these, not a real pause.
- **From the fourth frame after a rest on, handing over takes 8 to 9 ms, nearly a whole refresh, for ten or more frames in a row.** Frames over 7 ms there:
  76 to 83 of some 450 to 470 in each of 8 recordings. Before: 0 in 6 of 6 recordings now, and 0 and 12 in this afternoon's two. The main thread stands still for that time. My reading: the frame sent ahead stays in the queue, and each later one waits for a free picture; that is not proved.
- So I would take this mend out or change it, not keep it as it is.

## 2. The swipe back

`swipe.blood`, let go past half (360 of 600) and thrown, twice each, new and before.

- **New:** at every point the row is either the page beneath or the full red of the leaving page; the two meet at one edge, up to the window's right side. No mixing and no strip in 4 of 4 films.
  I looked at two pictures.
- **Before:** the mixture and the darker strip at the right, 4 of 4.
- At rest about 0.4 s after letting go. Let go before half: returns, as before.

## 3. A frame without a drawable

- `mac_smoke_tests` **9 of 9** (8 of 9 before), `glyph_budget=ok`, also when run by hand.
- Film "another window comes and goes", two each. Longest time an old text stayed in sight: new 21 and 58 ms, before 25 and 60 ms. The 58 and 60 are the fade-out when the text is hidden.
- The old text of up to 1.0 s from run 4 was not seen in either build, so I cannot say that this was its cause.

## 4. The covered window

New 8 of 8, before 8 of 8: the whole ring is in the still while covered. A ninth launch of the new build does not count, its cover was not there yet.

## 5. The badge

24 pictures of the new build, 8 of the one before. Going into the page it is whole. **Going back it is cut off straight at the left edge of the place for pages, at worst by about half,** as before.
The leaving page also covers part of it for a moment.

## 6. The first letter after a rest

Instruments, hand-over to display, median ms, three recordings each, ten letters in each group:

| `BLOOD_UI_REST` | after a rest | after 0.3 s | after 60 ms | Memory 5 s after the last letter |
|---|---|---|---|---|
| unset | 35.9 / 30.7 / 26.1 | 22.4 / 22.8 / 24.5 | 20.6 / 20.7 / 22.7 | 43.5 / 43.7 / 43.7 MB |
| `tx` | 36.4 / 31.1 / 27.5 | 20.7 / 21.5 / 22.0 | 24.0 / 22.9 / 22.4 | 43.5 / 43.6 / 43.5 MB |
| `keep` | 37.3 / 29.3 / 28.5 | 22.8 / 24.7 / 23.7 | 22.5 / 21.5 / 20.7 | 43.5 / 43.5 / 43.6 MB |

- The three rounds differ more (26 to 37) than the three ways. This afternoon, before: 28.2 / 30.3 / 29.1.
- **`keep` keeps nothing:** its memory is the same as unset. You expected it to cost memory, so this trial does not tell whether the pictures are the cause.
- `tx` holds the main thread for 10 ms in that frame (0.7 unset).
- **A fault in the new count of `pause`:** with `tx` it prints 10 letters "after-rest" at 22 ms and 0 "after-0.3s". Those 10 are the letters after 0.3 s. A frame handed over with the transaction has
  `shown_ns` 0, `pauses` skips it without remembering its time, and the next letter seems to follow the long rest. With unset and `keep` it says rightly: 10 of 10 without a time of display.

## State, and what was not run

- Nobody touched the Mac during a timed series. Another agent was building: load 1.8 to 3.9 when each series began.
- For the memory in point 6 I built `ui-frames` with one line changed in a scratch copy: it stops after nine letters.
- **Not run:** `letters` and `secret`, the films of `lock` and the real app: 5i does not ask for them.

**Needs the owner:** nothing new; how the swipe feels is still open from the fifth run.

`render-mac-6/`: outputs and programs. `sl-*` are the runs 4 to 6 of `sheet` and `lock`.
