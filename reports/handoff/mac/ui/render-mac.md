# Smooth frames on a Mac (`render.md`, steps 1 to 4 and 6)

2026-12-26, 22:41 to 23:50 +04, the Mac session. Apple M5 Max, macOS 26.6 (25G72), Xcode 27.2's
Instruments, Apple clang 21.0.0. Toolkit: vultisig/blood `vulti/ui-render` at `be42cf28`, a new worktree. Blood: upstream
v0.0.23 built from source here, `blood 0.0.23 (#219fa5d2, store vintage #ce5d0f30)`; no std store was rebuilt.
Built-in Liquid Retina XDR display; refreshes 8.333 ms apart (120 Hz) by both programs' own times.

## Outcome

**Is Blood smoother than SwiftUI? In one scene clearly, in six they tie, and SwiftUI answers a refresh sooner.**

| Scene | Smoother | Why |
|---|---|---|
| `push` (a page slides in) | **Blood** | Swift misses 7, 8, 8 refreshes in 5.5 s; Blood none in three runs. Instruments agrees (9, 7, 6 hitches in Swift) |
| `resize` | Blood by a little, not settled | Late gaps in Instruments, Blood against Swift: 1 to 22, 19 to 21, 139 to 171. Each program varies more between rounds than the two differ |
| `busy` (50 ms stall a second) | neither | Both stall five times. Blood then shows one stale frame and jumps some 50 ms; Swift has a few more short late gaps |
| `list1000`, `list10000`, `ring`, `type`, `solid`, `glass` | tie | A steady 120 Hz in both. Exceptions: one late frame for Blood (`list1000`), one for Swift (`type`), and one bad Swift `ring` round of three in Instruments (38 late) |
| `wheel1000` | not comparable | the Swift program has no such scene |

**Did pacing help? Yes for the main thread, not for what the eye sees here.** In `wheel1000` the thread's hand-over fell from
7.9 to 0.83 ms (median) and from 8.3 to 1.1 ms (p99): cause 1 is real. But `--at-once` was just as even on the display, there
and everywhere else, and cause 2 (uneven sampling) did not show: judder is 0 with and without pacing.

**Where Blood loses:**

1. **Latency: one refresh more** in lists, `push` and `glass`. Hand-over to display is 32.1 ms in Blood; from the start of the
   commit Swift takes 24.5 ms. In 3 of the 54 scene runs that have times Blood settled at 24.4 ms by itself, with a hand-over of 0.17 ms instead of 0.8.
2. **CPU in `ring`:** 9.2 % against 6.1 %, and the window server 39 % against 27 %. Blood hands over the whole window each refresh.
3. **`type`:** the window server 40 % against 7 %. SwiftUI draws only when a letter comes; the Blood scene draws every refresh
   (it asks for a message each refresh, so this may be the benchmark and not the toolkit).
4. **After a stall** Blood's motion shows a stale position, then jumps ("A defect", below).

Blood wins on CPU in `list1000`: 11.6 % against 17.8 % (one run).

**What weakens all of this:** two system dialogs lay on the screen above both windows the whole time (below). They cover more of
Blood's window than of Swift's, and their glass must be blurred again when what is under them changes. That bears most on the
window server's CPU and perhaps on latency. A run without them is needed before those two losses are taken as final.

## 1. Apple's compiler and the tests

- **macOS: nothing to mend.** `shell_mac.m` and `metal_mac.m` pass with `-Wall -Wextra -Werror`, no output. `SwiftFrames.swift` compiled as written.
- **iOS simulator: 2 errors in `metal_mac.m`** (`render-mac/clang-ios.txt`). The simulator's Metal has no `addPresentedHandler:` and no
  `presentedTime`; a real iPhone's has both, and that build passes. New on this branch: `c41212e9` has no such call.

The mend, `render-mac/metal_mac.diff`:

```diff
         if (times) {
+#if !TARGET_OS_SIMULATOR // the simulator's Metal has no present times
             // presentedTime is 0 for a drawable that was replaced before the display took it.
             [drawable addPresentedHandler:^(id<MTLDrawable> _Nonnull d) {
                 CFTimeInterval at = d.presentedTime;
                 [times frame:frame_seq shown:at > 0.0 ? (uint64_t)llround(at * 1e9) : UINT64_MAX];
             }];
+#endif
         }
```

| Tests | As written | With the mend |
|---|---|---|
| `mac_display_link`, `mac_smoke`, `mac_shell`, `system_host` | 39 of 40 (the failure: "ios/BloodViewController.m compiles and links ...") | **40 of 40** |
| `app`, `window_host`, `pacing`, `frames`, `blur_region` | **89 of 89** | not run again |

The smoke test that asserts `frost=ok` passes.

**What was built:** `build.sh` of this branch builds in the worktree itself, not from `git archive`. `ui-frames` was built before the
mend, so all numbers are for `be42cf28` unchanged. The mend is compiled out on macOS.

## 2. The numbers

