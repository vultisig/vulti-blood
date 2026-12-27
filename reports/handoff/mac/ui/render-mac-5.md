# Motion, smooth frames and the swipe on a Mac, fifth run (`render.md` 5d rest, 5e to 5h; queue entries 65 and 74)

2026-12-27, 14:53 to 15:57 +04, the Mac session. Apple M5 Max, macOS 26.6, built-in 120 Hz display. Toolkit `d07d9792`, unedited; compared where said with `6b9e8120` (run 4).
Upstream Blood 0.0.23 (`#219fa5d2`). vulti-blood main `ba87df64`. Not committed.

## Outcome

1. **At Lock no letter, row or picture was seen in any picture filmed.** One plain box, 9 locks of 9. In the real app the list goes from one picture to the next, with nothing in between.
2. **The real app draws once a second while a code is on the page, and keeps 367 to 448 MB.** 2 or 3 pictures a minute were wanted. It draws its own ring (`look.ring` in `screens/look.blood`), not the toolkit's countdown.
3. **`sheet` and `lock` miss the bar: 6 late frames each, in 3 runs of 3.** `push`, `pages` and `rows` have 0.
4. **The swipe back works and follows the fingers 1 to 1.** One thing to mend: the page fades as it leaves, and a darker strip shows at the right edge.
5. **Early Metal: 4.3 ms, under the bar of 5** (`system-mac-7.md`).

## Run 4's findings at this hash

| Finding | Still so? |
|---|---|
| `mac_smoke_tests` 8 of 9, `glyph_budget` | **Yes** |
| Double arc with the window covered, 8 of 8 | **Yes, 8 of 8.** A ninth launch did not count: its cover was not there yet. `6b9e8120` today: 4 of 4 |
| First letter after a rest comes 5.6 to 9.0 ms later | **Yes, 5.0 / 6.6 / 6.1 ms** |
| Old text in a film for up to 1.0 s while another window comes and goes | **Not seen**, 2 films: 59 and 56 ms, which is the fade-out when the window hides. **But `6b9e8120` did not show it today either** (1 film, 53 ms), so I cannot say it is mended |

- The covered double arc shows in stills only. A film running over the same moment never has it, in either build.
- Letters, Instruments, median ms, three recordings: after a rest 28.2 / 30.3 / 29.1; after 0.3 s 23.2 / 23.8 / 23.0; after 60 ms 21.7 / 22.8 / 21.6. Swift was not recorded again.
- The probe's own log now counts 0 letters "after-rest", so its summary no longer answers this question.
- With the window in sight, old text stayed for 62 and 49 ms at most, again at the fade-out, else 27 ms.

## Motion (5f)

| Scene, 6 s, three runs | Late frames | Bar |
|---|---:|---:|
| `push`, `pages`, `rows` | 0 / 0 / 0 each | 0 or 1 |
| **`sheet`** | **6 / 6 / 6** | 0 or 1 |
| **`lock`** | **6 / 6 / 6** | 0 or 1 |

- **Where:** the gap is always the second picture after a short rest (75 to 383 ms), 16.7 ms in place of 8.3. One for each turn. Drawing itself is quick: work 1.0 ms at the 99th percentile, GPU 0.9 to 1.1. No gap over 16.7 ms.
- **Lock, frame by frame:** 3 films of 3 locks. In the first 8 pictures after the list goes: no amber badge and no bright pixel at all, 72 of 72. I looked at 4 of them: a plain box, then "Locked" fading in. The films hold about
  80 pictures a second of 120, so a single picture could have been missed.
- **The real app's Lock,** filmed over its list: last picture of the list, then the locked home whole. It has no fade there. A page with a revealed password has no Lock button, so that was not filmed.
- **`pages`, the badge:** it travels without a jump, also where the third turn interrupts. Looked at 8 pictures: it is **cut off at the page's left edge**, for a moment the leaving page covers half of it, and the old
  list's words show over it. Those words are sharp.
- **Memory** once nothing moves: 51 to 58 MB after 2 s and after 5 s, from 230. `push` ends at 230 because it never rests.
- **A shown secret costs little:** `letters` against `secret`, median work 0.54 / 0.51 / 0.51 and 0.59 / 0.58 / 0.58 ms, submit 0.20 / 0.19 / 0.18 and 0.25 / 0.25 / 0.24, late frames 0 in all six.
  `secret` allocates 8 times at most in a frame, and in every frame; `letters` never.
- **Reduce Motion: not run.** The probe and the app take it from the system's setting alone, which I do not change.

## The real app at rest with a code (5e)

Test folder, login with a one-time code, hands off, a minute each:

| | Pictures after the first 5 s | Memory after 20 s |
|---|---:|---:|
| code on the page | 74 in 58 s | 448 MB |
| the same, password shown | 59 in 58 s | 367 MB |
| back on the list, 15 s | - | 89 MB |
| locked home (`system-mac-7.md`) | - | 63 MB |

- Every one of these was handed over, about one each second, sometimes two 10 ms apart.
- A map of the 367 MB: 180 MB is graphics memory held for drawing, 108 MB freed large blocks. After unlocking, the peak was 582 MB.
- The toolkit's own countdown keeps 9 MB and lets macOS turn the ring.

## The swipe back (5h)

No program here uses `v.pages_back`, so I wrote one with three plain pages (`swipe.blood`). Scroll events with trackpad phases, 10 points every 16 ms, were posted to that window only. Each case twice, same answer both times:

| Case | Result |
|---|---|
| slowly right | the page follows; it starts after 6 points and stays within 9 points of the fingers, 37 pictures |
| let go at 200 of 600 | returns |
| let go at 360 of 600 | goes back a page |
| right 300, left 200, let go | returns |
| 185 points and thrown | goes back a page |
| 200 points down | no page moves |

- **What to mend:** once let go, the leaving page turns see-through and the page beneath does not reach the right edge yet. The two mix in colour, with a darker strip at the right until it ends. While the fingers hold it, all is clean.
- At rest 0.3 to 0.5 s after letting go.

## State, and what was not run

- Load 1.2 to 2.5, screen unlocked. From 15:00 to 15:12 somebody used the Mac: the series waited, and the touched memory runs were repeated.
- **Not run:** catching the page again after letting go; a slanting scroll in a list; parts of 5d that run 4 settled; `pages` with the recorder's file beside a film.

**Needs the owner:** how the swipe feels, and whether it clashes with the system's own; VoiceOver during a change of page; Reduce Motion on.

`render-mac-5/`: outputs, the film programs and `swipe.blood`.
