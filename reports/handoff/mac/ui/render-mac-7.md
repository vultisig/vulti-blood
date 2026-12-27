# Render's cleaned branch on a Mac (`render.md` 5j; queue entry 88)

2026-12-27, 20:02 to 2026-12-28, 00:32 +04. Apple M5 Max, macOS 26.6, built-in 120 Hz display. Toolkit `3406e069` (`vulti/ui-motion-2`), unedited.
"Before": `4c2c2f58` for the badge, `d07d9792` for late frames and the swipe (binaries and films of `render-mac-6`). Upstream Blood 0.0.23 (`#219fa5d2`).

## Outcome: GOOD for ui-all, with one small rest at the badge

It compiles on a Mac with no error and no warning (four Objective-C files, `-Wall -Wextra -Werror`). `mac_smoke_tests` 9 of 9.

| 5j | Result | |
|---|---|---|
| 1. The swiped page stays solid | **GOOD** | 4 films of 4, 160 stills: none with a mixed colour or a strip |
| 2. The badge on the way back is whole | **NOT GOOD to the letter, but much better** | still cut at the left by 2 to 4 of about 40 points for some 0.07 s; before by 5 to 18 for twice as long |
| 3. `pause` counts right | **GOOD** | 10 / 11 / 11, the same as counted from the recorded frames |
| `sheet` and `lock`, for the record | as expected | 6 late frames each; the slow hand-overs in every run are gone |

Nothing here is worse than before, so I would take it into ui-all and leave the badge's last 4 points as a small open item.

## 1. The swiped page

`swipe.blood`, let go past half (360 of 600) and thrown, two films each. In the 40 stills after letting go I counted, on three rows, the pixels that are neither the plain page beneath nor the plain leaving page:

| | Stills with more than 2 such pixels in a row |
|---|--:|
| `3406e069`, four films | **0 / 0 / 0 / 0 of 40** |
| `d07d9792`, one film each way | 25 and 28 of 40 |

One or two pixels are the edge itself. The leaving page keeps its full red up to the window's right side.

## 2. The badge in `pages`

The badge is square, so what its width lacks against its height is what is cut off. Whole ways back, from the picture in which it is free of the leaving page:

| | Pictures with 2 points or more missing | Most missing |
|---|--:|--:|
| `3406e069`, unedited program, one way back | at least 8 | 4 of 40 |
| `3406e069`, window without focus, two ways back | at least 8, and 6 | 4 of 42, 4 of 41 |
| `4c2c2f58`, one way back | 14 | 18 of 46 |

"At least": in the last pictures the badge touches a tile of the list and my program cannot tell their heights apart. The 6 are 3 measured and 3 seen in an enlargement.

- It now goes almost straight to its place. In the second half of the way it swings a little further left than the edge of the place for pages: the edge is at 21 points, it comes to rest at about 25. One sees the two left corners become square and round again.
- **Turns that are interrupted are whole,** both ways, in all three films.
- At the start of the way the leaving page still covers part of the badge for 4 pictures, as before.
- The new unit test allows the badge to be up to 11.9 points left of its place, which is why it does not see this.

## 3. `pause`

Two runs of the unedited program, each beside a count of my own from its recorded frames (`pausecount.py`):

| | after a rest | after 0.3 s | after 60 ms |
|---|---|---|---|
| the program | 10, of which 10 without a time of display | 11, 0 | 11, 0 |
| the recording | 10, 10 | 11, 0 | 11, 0 |

A frame whose time is 0, the case that was counted wrongly, did not come up: it came from `BLOOD_UI_REST=tx`, which is gone. That the mend handles it is read in the source (such a frame is no longer skipped).

## Late frames, for the record

6 s a scene, new and before in turns. Others were building all evening, so of 11 such pairs only some runs were undisturbed. I count a run as undisturbed if no gap was over 16.7 ms; most of the others have about 100 late frames or more, in both builds.

| Undisturbed runs | `sheet` | `lock` | Pictures that took 7 ms or more to hand over |
|---|---|---|---|
| `3406e069`, runs 4, 5, 8, 9 | 10 / 6 / 6 / 6 | 6 / 6 / 6 / 6 | 19 / 0 / 12 / 0 of about 930 |
| `d07d9792`, runs 4, 5, 7, 8 | 6 / 6 / 6 / 6 | 6 / 6 / 6 / 6 | 0 / 12 / 0 / 0 |
| `4c2c2f58` this afternoon | 7 / 6 / 6 | 6 / 6 / 6 | 153 to 164 in every run |

The slow hand-overs that the lead frame cost are gone. A run of 12 or 13 in a row came twice with the new build and once with the one before, so I take them for the other work on the Mac; a quiet Mac would settle it.
`pages` had 1 late frame in one run; `push` and `rows` were disturbed (109 and 230) and say nothing.

## State, and what was not run

- The Mac was in use for most of the evening. The first films were made with a scratch copy whose window opens without taking the focus (`noact.diff`, two lines); the swipe, one `pages` film and `pause` were made again with the unedited program when nobody was there.
- Load 7 to 8 during the films and `pause`, 5 to 10 for the late frames in turns, 4 for `sl` and `motion`, which were disturbed all the same. For points 1 to 3 the load does not matter: they are about what is in a picture and how many there are.
- **Not run:** the toolkit's other tests, Instruments, the real app on this toolkit: 5j does not ask for them.

**Needs the owner:** nothing new. macOS asked nothing.

`render-mac-7/`: outputs and programs. `busy-*` are the late-frame runs, `busy.log` has them all in a line each.