**Machine, the same for all nine runs:** 22:44 to 22:54, mains power, battery 80 %, screen not locked, nobody at the keyboard for an hour,
no thermal warning. Each line before and after a run is in `render-mac/state.txt` (names of the owner's programs taken out).

| Series | 1-minute load, lowest to highest |
|---|---|
| Blood | 2.38 to 2.84 |
| Blood `--at-once` | 2.69 to 3.40 |
| Swift | 3.03 to 4.07 |

Not idle in the strict sense: the owner's other apps were open, and one began to use most of a core at 22:50, during the
`--at-once` series, and went on to the end.

**On the screen throughout:** a keychain password dialog from earlier, and over it "claude would like to access data from other apps".
Neither was touched. Both lie above the middle of the screen, over Blood's centred window and over a corner of Swift's.

The key rows, medians of three runs, ms (median / p99 / longest). The whole table is at the end.

| Scene | Blood interval | Swift interval | Late over 8.3: Blood, at-once, Swift (three runs each) |
|---|---|---|---|
| list1000 | 8.333 / 8.333 / 8.334 | 8.333 / 8.333 / 8.333 | 1 0 0, 0 1 1, 0 0 0 |
| list10000 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 0 0 0, 0 0 0, 0 0 0 |
| wheel1000 | 8.333 / 8.333 / 8.333 | none | 0 0 0, 0 0 0, none |
| push | 8.333 / 8.333 / 8.333 | 8.333 / **16.667** / 19.377 | 0 0 0, 0 0 0, **7 8 8** |
| ring | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 0 0 0, 0 0 0, 0 0 0 |
| type | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 0 0 0, 0 0 0, 0 1 0 |
| resize | **no data** | 8.333 / 8.333 / 8.333 | no data, no data, 0 0 0 |
| busy | 8.333 / 8.333 / 58.333 | 8.333 / 8.333 / 58.333 | 5 7 6, 6 7 6, 5 5 5 |
| solid | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 0 0 0, 0 0 0, 0 0 0 |
| glass | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 0 0 0, 0 0 0, 0 0 0 |

Blood's times are the display's, Swift's its main thread's, so this table alone cannot say who is smoother; section 3 can.

**`resize` in Blood is a hole in the recorder, not a good result.** All 659 frames of every run are counted as "lost" and the intervals print as 0.
Instruments shows that the frames do reach the display. My reading: frames in a resize are presented with the window's transaction
(`presentsWithTransaction`), and Metal then reports a present time of 0, which the code takes for "never shown".

### `render.md`'s table, row by row

| Look at | Answer |
|---|---|
| first line says `(display)` | **Good**, in every scene but `resize`, which has no times |
| `interval` in `list1000`, `list10000`, `push`, `ring` | **Good.** 8.333 median and p99, `over-16.7ms` 0 in all 12; one frame at 16.667 in one `list1000` run |
| `judder` | **Good**, p99 0.000, except `busy`: p99 41.7, longest 50.0 |
| `submit` p99 with and without `--at-once` | **Real.** `wheel1000` 1.09 against 8.30. Elsewhere no difference |
| `latency` | **Not higher:** 32.13 against 32.11 in `wheel1000`. But it starts when the hand-over ends, so it leaves out the 7.9 ms that `--at-once` spends blocked. Click to display was not measured |
| `update` in `busy` | **As expected**, 50 ms once a second, with one or two long intervals. Swift the same: five of 58.3 ms |
| `glass` against `solid` | **Good.** `gpu` median 0.787 against 0.556, p99 1.053 against 0.860: under 0.25 ms more. `interval` the same |

### A defect: the frame after a slow `update` is sampled at the old time

From one more run of `busy` with `BLOOD_UI_FRAMES` (`render-mac/busy.csv`, `busy-late.txt`), typical of all five stalls:

| Frame | Step on the display | Step of the motion's clock |
|---|---:|---:|
| the one that carried the 50 ms `update` | 50.0 ms | 8.3 ms |
| the next | 8.3 ms | 50.4 ms |

So the motion stands still for one frame more than it must, then jumps. The clock seems to be read before `update` runs and not again
after it. The same with `--at-once`. Not mended here.

## 3. Instruments, the same judge for both

"Animation Hitches" exists and records macOS programs. First the run that `render.md` asks for, `list1000 push` once each: 0 hitches in Blood, 15 in Swift
(one of 125 ms while starting). **That comparison is not fair, and must not be quoted:** the hitch table follows Core Animation commits. Blood's
frames go to Metal directly and made 10 of them against Swift's 1,274. The proof is `busy`: five stalls of 50 ms, and still 0 hitches for Blood.

The table that sees both is the display's own list of swaps (`display-surface-swap`). So each scene was recorded by itself, three rounds,
Blood and Swift in turn, 60 recordings, and the gaps between swaps counted over 5.2 s (from 5.4 to 0.2 s before the end), some 620 refreshes.
`render-mac/parse.py` does the counting; `instruments.txt` has every line.

| Scene | Program | Frames on the display | Longest gap, ms | Gaps over 8.3 | Gaps over 16.7 | Hitches (ms) |
|---|---|---|---|---|---|---|
| list1000 | Blood | 621 / 621 / 621 | 16.7 / 16.7 / 16.7 | 3 / 3 / 3 | 0 / 0 / 0 | blind: 0 / 0 / 0 |
| list1000 | Swift | 620 / 621 / 621 | 16.7 / 16.7 / 16.7 | 4 / 3 / 3 | 0 / 0 / 0 | 2 (17) / 3 (25) / 3 (25) |
| list10000 | Blood | 621 / 621 / 623 | 16.7 / 16.7 / 16.7 | 3 / 3 / 1 | 0 / 0 / 0 | blind: 0 / 0 / 0 |
| list10000 | Swift | 620 / 621 / 620 | 16.7 / 16.7 / 16.7 | 4 / 3 / 4 | 0 / 0 / 0 | 3 (25) / 3 (25) / 3 (25) |
| wheel1000 | Blood | 621 / 622 / 621 | 16.7 / 16.7 / 16.7 | 3 / 2 / 3 | 0 / 0 / 0 | blind: 0 / 0 / 0 |
| wheel1000 | Blood --at-once | 621 / 621 / 622 | 16.7 / 16.7 / 16.7 | 3 / 3 / 2 | 0 / 0 / 0 | blind: 0 / 0 / 0 |
| push | Blood | 621 / 621 / 620 | 16.7 / 16.7 / 16.7 | 3 / 3 / 4 | 0 / 0 / 0 | blind: 0 / 0 / 0 |
| push | Swift | 547 / 551 / 553 | 225.0 / 225.0 / 216.7 | 13 / 11 / 10 | 4 / 4 / 4 | 9 (75) / 7 (58) / 6 (50) |
| ring | Blood | 621 / 620 / 621 | 16.7 / 16.7 / 16.7 | 3 / 4 / 3 | 0 / 0 / 0 | blind: 0 / 0 / 0 |
| ring | Swift | 622 / 621 / 586 | 16.7 / 16.7 / 16.7 | 2 / 3 / 38 | 0 / 0 / 0 | 2 (17) / 3 (25) / 38 (317) |
| type | Blood | 621 / 621 / 621 | 16.7 / 16.7 / 16.7 | 3 / 3 / 3 | 0 / 0 / 0 | blind: 0 / 0 / 0 |
| type | Swift | 97 / 88 / 88 | 75.0 / 75.0 / 75.0 | 84 / 78 / 78 | 84 / 77 / 77 | 0 (0) / 1 (17) / 0 (0) |
| resize | Blood | 623 / 604 / 484 | 16.7 / 16.7 / 16.7 | 1 / 19 / 139 | 0 / 0 / 0 | 1 (8) / 20 (167) / 141 (1175) |
| resize | Swift | 601 / 603 / 452 | 20.8 / 16.7 / 16.7 | 22 / 21 / 171 | 1 / 0 / 0 | 23 (200) / 22 (183) / 175 (1458) |
| busy | Blood | 598 / 600 / 598 | 50.0 / 50.0 / 50.0 | 8 / 9 / 8 | 6 / 5 / 6 | blind: 0 / 0 / 0 |
| busy | Swift | 587 / 598 / 585 | 58.3 / 33.3 / 58.3 | 12 / 11 / 14 | 5 / 10 / 5 | 12 (308) / 6 (258) / 13 (317) |
| solid | Blood | 622 / 621 / 621 | 16.7 / 16.7 / 16.7 | 2 / 3 / 3 | 0 / 0 / 0 | blind: 0 / 0 / 0 |
| solid | Swift | 619 / 622 / 622 | 16.7 / 16.7 / 16.7 | 5 / 2 / 2 | 0 / 0 / 0 | 3 (25) / 2 (17) / 2 (17) |
| glass | Blood | 621 / 622 / 621 | 16.7 / 16.7 / 16.7 | 3 / 2 / 3 | 0 / 0 / 0 | blind: 0 / 0 / 0 |
| glass | Swift | 620 / 621 / 620 | 16.7 / 16.7 / 16.7 | 4 / 3 / 4 | 0 / 0 / 0 | 4 (33) / 3 (25) / 4 (33) |

How to read it:

- **Two to three late gaps are in nearly every recording of both programs**, two of them at the same moment, 0.93 to 0.95 s before the end.
  Without Instruments they are not there. I take them for the recording's own cost: 3 is the floor, not a fault.
- **`push` and `type` in Swift:** long gaps are pauses in which SwiftUI draws nothing, not lateness. In `push`, four of the late gaps in each
  round are such pauses; what is left, 9, 7 and 6, is what the hitch table says too.
- **`resize`** is where the hitch table sees both, since Blood commits with the transaction there. Both had a very bad third round.
- **Load:** 3 to 7 for most recordings, but up to 50 in some of rounds 2 and 3, from the system's and the owner's processes (`instruments-state.txt`).
  The bad rounds of `resize` and of Swift's `ring` were not the ones with the high load (4 to 5).
- **What it cannot show:** the swaps are of the whole screen, so another program's drawing could hide a gap. It does not say whether
  what was shown was the right picture: Blood's stale frame in `busy` looks fine here.

**Latency from the same recordings** (`swift-latency.txt`), median ms, three rounds alike unless noted:

| Scene | Blood, hand-over to display | Swift, start of commit to display | Swift, end of commit to display |
|---|---:|---:|---:|
| list1000 | 32.1 | 24.5 | 23.6 to 24.0 |
| push | 32.1 | 24.5 | 23.2 |
| ring | 32.1 | 32.8 | 32.4 |
| glass | 32.0 | 24.5 to 24.8 | 23.6 to 23.8 |
| type | 32.1 | 24.5 to 24.6 | 19.7 to 21.1 |
| resize | 23.6 | 24.5, 24.5, 32.8 | 21.2, 21.2, 28.5 |

The two starting points are not the same event, but the difference favours Blood, so its extra refresh is real. That Blood sometimes runs a whole scene
at 24.4 ms suggests a queue that fills by one frame and never empties; I did not look for the cause.

**Not recorded: the real apps.** The queue's entry allows made-up rows only, no vault.

## 4. CPU, wake-ups, at rest

`top`, two-second samples after the first five seconds, load 2.9 to 4.3; medians. "Power" in `top` repeats the CPU figure and says nothing more.

| Scene | Runs | Blood | Window server with Blood | Swift | Window server with Swift |
|---|---:|---:|---:|---:|---:|
| ring | 3 | 9.2 % | 39.2 % | **6.1 %** | **27.1 %** |
| list1000 | 1 | **11.6 %** | **39.3 %** | 17.8 % | 46.1 % |
| type | 1 | 11.6 % | 39.9 % | 11.3 % | **7.3 %** |

Idle wake-ups: a few in ten seconds in both. `list1000` and `type` are beyond what `render.md` asks.

**At rest: good.** `sysprobe` from this branch, window open and untouched: 0.0 % in all seven ten-second samples, no idle wake-up added, 0.00 to 0.01 s of CPU
time in over a minute. The probe on `main` no longer compiles against this branch (it uses `ui.idle_ms`), so I built the probe as it was at `2c4a7765`.

## 6. Two facts

**SwiftUI's curves on this system** (`anim.txt`; the default sampled inside a running animation, `default-animation.txt`):

| Swift | Real numbers |
|---|---|
| `.default` | prints only `DefaultAnimation()`; sampled, it equals `.smooth(duration: 0.5)` to four places: `Spring { duration: 0.5, bounce: 0.0 }` |
| `.snappy(duration: 0.2)` | response 0.2, damping fraction 0.85: bounce **0.15**, as assumed |
| `.easeOut` | cubic Bézier (0, 0, 0.58, 1), as in the branch |
| `.easeInOut` | cubic Bézier (0.42, 0, 0.58, 1) |
| `.spring(response: 0.4, dampingFraction: 0.55)` | duration 0.4, bounce 0.45, as mapped |

**`NSGlassEffectView`** (macOS 26): `contentView`, `cornerRadius`, `tintColor`, `style` (`Regular` or `Clear`), and from macOS 27 `effectIsInteractive`. Only `contentView`
is sure to lie inside the glass; the order of other subviews is not promised.
**Several can share one container:** `NSGlassEffectContainerView` with `contentView` and `spacing`. It lifts the glass views above the rest of its content, merges
those closer than `spacing`, and draws like ones in one batch; at 0, the default, it batches without merging.

## Needs the owner

1. **Answer or close the two dialogs on the screen.** Then the latency and window-server figures should be taken once more: about 15 minutes, nobody needed.
2. **Step 5**, all but a first look at point 4: dragging the window's edge, the trackpad beside `--at-once`, sharp text after a slide, Reduce transparency, and
   whether the Swift app's own bars and sheets are glass.

For point 4 I took one picture of each window (kept out of the repository). Blood's glass is brighter and greyer, with a thick light band inside its rim, and smears what is
under it into a glow. Apple's is nearly as dark as the page, with a hairline rim, and the row under it stays recognisable. Blood's label is at the left
where Swift's is centred, and Blood's window has no title bar, so its bar lies under the window's buttons. The tint is for a person to judge.

## Not run

- The real apps, and step 5, as above.
- `broken.py`: not among the steps.
- A run without the dialogs, and the released Blood binary.
- Click-to-display time for either program.

## Left on the Mac

Worktree `/Users/dev/Dev/Vulti/blood-fork-wt/ui-render` with the two mended lines uncommitted. Programs, traces and pictures in the scratch folder (temporary).
No process and no window of mine is left. A first attempt at the 60 recordings ran twice at once by my mistake; it was stopped and its files deleted.

## The whole table

Three values are median / p99 / longest, in ms. The last column is the median of the three runs, value by value. "Lost" and the zeros of Blood's `resize`: see section 2.

**list1000**

| Program | Measure | Run 1 | Run 2 | Run 3 | Median |
|---|---|---|---|---|---|
| Blood | frames | 661 | 661 | 660 | 661 |
| Blood | lost | 0 | 0 | 0 | 0 |
| Blood | intervals | 656 | 657 | 655 | 656 |
| Blood | src | display | display | display | display |
| Blood | over-8.3 | 1 | 0 | 0 | 0 |
| Blood | over-16.7 | 0 | 0 | 0 | 0 |
| Blood | interval | 8.333 / 8.333 / 16.667 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.334 | 8.333 / 8.333 / 8.334 |
| Blood | judder | 0.000 / 0.000 / 8.333 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 |
| Blood | latency | 31.920 / 32.423 / 33.105 | 24.439 / 24.748 / 24.874 | 32.146 / 32.344 / 32.433 | 31.920 / 32.344 / 32.433 |
| Blood | work | 0.875 / 1.238 / 1.296 | 0.376 / 0.691 / 0.788 | 1.009 / 1.302 / 1.444 | 0.875 / 1.238 / 1.296 |
| Blood | update | 0.008 / 0.020 / 0.021 | 0.009 / 0.021 / 0.025 | 0.008 / 0.021 / 0.022 | 0.008 / 0.021 / 0.022 |
| Blood | draw | 0.044 / 0.055 / 0.075 | 0.044 / 0.055 / 0.057 | 0.044 / 0.056 / 0.058 | 0.044 / 0.055 / 0.058 |
| Blood | layout | 0.108 / 0.303 / 0.363 | 0.107 / 0.353 / 0.412 | 0.108 / 0.330 / 0.445 | 0.108 / 0.330 / 0.412 |
| Blood | encode | 0.031 / 0.037 / 0.063 | 0.030 / 0.038 / 0.041 | 0.031 / 0.037 / 0.045 | 0.031 / 0.037 / 0.045 |
| Blood | submit | 0.699 / 1.044 / 1.098 | 0.174 / 0.403 / 0.518 | 0.804 / 1.090 / 1.370 | 0.699 / 1.044 / 1.098 |
| Blood | gpu | 0.381 / 0.498 / 0.599 | 0.381 / 0.388 / 0.390 | 0.382 / 0.502 / 0.593 | 0.381 / 0.498 / 0.593 |
| Blood | allocs most/frames | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| Blood --at-once | frames | 661 | 661 | 660 | 661 |
| Blood --at-once | lost | 0 | 0 | 0 | 0 |
| Blood --at-once | intervals | 657 | 656 | 655 | 656 |
| Blood --at-once | src | display | display | display | display |
| Blood --at-once | over-8.3 | 0 | 1 | 1 | 1 |
| Blood --at-once | over-16.7 | 0 | 0 | 0 | 0 |
| Blood --at-once | interval | 8.333 / 8.333 / 8.338 | 8.333 / 8.333 / 16.667 | 8.333 / 8.333 / 16.667 | 8.333 / 8.333 / 16.667 |
| Blood --at-once | judder | 0.000 / 0.000 / 0.005 | 0.000 / 0.000 / 8.333 | 0.000 / 0.000 / 8.333 | 0.000 / 0.000 / 8.333 |
| Blood --at-once | latency | 24.455 / 24.771 / 24.834 | 31.945 / 32.423 / 33.052 | 31.843 / 32.363 / 33.114 | 31.843 / 32.363 / 33.052 |
| Blood --at-once | work | 0.369 / 0.737 / 0.789 | 0.864 / 1.240 / 1.312 | 0.895 / 1.294 / 1.492 | 0.864 / 1.240 / 1.312 |
| Blood --at-once | update | 0.008 / 0.020 / 0.028 | 0.008 / 0.020 / 0.022 | 0.010 / 0.020 / 0.031 | 0.008 / 0.020 / 0.028 |
| Blood --at-once | draw | 0.045 / 0.056 / 0.069 | 0.044 / 0.056 / 0.059 | 0.044 / 0.056 / 0.063 | 0.044 / 0.056 / 0.063 |
| Blood --at-once | layout | 0.106 / 0.351 / 0.411 | 0.107 / 0.320 / 0.347 | 0.112 / 0.336 / 0.395 | 0.107 / 0.336 / 0.395 |
| Blood --at-once | encode | 0.030 / 0.037 / 0.041 | 0.031 / 0.038 / 0.041 | 0.031 / 0.039 / 0.046 | 0.031 / 0.038 / 0.041 |
| Blood --at-once | submit | 0.165 / 0.435 / 0.524 | 0.699 / 1.032 / 1.199 | 0.710 / 1.089 / 1.277 | 0.699 / 1.032 / 1.199 |
| Blood --at-once | gpu | 0.382 / 0.388 / 0.390 | 0.381 / 0.504 / 0.599 | 0.381 / 0.498 / 0.581 | 0.381 / 0.498 / 0.581 |
| Blood --at-once | allocs most/frames | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| Swift | frames | 661 | 660 | 660 | 660 |
| Swift | lost | 0 | 0 | 0 | 0 |
| Swift | intervals | 660 | 659 | 659 | 659 |
| Swift | src | main thread | main thread | main thread | main thread |
| Swift | over-8.3 | 0 | 0 | 0 | 0 |
| Swift | over-16.7 | 0 | 0 | 0 | 0 |
| Swift | interval | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 |
| Swift | callback-late | 0.507 / 0.533 / 0.541 | 0.423 / 0.446 / 3.329 | 0.504 / 0.534 / 1.519 | 0.504 / 0.533 / 1.519 |

**list10000**

| Program | Measure | Run 1 | Run 2 | Run 3 | Median |
|---|---|---|---|---|---|
| Blood | frames | 660 | 660 | 660 | 660 |
| Blood | lost | 0 | 0 | 0 | 0 |
| Blood | intervals | 655 | 655 | 655 | 655 |
| Blood | src | display | display | display | display |
| Blood | over-8.3 | 0 | 0 | 0 | 0 |
| Blood | over-16.7 | 0 | 0 | 0 | 0 |
| Blood | interval | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 |
| Blood | judder | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 |
| Blood | latency | 32.105 / 32.331 / 32.456 | 32.160 / 32.351 / 32.407 | 32.171 / 32.371 / 32.459 | 32.160 / 32.351 / 32.456 |
| Blood | work | 1.037 / 1.334 / 1.512 | 0.995 / 1.324 / 1.558 | 0.989 / 1.252 / 1.352 | 0.995 / 1.324 / 1.512 |
| Blood | update | 0.010 / 0.020 / 0.025 | 0.009 / 0.021 / 0.023 | 0.008 / 0.021 / 0.024 | 0.009 / 0.021 / 0.024 |
| Blood | draw | 0.045 / 0.056 / 0.072 | 0.045 / 0.056 / 0.072 | 0.045 / 0.056 / 0.059 | 0.045 / 0.056 / 0.072 |
| Blood | layout | 0.112 / 0.333 / 0.403 | 0.109 / 0.321 / 0.414 | 0.107 / 0.312 / 0.330 | 0.109 / 0.321 / 0.403 |
| Blood | encode | 0.032 / 0.037 / 0.055 | 0.030 / 0.040 / 0.044 | 0.031 / 0.038 / 0.047 | 0.031 / 0.038 / 0.047 |
| Blood | submit | 0.828 / 1.119 / 1.248 | 0.794 / 1.107 / 1.394 | 0.786 / 1.068 / 1.150 | 0.794 / 1.107 / 1.248 |
| Blood | gpu | 0.381 / 0.498 / 0.595 | 0.382 / 0.503 / 0.597 | 0.381 / 0.502 / 0.632 | 0.381 / 0.502 / 0.597 |
| Blood | allocs most/frames | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| Blood --at-once | frames | 660 | 660 | 661 | 660 |
| Blood --at-once | lost | 0 | 0 | 0 | 0 |
| Blood --at-once | intervals | 656 | 655 | 656 | 656 |
| Blood --at-once | src | display | display | display | display |
| Blood --at-once | over-8.3 | 0 | 0 | 0 | 0 |
| Blood --at-once | over-16.7 | 0 | 0 | 0 | 0 |
| Blood --at-once | interval | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 |
| Blood --at-once | judder | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 |
| Blood --at-once | latency | 32.120 / 32.331 / 32.413 | 32.160 / 32.346 / 32.419 | 32.094 / 32.357 / 32.554 | 32.120 / 32.346 / 32.419 |
| Blood --at-once | work | 1.030 / 1.300 / 1.752 | 0.998 / 1.201 / 1.330 | 1.041 / 1.341 / 1.602 | 1.030 / 1.300 / 1.602 |
| Blood --at-once | update | 0.010 / 0.022 / 0.027 | 0.008 / 0.021 / 0.029 | 0.010 / 0.021 / 0.023 | 0.010 / 0.021 / 0.027 |
| Blood --at-once | draw | 0.045 / 0.057 / 0.058 | 0.045 / 0.056 / 0.062 | 0.044 / 0.055 / 0.058 | 0.045 / 0.056 / 0.058 |
| Blood --at-once | layout | 0.112 / 0.309 / 0.395 | 0.107 / 0.317 / 0.348 | 0.112 / 0.314 / 0.384 | 0.112 / 0.314 / 0.384 |
| Blood --at-once | encode | 0.031 / 0.039 / 0.044 | 0.030 / 0.038 / 0.043 | 0.032 / 0.040 / 0.045 | 0.031 / 0.039 / 0.044 |
| Blood --at-once | submit | 0.823 / 1.096 / 1.470 | 0.794 / 1.008 / 1.134 | 0.834 / 1.111 / 1.383 | 0.823 / 1.096 / 1.383 |
| Blood --at-once | gpu | 0.381 / 0.505 / 0.599 | 0.381 / 0.495 / 0.596 | 0.381 / 0.506 / 0.583 | 0.381 / 0.505 / 0.596 |
| Blood --at-once | allocs most/frames | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| Swift | frames | 661 | 661 | 661 | 661 |
| Swift | lost | 0 | 0 | 0 | 0 |
| Swift | intervals | 660 | 660 | 660 | 660 |
| Swift | src | main thread | main thread | main thread | main thread |
| Swift | over-8.3 | 0 | 0 | 0 | 0 |
| Swift | over-16.7 | 0 | 0 | 0 | 0 |
| Swift | interval | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 |
| Swift | callback-late | 0.478 / 0.499 / 0.541 | 0.392 / 0.419 / 1.545 | 0.471 / 0.491 / 1.110 | 0.471 / 0.491 / 1.110 |

**wheel1000**

| Program | Measure | Run 1 | Run 2 | Run 3 | Median |
|---|---|---|---|---|---|
| Blood | frames | 661 | 661 | 660 | 661 |
| Blood | lost | 0 | 0 | 0 | 0 |
| Blood | intervals | 656 | 656 | 656 | 656 |
| Blood | src | display | display | display | display |
| Blood | over-8.3 | 0 | 0 | 0 | 0 |
| Blood | over-16.7 | 0 | 0 | 0 | 0 |
| Blood | interval | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.334 | 8.333 / 8.333 / 8.333 |
| Blood | judder | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 |
| Blood | latency | 32.145 / 32.399 / 32.436 | 32.128 / 32.361 / 32.455 | 24.428 / 24.657 / 24.861 | 32.128 / 32.361 / 32.436 |
| Blood | work | 1.129 / 1.388 / 1.615 | 1.133 / 1.431 / 1.491 | 0.478 / 0.768 / 0.925 | 1.129 / 1.388 / 1.491 |
| Blood | update | 0.025 / 0.044 / 0.052 | 0.026 / 0.046 / 0.051 | 0.023 / 0.039 / 0.054 | 0.025 / 0.044 / 0.052 |
| Blood | draw | 0.103 / 0.123 / 0.152 | 0.108 / 0.123 / 0.135 | 0.103 / 0.120 / 0.125 | 0.103 / 0.123 / 0.135 |
| Blood | layout | 0.129 / 0.332 / 0.423 | 0.131 / 0.371 / 0.417 | 0.127 / 0.350 / 0.425 | 0.129 / 0.350 / 0.423 |
| Blood | encode | 0.033 / 0.039 / 0.049 | 0.033 / 0.041 / 0.045 | 0.033 / 0.043 / 0.049 | 0.033 / 0.041 / 0.049 |
| Blood | submit | 0.829 / 1.091 / 1.186 | 0.833 / 1.111 / 1.191 | 0.180 / 0.395 / 0.479 | 0.829 / 1.091 / 1.186 |
| Blood | gpu | 0.409 / 0.536 / 0.625 | 0.409 / 0.530 / 0.534 | 0.409 / 0.415 / 0.416 | 0.409 / 0.530 / 0.534 |
| Blood | allocs most/frames | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| Blood --at-once | frames | 663 | 663 | 663 | 663 |
| Blood --at-once | lost | 0 | 0 | 0 | 0 |
| Blood --at-once | intervals | 658 | 658 | 658 | 658 |
| Blood --at-once | src | display | display | display | display |
| Blood --at-once | over-8.3 | 0 | 0 | 0 | 0 |
| Blood --at-once | over-16.7 | 0 | 0 | 0 | 0 |
| Blood --at-once | interval | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 |
| Blood --at-once | judder | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 |
| Blood --at-once | latency | 32.159 / 32.352 / 32.417 | 32.106 / 32.331 / 32.413 | 32.029 / 32.368 / 32.528 | 32.106 / 32.352 / 32.417 |
| Blood --at-once | work | 8.177 / 8.470 / 8.702 | 8.174 / 8.493 / 8.835 | 8.155 / 8.611 / 8.731 | 8.174 / 8.493 / 8.731 |
| Blood --at-once | update | 0.027 / 0.045 / 0.048 | 0.030 / 0.047 / 0.052 | 0.031 / 0.044 / 0.049 | 0.030 / 0.045 / 0.049 |
| Blood --at-once | draw | 0.100 / 0.114 / 0.118 | 0.100 / 0.114 / 0.120 | 0.102 / 0.114 / 0.129 | 0.100 / 0.114 / 0.120 |
| Blood --at-once | layout | 0.119 / 0.309 / 0.352 | 0.120 / 0.347 / 0.379 | 0.124 / 0.341 / 0.394 | 0.120 / 0.341 / 0.379 |
| Blood --at-once | encode | 0.033 / 0.042 / 0.050 | 0.033 / 0.042 / 0.045 | 0.034 / 0.041 / 0.057 | 0.033 / 0.042 / 0.050 |
| Blood --at-once | submit | 7.894 / 8.298 / 8.497 | 7.885 / 8.281 / 8.655 | 7.862 / 8.402 / 8.608 | 7.885 / 8.298 / 8.608 |
| Blood --at-once | gpu | 0.409 / 0.533 / 0.656 | 0.410 / 0.536 / 0.628 | 0.408 / 0.530 / 0.622 | 0.409 / 0.533 / 0.628 |
| Blood --at-once | allocs most/frames | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| Swift | no such scene | | | | |

**push**

| Program | Measure | Run 1 | Run 2 | Run 3 | Median |
|---|---|---|---|---|---|
| Blood | frames | 660 | 661 | 661 | 661 |
| Blood | lost | 0 | 0 | 0 | 0 |
| Blood | intervals | 655 | 656 | 656 | 656 |
| Blood | src | display | display | display | display |
| Blood | over-8.3 | 0 | 0 | 0 | 0 |
| Blood | over-16.7 | 0 | 0 | 0 | 0 |
| Blood | interval | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.335 | 8.333 / 8.333 / 8.333 |
| Blood | judder | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.002 | 0.000 / 0.000 / 0.000 |
| Blood | latency | 32.157 / 32.362 / 32.493 | 32.173 / 32.372 / 32.388 | 32.157 / 32.321 / 32.415 | 32.157 / 32.362 / 32.415 |
| Blood | work | 1.008 / 1.274 / 1.528 | 0.987 / 1.186 / 1.884 | 0.997 / 1.277 / 1.784 | 0.997 / 1.274 / 1.784 |
| Blood | update | 0.007 / 0.019 / 0.021 | 0.007 / 0.021 / 0.023 | 0.007 / 0.020 / 0.027 | 0.007 / 0.020 / 0.023 |
| Blood | draw | 0.068 / 0.077 / 0.084 | 0.066 / 0.078 / 0.083 | 0.066 / 0.077 / 0.081 | 0.066 / 0.077 / 0.083 |
| Blood | layout | 0.134 / 0.271 / 0.399 | 0.132 / 0.312 / 0.513 | 0.131 / 0.218 / 0.494 | 0.132 / 0.271 / 0.494 |
| Blood | encode | 0.051 / 0.061 / 0.065 | 0.050 / 0.060 / 0.074 | 0.051 / 0.062 / 0.064 | 0.051 / 0.061 / 0.065 |
| Blood | submit | 0.757 / 1.041 / 1.291 | 0.739 / 1.002 / 1.229 | 0.757 / 1.044 / 1.161 | 0.757 / 1.041 / 1.229 |
| Blood | gpu | 0.579 / 0.815 / 1.099 | 0.584 / 0.825 / 1.123 | 0.589 / 0.818 / 1.128 | 0.584 / 0.818 / 1.123 |
| Blood | allocs most/frames | 6 / 2 | 6 / 2 | 6 / 2 | 6 / 2 |
| Blood --at-once | frames | 661 | 661 | 661 | 661 |
| Blood --at-once | lost | 0 | 0 | 0 | 0 |
| Blood --at-once | intervals | 656 | 656 | 656 | 656 |
| Blood --at-once | src | display | display | display | display |
| Blood --at-once | over-8.3 | 0 | 0 | 0 | 0 |
| Blood --at-once | over-16.7 | 0 | 0 | 0 | 0 |
| Blood --at-once | interval | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.334 | 8.333 / 8.333 / 8.333 |
| Blood --at-once | judder | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 |
| Blood --at-once | latency | 32.140 / 32.323 / 32.398 | 32.175 / 32.344 / 32.420 | 32.068 / 32.403 / 32.576 | 32.140 / 32.344 / 32.420 |
| Blood --at-once | work | 1.017 / 1.320 / 1.789 | 0.987 / 1.201 / 1.889 | 1.059 / 1.357 / 1.846 | 1.017 / 1.320 / 1.846 |
| Blood --at-once | update | 0.008 / 0.020 / 0.022 | 0.007 / 0.020 / 0.021 | 0.009 / 0.019 / 0.023 | 0.008 / 0.020 / 0.022 |
| Blood --at-once | draw | 0.067 / 0.077 / 0.105 | 0.067 / 0.077 / 0.079 | 0.065 / 0.077 / 0.082 | 0.067 / 0.077 / 0.082 |
| Blood --at-once | layout | 0.136 / 0.278 / 0.455 | 0.131 / 0.304 / 0.462 | 0.138 / 0.265 / 0.482 | 0.136 / 0.278 / 0.462 |
| Blood --at-once | encode | 0.051 / 0.062 / 0.067 | 0.050 / 0.060 / 0.061 | 0.052 / 0.065 / 0.079 | 0.051 / 0.062 / 0.067 |
| Blood --at-once | submit | 0.768 / 1.116 / 1.275 | 0.738 / 0.964 / 1.293 | 0.803 / 1.163 / 1.225 | 0.768 / 1.116 / 1.275 |
| Blood --at-once | gpu | 0.580 / 0.820 / 1.118 | 0.580 / 0.823 / 1.112 | 0.578 / 0.889 / 1.117 | 0.580 / 0.823 / 1.117 |
| Blood --at-once | allocs most/frames | 6 / 2 | 6 / 2 | 6 / 2 | 6 / 2 |
| Swift | frames | 654 | 652 | 653 | 653 |
| Swift | lost | 0 | 0 | 0 | 0 |
| Swift | intervals | 653 | 651 | 652 | 652 |
| Swift | src | main thread | main thread | main thread | main thread |
| Swift | over-8.3 | 7 | 8 | 8 | 8 |
| Swift | over-16.7 | 0 | 1 | 1 | 1 |
| Swift | interval | 8.333 / 16.667 / 16.992 | 8.333 / 16.667 / 25.000 | 8.333 / 16.667 / 19.377 | 8.333 / 16.667 / 19.377 |
| Swift | callback-late | 0.513 / 0.542 / 0.563 | 0.512 / 0.543 / 0.559 | 0.511 / 0.537 / 6.179 | 0.512 / 0.542 / 0.563 |

**ring**

| Program | Measure | Run 1 | Run 2 | Run 3 | Median |
|---|---|---|---|---|---|
| Blood | frames | 661 | 661 | 661 | 661 |
| Blood | lost | 0 | 0 | 0 | 0 |
| Blood | intervals | 656 | 656 | 656 | 656 |
| Blood | src | display | display | display | display |
| Blood | over-8.3 | 0 | 0 | 0 | 0 |
| Blood | over-16.7 | 0 | 0 | 0 | 0 |
| Blood | interval | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 |
| Blood | judder | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 |
| Blood | latency | 32.167 / 32.364 / 32.443 | 32.186 / 32.390 / 32.492 | 32.196 / 32.346 / 32.399 | 32.186 / 32.364 / 32.443 |
| Blood | work | 1.008 / 1.309 / 1.398 | 0.998 / 1.231 / 1.351 | 0.985 / 1.264 / 1.363 | 0.998 / 1.264 / 1.363 |
| Blood | update | 0.004 / 0.015 / 0.018 | 0.004 / 0.016 / 0.017 | 0.004 / 0.015 / 0.017 | 0.004 / 0.015 / 0.017 |
| Blood | draw | 0.000 / 0.000 / 0.036 | 0.000 / 0.000 / 0.027 | 0.000 / 0.000 / 0.035 | 0.000 / 0.000 / 0.035 |
| Blood | layout | 0.012 / 0.026 / 0.192 | 0.011 / 0.028 / 0.193 | 0.011 / 0.025 / 0.195 | 0.011 / 0.026 / 0.193 |
| Blood | encode | 0.007 / 0.018 / 0.019 | 0.007 / 0.017 / 0.020 | 0.007 / 0.018 / 0.020 | 0.007 / 0.018 / 0.020 |
| Blood | submit | 0.983 / 1.266 / 1.355 | 0.975 / 1.179 / 1.315 | 0.960 / 1.229 / 1.329 | 0.975 / 1.229 / 1.329 |
| Blood | gpu | 0.348 / 0.469 / 0.577 | 0.348 / 0.473 / 0.558 | 0.348 / 0.470 / 0.556 | 0.348 / 0.470 / 0.558 |
| Blood | allocs most/frames | 1 / 1 | 1 / 1 | 1 / 1 | 1 / 1 |
| Blood --at-once | frames | 660 | 661 | 661 | 661 |
| Blood --at-once | lost | 0 | 0 | 0 | 0 |
| Blood --at-once | intervals | 655 | 656 | 656 | 656 |
| Blood --at-once | src | display | display | display | display |
| Blood --at-once | over-8.3 | 0 | 0 | 0 | 0 |
| Blood --at-once | over-16.7 | 0 | 0 | 0 | 0 |
| Blood --at-once | interval | 8.333 / 8.333 / 8.334 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 |
| Blood --at-once | judder | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 |
| Blood --at-once | latency | 32.180 / 32.367 / 32.394 | 32.170 / 32.343 / 32.409 | 32.078 / 32.332 / 32.505 | 32.170 / 32.343 / 32.409 |
| Blood --at-once | work | 0.992 / 1.198 / 1.350 | 1.005 / 1.264 / 1.350 | 1.064 / 1.316 / 1.398 | 1.005 / 1.264 / 1.350 |
| Blood --at-once | update | 0.004 / 0.015 / 0.017 | 0.004 / 0.015 / 0.017 | 0.005 / 0.015 / 0.020 | 0.004 / 0.015 / 0.017 |
| Blood --at-once | draw | 0.000 / 0.000 / 0.024 | 0.000 / 0.000 / 0.037 | 0.000 / 0.000 / 0.027 | 0.000 / 0.000 / 0.027 |
| Blood --at-once | layout | 0.012 / 0.025 / 0.204 | 0.012 / 0.025 / 0.187 | 0.014 / 0.037 / 0.199 | 0.012 / 0.025 / 0.199 |
| Blood --at-once | encode | 0.007 / 0.018 / 0.019 | 0.007 / 0.018 / 0.027 | 0.009 / 0.018 / 0.019 | 0.007 / 0.018 / 0.019 |
| Blood --at-once | submit | 0.966 / 1.168 / 1.322 | 0.976 / 1.233 / 1.346 | 1.031 / 1.280 / 1.355 | 0.976 / 1.233 / 1.346 |
| Blood --at-once | gpu | 0.348 / 0.475 / 0.601 | 0.348 / 0.470 / 0.563 | 0.348 / 0.464 / 0.566 | 0.348 / 0.470 / 0.566 |
| Blood --at-once | allocs most/frames | 1 / 1 | 1 / 1 | 1 / 1 | 1 / 1 |
| Swift | frames | 660 | 661 | 660 | 660 |
| Swift | lost | 0 | 0 | 0 | 0 |
| Swift | intervals | 659 | 660 | 659 | 659 |
| Swift | src | main thread | main thread | main thread | main thread |
| Swift | over-8.3 | 0 | 0 | 0 | 0 |
| Swift | over-16.7 | 0 | 0 | 0 | 0 |
| Swift | interval | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 |
| Swift | callback-late | 0.482 / 0.503 / 0.513 | 0.480 / 0.506 / 0.548 | 0.480 / 0.499 / 0.507 | 0.480 / 0.503 / 0.513 |

**type**

| Program | Measure | Run 1 | Run 2 | Run 3 | Median |
|---|---|---|---|---|---|
| Blood | frames | 661 | 661 | 660 | 661 |
| Blood | lost | 0 | 0 | 0 | 0 |
| Blood | intervals | 656 | 656 | 655 | 656 |
| Blood | src | display | display | display | display |
| Blood | over-8.3 | 0 | 0 | 0 | 0 |
| Blood | over-16.7 | 0 | 0 | 0 | 0 |
| Blood | interval | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 |
| Blood | judder | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 |
| Blood | latency | 32.178 / 32.366 / 32.410 | 32.170 / 32.415 / 32.490 | 32.172 / 32.361 / 32.449 | 32.172 / 32.366 / 32.449 |
| Blood | work | 0.982 / 1.222 / 1.464 | 0.987 / 1.278 / 1.327 | 0.989 / 1.239 / 1.341 | 0.987 / 1.239 / 1.341 |
| Blood | update | 0.007 / 0.020 / 0.020 | 0.007 / 0.020 / 0.023 | 0.007 / 0.020 / 0.021 | 0.007 / 0.020 / 0.021 |
| Blood | draw | 0.041 / 0.051 / 0.054 | 0.040 / 0.051 / 0.053 | 0.041 / 0.051 / 0.053 | 0.041 / 0.051 / 0.053 |
| Blood | layout | 0.071 / 0.239 / 0.301 | 0.071 / 0.232 / 0.268 | 0.071 / 0.231 / 0.251 | 0.071 / 0.232 / 0.268 |
| Blood | encode | 0.028 / 0.036 / 0.038 | 0.029 / 0.034 / 0.043 | 0.029 / 0.038 / 0.045 | 0.029 / 0.036 / 0.043 |
| Blood | submit | 0.825 / 1.055 / 1.163 | 0.828 / 1.131 / 1.173 | 0.829 / 1.090 / 1.167 | 0.828 / 1.090 / 1.167 |
| Blood | gpu | 0.398 / 0.525 / 0.622 | 0.398 / 0.521 / 0.623 | 0.398 / 0.516 / 0.604 | 0.398 / 0.521 / 0.622 |
| Blood | allocs most/frames | 1 / 4 | 1 / 4 | 1 / 4 | 1 / 4 |
| Blood --at-once | frames | 661 | 661 | 661 | 661 |
| Blood --at-once | lost | 0 | 0 | 0 | 0 |
| Blood --at-once | intervals | 656 | 656 | 656 | 656 |
| Blood --at-once | src | display | display | display | display |
| Blood --at-once | over-8.3 | 0 | 0 | 0 | 0 |
| Blood --at-once | over-16.7 | 0 | 0 | 0 | 0 |
| Blood --at-once | interval | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.334 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 |
| Blood --at-once | judder | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 |
| Blood --at-once | latency | 32.161 / 32.354 / 32.401 | 32.180 / 32.368 / 32.433 | 31.981 / 32.293 / 32.549 | 32.161 / 32.354 / 32.433 |
| Blood --at-once | work | 0.999 / 1.222 / 1.530 | 0.982 / 1.268 / 1.499 | 1.122 / 1.336 / 1.434 | 0.999 / 1.268 / 1.499 |
| Blood --at-once | update | 0.008 / 0.020 / 0.022 | 0.007 / 0.021 / 0.028 | 0.010 / 0.019 / 0.029 | 0.008 / 0.020 / 0.028 |
| Blood --at-once | draw | 0.041 / 0.052 / 0.054 | 0.041 / 0.053 / 0.070 | 0.041 / 0.050 / 0.053 | 0.041 / 0.052 / 0.054 |
| Blood --at-once | layout | 0.072 / 0.224 / 0.273 | 0.069 / 0.242 / 0.259 | 0.080 / 0.272 / 0.282 | 0.072 / 0.242 / 0.273 |
| Blood --at-once | encode | 0.029 / 0.034 / 0.039 | 0.028 / 0.036 / 0.042 | 0.031 / 0.037 / 0.040 | 0.029 / 0.036 / 0.040 |
| Blood --at-once | submit | 0.838 / 1.058 / 1.368 | 0.825 / 1.083 / 1.322 | 0.943 / 1.165 / 1.306 | 0.838 / 1.083 / 1.322 |
| Blood --at-once | gpu | 0.398 / 0.521 / 0.626 | 0.398 / 0.527 / 0.617 | 0.398 / 0.513 / 0.615 | 0.398 / 0.521 / 0.617 |
| Blood --at-once | allocs most/frames | 1 / 4 | 1 / 4 | 1 / 4 | 1 / 4 |
| Swift | frames | 661 | 660 | 661 | 661 |
| Swift | lost | 0 | 0 | 0 | 0 |
| Swift | intervals | 660 | 659 | 660 | 660 |
| Swift | src | main thread | main thread | main thread | main thread |
| Swift | over-8.3 | 0 | 1 | 0 | 0 |
| Swift | over-16.7 | 0 | 1 | 0 | 0 |
| Swift | interval | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 20.830 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 |
| Swift | callback-late | 0.448 / 1.799 / 2.352 | 0.447 / 1.318 / 2.752 | 0.447 / 1.772 / 2.229 | 0.447 / 1.772 / 2.352 |

**resize**

| Program | Measure | Run 1 | Run 2 | Run 3 | Median |
|---|---|---|---|---|---|
| Blood | frames | 661 | 660 | 660 | 660 |
| Blood | lost | 660 | 659 | 659 | 659 |
| Blood | intervals | 0 | 0 | 0 | 0 |
| Blood | src | display | display | display | display |
| Blood | over-8.3 | 0 | 0 | 0 | 0 |
| Blood | over-16.7 | 0 | 0 | 0 | 0 |
| Blood | interval | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 |
| Blood | judder | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 |
| Blood | latency | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 |
| Blood | work | 3.736 / 5.534 / 11.287 | 2.386 / 3.946 / 4.272 | 2.417 / 4.036 / 7.098 | 2.417 / 4.036 / 7.098 |
| Blood | update | 0.010 / 0.018 / 0.029 | 0.008 / 0.022 / 0.032 | 0.010 / 0.024 / 0.032 | 0.010 / 0.022 / 0.032 |
| Blood | draw | 0.031 / 0.048 / 0.053 | 0.026 / 0.046 / 0.052 | 0.027 / 0.049 / 0.053 | 0.027 / 0.048 / 0.053 |
| Blood | layout | 0.070 / 0.092 / 0.101 | 0.055 / 0.086 / 0.109 | 0.059 / 0.090 / 0.099 | 0.059 / 0.090 / 0.101 |
| Blood | encode | 0.024 / 0.033 / 0.045 | 0.019 / 0.033 / 0.040 | 0.021 / 0.032 / 0.038 | 0.021 / 0.033 / 0.040 |
| Blood | submit | 3.597 / 5.401 / 11.155 | 2.278 / 3.791 / 4.199 | 2.308 / 3.898 / 6.968 | 2.308 / 3.898 / 6.968 |
| Blood | gpu | 0.695 / 0.729 / 0.746 | 0.681 / 0.726 / 0.749 | 0.688 / 0.720 / 0.748 | 0.688 / 0.726 / 0.748 |
| Blood | allocs most/frames | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| Blood --at-once | frames | 661 | 660 | 660 | 660 |
| Blood --at-once | lost | 660 | 659 | 659 | 659 |
| Blood --at-once | intervals | 0 | 0 | 0 | 0 |
| Blood --at-once | src | display | display | display | display |
| Blood --at-once | over-8.3 | 0 | 0 | 0 | 0 |
| Blood --at-once | over-16.7 | 0 | 0 | 0 | 0 |
| Blood --at-once | interval | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 |
| Blood --at-once | judder | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 |
| Blood --at-once | latency | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 |
| Blood --at-once | work | 3.718 / 5.311 / 6.096 | 2.354 / 3.321 / 3.911 | 3.593 / 4.664 / 5.556 | 3.593 / 4.664 / 5.556 |
| Blood --at-once | update | 0.010 / 0.018 / 0.029 | 0.008 / 0.021 / 0.026 | 0.010 / 0.024 / 0.027 | 0.010 / 0.021 / 0.027 |
| Blood --at-once | draw | 0.032 / 0.053 / 0.055 | 0.026 / 0.049 / 0.061 | 0.032 / 0.049 / 0.061 | 0.032 / 0.049 / 0.061 |
| Blood --at-once | layout | 0.070 / 0.094 / 0.106 | 0.055 / 0.086 / 0.097 | 0.070 / 0.095 / 0.102 | 0.070 / 0.094 / 0.102 |
| Blood --at-once | encode | 0.024 / 0.035 / 0.047 | 0.020 / 0.034 / 0.039 | 0.024 / 0.033 / 0.042 | 0.024 / 0.034 / 0.042 |
| Blood --at-once | submit | 3.580 / 5.184 / 5.973 | 2.249 / 3.223 / 3.830 | 3.452 / 4.536 / 5.405 | 3.452 / 4.536 / 5.405 |
| Blood --at-once | gpu | 0.696 / 0.738 / 0.758 | 0.687 / 0.728 / 0.753 | 0.691 / 0.724 / 0.752 | 0.691 / 0.728 / 0.753 |
| Blood --at-once | allocs most/frames | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| Swift | frames | 661 | 661 | 661 | 661 |
| Swift | lost | 0 | 0 | 0 | 0 |
| Swift | intervals | 660 | 660 | 660 | 660 |
| Swift | src | main thread | main thread | main thread | main thread |
| Swift | over-8.3 | 0 | 0 | 0 | 0 |
| Swift | over-16.7 | 0 | 0 | 0 | 0 |
| Swift | interval | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 |
| Swift | callback-late | 0.439 / 0.491 / 0.509 | 0.440 / 0.503 / 0.543 | 0.436 / 0.482 / 0.542 | 0.439 / 0.491 / 0.542 |

**busy**

| Program | Measure | Run 1 | Run 2 | Run 3 | Median |
|---|---|---|---|---|---|
| Blood | frames | 635 | 633 | 636 | 635 |
| Blood | lost | 0 | 0 | 0 | 0 |
| Blood | intervals | 634 | 632 | 635 | 634 |
| Blood | src | display | display | display | display |
| Blood | over-8.3 | 5 | 7 | 6 | 6 |
| Blood | over-16.7 | 5 | 5 | 5 | 5 |
| Blood | interval | 8.333 / 8.333 / 58.333 | 8.333 / 16.667 / 58.333 | 8.333 / 8.333 / 58.333 | 8.333 / 8.333 / 58.333 |
| Blood | judder | 0.000 / 41.667 / 50.000 | 0.000 / 41.667 / 50.000 | 0.000 / 41.667 / 50.000 | 0.000 / 41.667 / 50.000 |
| Blood | latency | 32.188 / 32.425 / 32.813 | 32.156 / 32.448 / 48.756 | 32.178 / 32.441 / 40.486 | 32.178 / 32.441 / 40.486 |
| Blood | work | 0.976 / 1.263 / 50.505 | 1.031 / 9.395 / 50.601 | 1.001 / 8.645 / 50.569 | 1.001 / 8.645 / 50.569 |
| Blood | update | 0.003 / 0.016 / 50.024 | 0.003 / 0.016 / 50.018 | 0.003 / 0.017 / 50.018 | 0.003 / 0.016 / 50.018 |
| Blood | draw | 0.000 / 0.000 / 0.018 | 0.000 / 0.000 / 0.017 | 0.000 / 0.000 / 0.018 | 0.000 / 0.000 / 0.018 |
| Blood | layout | 0.010 / 0.025 / 0.151 | 0.010 / 0.033 / 0.152 | 0.010 / 0.026 / 0.148 | 0.010 / 0.026 / 0.151 |
| Blood | encode | 0.006 / 0.018 / 0.020 | 0.006 / 0.018 / 0.022 | 0.006 / 0.018 / 0.029 | 0.006 / 0.018 / 0.022 |
| Blood | submit | 0.955 / 1.179 / 1.328 | 1.007 / 8.402 / 16.925 | 0.976 / 8.380 / 9.344 | 0.976 / 8.380 / 9.344 |
| Blood | gpu | 0.348 / 0.560 / 0.666 | 0.349 / 0.566 / 0.667 | 0.348 / 0.557 / 0.664 | 0.348 / 0.560 / 0.666 |
| Blood | allocs most/frames | 1 / 1 | 1 / 1 | 1 / 1 | 1 / 1 |
| Blood --at-once | frames | 635 | 634 | 636 | 635 |
| Blood --at-once | lost | 0 | 0 | 0 | 0 |
| Blood --at-once | intervals | 634 | 633 | 635 | 634 |
| Blood --at-once | src | display | display | display | display |
| Blood --at-once | over-8.3 | 6 | 7 | 6 | 6 |
| Blood --at-once | over-16.7 | 5 | 5 | 5 | 5 |
| Blood --at-once | interval | 8.333 / 8.333 / 58.333 | 8.333 / 16.667 / 58.333 | 8.333 / 8.333 / 58.333 | 8.333 / 8.333 / 58.333 |
| Blood --at-once | judder | 0.000 / 41.667 / 50.000 | 0.000 / 41.667 / 50.000 | 0.000 / 41.667 / 50.000 | 0.000 / 41.667 / 50.000 |
| Blood --at-once | latency | 32.180 / 32.435 / 40.890 | 32.181 / 32.469 / 40.565 | 32.094 / 32.461 / 41.084 | 32.180 / 32.461 / 40.890 |
| Blood --at-once | work | 1.009 / 8.488 / 50.542 | 1.005 / 9.372 / 50.575 | 1.064 / 8.580 / 50.562 | 1.009 / 8.580 / 50.562 |
| Blood --at-once | update | 0.003 / 0.017 / 50.012 | 0.004 / 0.015 / 50.018 | 0.004 / 0.016 / 50.019 | 0.004 / 0.016 / 50.018 |
| Blood --at-once | draw | 0.000 / 0.000 / 0.017 | 0.000 / 0.000 / 0.019 | 0.000 / 0.000 / 0.018 | 0.000 / 0.000 / 0.018 |
| Blood --at-once | layout | 0.010 / 0.025 / 0.149 | 0.010 / 0.029 / 0.150 | 0.011 / 0.026 / 0.152 | 0.010 / 0.026 / 0.150 |
| Blood --at-once | encode | 0.006 / 0.018 / 0.020 | 0.007 / 0.018 / 0.020 | 0.007 / 0.016 / 0.020 | 0.007 / 0.018 / 0.020 |
| Blood --at-once | submit | 0.986 / 8.382 / 9.229 | 0.982 / 8.362 / 16.823 | 1.037 / 8.399 / 9.389 | 0.986 / 8.382 / 9.389 |
| Blood --at-once | gpu | 0.348 / 0.569 / 0.659 | 0.348 / 0.559 / 0.670 | 0.346 / 0.479 / 0.660 | 0.348 / 0.559 / 0.660 |
| Blood --at-once | allocs most/frames | 1 / 1 | 1 / 1 | 1 / 1 | 1 / 1 |
| Swift | frames | 630 | 630 | 630 | 630 |
| Swift | lost | 0 | 0 | 0 | 0 |
| Swift | intervals | 629 | 629 | 629 | 629 |
| Swift | src | main thread | main thread | main thread | main thread |
| Swift | over-8.3 | 5 | 5 | 5 | 5 |
| Swift | over-16.7 | 5 | 5 | 5 | 5 |
| Swift | interval | 8.333 / 8.333 / 58.333 | 8.333 / 8.333 / 58.333 | 8.333 / 8.333 / 58.333 | 8.333 / 8.333 / 58.333 |
| Swift | callback-late | 0.392 / 0.411 / 0.418 | 0.392 / 0.411 / 0.427 | 0.389 / 0.410 / 0.439 | 0.392 / 0.411 / 0.427 |

**solid**

| Program | Measure | Run 1 | Run 2 | Run 3 | Median |
|---|---|---|---|---|---|
| Blood | frames | 660 | 661 | 660 | 660 |
| Blood | lost | 0 | 0 | 0 | 0 |
| Blood | intervals | 656 | 657 | 655 | 656 |
| Blood | src | display | display | display | display |
| Blood | over-8.3 | 0 | 0 | 0 | 0 |
| Blood | over-16.7 | 0 | 0 | 0 | 0 |
| Blood | interval | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 |
| Blood | judder | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 |
| Blood | latency | 32.018 / 32.246 / 32.331 | 32.031 / 32.285 / 32.336 | 32.020 / 32.305 / 32.497 | 32.020 / 32.285 / 32.336 |
| Blood | work | 1.129 / 1.352 / 1.391 | 1.131 / 1.309 / 1.397 | 1.127 / 1.420 / 1.492 | 1.129 / 1.352 / 1.397 |
| Blood | update | 0.009 / 0.022 / 0.029 | 0.010 / 0.023 / 0.026 | 0.010 / 0.023 / 0.027 | 0.010 / 0.023 / 0.027 |
| Blood | draw | 0.050 / 0.060 / 0.071 | 0.049 / 0.060 / 0.066 | 0.049 / 0.060 / 0.066 | 0.049 / 0.060 / 0.066 |
| Blood | layout | 0.120 / 0.413 / 0.479 | 0.117 / 0.415 / 0.456 | 0.122 / 0.435 / 0.473 | 0.120 / 0.415 / 0.473 |
| Blood | encode | 0.034 / 0.040 / 0.051 | 0.032 / 0.038 / 0.043 | 0.034 / 0.043 / 0.049 | 0.034 / 0.040 / 0.049 |
| Blood | submit | 0.902 / 1.134 / 1.185 | 0.912 / 1.080 / 1.179 | 0.903 / 1.191 / 1.224 | 0.903 / 1.134 / 1.185 |
| Blood | gpu | 0.555 / 0.871 / 0.893 | 0.556 / 0.860 / 0.893 | 0.556 / 0.833 / 0.883 | 0.556 / 0.860 / 0.893 |
| Blood | allocs most/frames | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| Blood --at-once | frames | 661 | 661 | 660 | 661 |
| Blood --at-once | lost | 0 | 0 | 0 | 0 |
| Blood --at-once | intervals | 656 | 656 | 655 | 656 |
| Blood --at-once | src | display | display | display | display |
| Blood --at-once | over-8.3 | 0 | 0 | 0 | 0 |
| Blood --at-once | over-16.7 | 0 | 0 | 0 | 0 |
| Blood --at-once | interval | 8.333 / 8.333 / 8.334 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 |
| Blood --at-once | judder | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 |
| Blood --at-once | latency | 32.010 / 32.293 / 32.341 | 31.985 / 32.240 / 32.286 | 31.849 / 32.213 / 32.510 | 31.985 / 32.240 / 32.341 |
| Blood --at-once | work | 1.140 / 1.458 / 1.549 | 1.152 / 1.387 / 1.644 | 1.243 / 1.523 / 1.734 | 1.152 / 1.458 / 1.644 |
| Blood --at-once | update | 0.009 / 0.022 / 0.028 | 0.010 / 0.022 / 0.032 | 0.014 / 0.023 / 0.027 | 0.010 / 0.022 / 0.028 |
| Blood --at-once | draw | 0.049 / 0.060 / 0.062 | 0.049 / 0.059 / 0.068 | 0.049 / 0.060 / 0.072 | 0.049 / 0.060 / 0.068 |
| Blood --at-once | layout | 0.121 / 0.432 / 0.477 | 0.124 / 0.424 / 0.484 | 0.131 / 0.441 / 0.492 | 0.124 / 0.432 / 0.484 |
| Blood --at-once | encode | 0.033 / 0.041 / 0.043 | 0.033 / 0.044 / 0.051 | 0.035 / 0.045 / 0.048 | 0.033 / 0.044 / 0.048 |
| Blood --at-once | submit | 0.915 / 1.187 / 1.311 | 0.926 / 1.137 / 1.417 | 1.005 / 1.271 / 1.347 | 0.926 / 1.187 / 1.347 |
| Blood --at-once | gpu | 0.556 / 0.863 / 0.901 | 0.555 / 0.856 / 0.913 | 0.553 / 0.810 / 0.895 | 0.555 / 0.856 / 0.901 |
| Blood --at-once | allocs most/frames | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| Swift | frames | 661 | 661 | 660 | 661 |
| Swift | lost | 0 | 0 | 0 | 0 |
| Swift | intervals | 660 | 660 | 659 | 660 |
| Swift | src | main thread | main thread | main thread | main thread |
| Swift | over-8.3 | 0 | 0 | 0 | 0 |
| Swift | over-16.7 | 0 | 0 | 0 | 0 |
| Swift | interval | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 |
| Swift | callback-late | 0.505 / 0.534 / 0.559 | 0.360 / 0.385 / 0.399 | 0.504 / 0.532 / 0.557 | 0.504 / 0.532 / 0.557 |

**glass**

| Program | Measure | Run 1 | Run 2 | Run 3 | Median |
|---|---|---|---|---|---|
| Blood | frames | 661 | 661 | 660 | 661 |
| Blood | lost | 0 | 0 | 0 | 0 |
| Blood | intervals | 656 | 656 | 655 | 656 |
| Blood | src | display | display | display | display |
| Blood | over-8.3 | 0 | 0 | 0 | 0 |
| Blood | over-16.7 | 0 | 0 | 0 | 0 |
| Blood | interval | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 |
| Blood | judder | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 |
| Blood | latency | 32.039 / 32.275 / 32.317 | 32.012 / 32.278 / 32.473 | 32.026 / 32.259 / 32.358 | 32.026 / 32.275 / 32.358 |
| Blood | work | 1.117 / 1.431 / 1.504 | 1.141 / 1.461 / 1.532 | 1.128 / 1.477 / 1.558 | 1.128 / 1.461 / 1.532 |
| Blood | update | 0.010 / 0.022 / 0.024 | 0.010 / 0.023 / 0.028 | 0.010 / 0.023 / 0.024 | 0.010 / 0.023 / 0.024 |
| Blood | draw | 0.051 / 0.061 / 0.081 | 0.050 / 0.062 / 0.097 | 0.051 / 0.062 / 0.063 | 0.051 / 0.062 / 0.081 |
| Blood | layout | 0.119 / 0.417 / 0.459 | 0.118 / 0.418 / 0.452 | 0.122 / 0.429 / 0.467 | 0.119 / 0.418 / 0.459 |
| Blood | encode | 0.033 / 0.045 / 0.051 | 0.032 / 0.044 / 0.049 | 0.033 / 0.045 / 0.051 | 0.033 / 0.045 / 0.051 |
| Blood | submit | 0.890 / 1.192 / 1.276 | 0.930 / 1.213 / 1.255 | 0.895 / 1.218 / 1.315 | 0.895 / 1.213 / 1.276 |
| Blood | gpu | 0.787 / 1.053 / 1.101 | 0.772 / 1.043 / 1.076 | 0.791 / 1.062 / 1.104 | 0.787 / 1.053 / 1.101 |
| Blood | allocs most/frames | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| Blood --at-once | frames | 661 | 660 | 660 | 660 |
| Blood --at-once | lost | 0 | 0 | 0 | 0 |
| Blood --at-once | intervals | 656 | 656 | 655 | 656 |
| Blood --at-once | src | display | display | display | display |
| Blood --at-once | over-8.3 | 0 | 0 | 0 | 0 |
| Blood --at-once | over-16.7 | 0 | 0 | 0 | 0 |
| Blood --at-once | interval | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.338 | 8.333 / 8.333 / 8.333 |
| Blood --at-once | judder | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.000 | 0.000 / 0.000 / 0.005 | 0.000 / 0.000 / 0.000 |
| Blood --at-once | latency | 32.003 / 32.240 / 32.364 | 31.931 / 32.282 / 32.500 | 31.896 / 32.364 / 32.526 | 31.931 / 32.282 / 32.500 |
| Blood --at-once | work | 1.148 / 1.433 / 1.622 | 1.186 / 1.569 / 1.597 | 1.203 / 1.524 / 1.570 | 1.186 / 1.524 / 1.597 |
| Blood --at-once | update | 0.010 / 0.021 / 0.026 | 0.011 / 0.022 / 0.026 | 0.012 / 0.022 / 0.031 | 0.011 / 0.022 / 0.026 |
| Blood --at-once | draw | 0.051 / 0.060 / 0.066 | 0.047 / 0.060 / 0.062 | 0.049 / 0.060 / 0.063 | 0.049 / 0.060 / 0.063 |
| Blood --at-once | layout | 0.120 / 0.433 / 0.487 | 0.123 / 0.438 / 0.499 | 0.129 / 0.441 / 0.482 | 0.123 / 0.438 / 0.487 |
| Blood --at-once | encode | 0.034 / 0.042 / 0.047 | 0.034 / 0.047 / 0.052 | 0.035 / 0.044 / 0.048 | 0.034 / 0.044 / 0.048 |
| Blood --at-once | submit | 0.922 / 1.177 / 1.369 | 0.954 / 1.275 / 1.333 | 0.967 / 1.268 / 1.307 | 0.954 / 1.268 / 1.333 |
| Blood --at-once | gpu | 0.771 / 1.038 / 1.081 | 0.754 / 1.048 / 1.090 | 0.752 / 1.036 / 1.081 | 0.754 / 1.038 / 1.081 |
| Blood --at-once | allocs most/frames | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |
| Swift | frames | 661 | 661 | 661 | 661 |
| Swift | lost | 0 | 0 | 0 | 0 |
| Swift | intervals | 660 | 660 | 660 | 660 |
| Swift | src | main thread | main thread | main thread | main thread |
| Swift | over-8.3 | 0 | 0 | 0 | 0 |
| Swift | over-16.7 | 0 | 0 | 0 | 0 |
| Swift | interval | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 | 8.333 / 8.333 / 8.333 |
| Swift | callback-late | 0.474 / 0.502 / 0.526 | 0.329 / 0.349 / 0.355 | 0.470 / 0.496 / 0.504 | 0.470 / 0.496 / 0.504 |
