# For the Mac agent: smooth frames and glass (topic render)

Toolkit: vultisig/blood `vulti/ui-render` at `5f311d57` (holds `vulti/ui-all` at `89f942cf`); for the second run go to 5b. Written without a Mac: **expect compile errors**
in `pkg/ui/mac/metal_mac.m` (class `UiFrameTimes`, the present and completion handlers), in `shell_mac.m` and in `SwiftFrames.swift`.

**The question:** is Blood faster and smoother than SwiftUI on this Mac, and did the changes help?

**Safe to run:** two programs that open a window of their own with made-up rows. No vault, network, keychain or clipboard, no system setting changed.
They write only the files named below. They take the front: leave mouse and keyboard alone, close other work, plug the Mac in.

## 1. Does Apple's compiler take it?

```sh
git clone --branch vulti/ui-render https://github.com/vultisig/blood ~/blood-render && cd ~/blood-render
for f in shell_mac metal_mac; do xcrun clang -std=c23 -fobjc-arc -Wall -Wextra -Werror -fsyntax-only pkg/ui/mac/$f.m; done   # must print nothing
blood test pkg/ui/mac_display_link_tests.blood pkg/ui/mac_smoke_tests.blood pkg/ui/mac_shell_tests.blood pkg/ui/system_host_tests.blood
blood test pkg/ui/app pkg/ui/secret_tests.blood pkg/ui/window_host_tests.blood pkg/ui/session/pacing_tests.blood pkg/ui/inspect/frames_tests.blood pkg/ui/blur_region_tests.blood
```

Send the full text of any error, with the smallest mend that compiles. `mac_smoke_tests` also covers the changed blur: "frost" must stay ok.

## 2. The numbers

```sh
cd <vulti-blood>
mac/ui-probes/render/build.sh ~/blood-render /tmp/render && cd /tmp/render
system_profiler SPDisplaysDataType | grep -iE 'resolution|refresh|hertz|main'      # which display, how many Hz
for i in 1 2 3; do ./ui-frames all; done            | tee blood.txt          # each run about 1 minute
for i in 1 2 3; do ./ui-frames --at-once all; done  | tee blood-at-once.txt  # the behaviour before
for i in 1 2 3; do ./swift-frames all; done         | tee swift.txt
```

Do it on the built-in 120 Hz display if there is one; say so if not. Each block is `name median p99 longest` in milliseconds.

| Look at | Good | If not |
|---|---|---|
| first line says `(display)` | the present times arrive | `(handed over)`: the handlers do not fire; send the output |
| `interval` in `list1000`, `list10000`, `push`, `ring` | median 8.3 at 120 Hz, p99 the same, `over-16.7ms` 0 | send `blood.txt` and step 4 |
| `judder` | p99 under 0.5 | pacing or sampling is wrong |
| `submit` p99 with and without `--at-once`, above all `wheel1000` | much lower without | cause 1 of the report is not real: say so |
| `latency` | not higher than with `--at-once` | pacing costs response |
| `update` in `busy` | 50 once a second, and one or two long intervals a second | expected; compare with Swift's `busy` |
| `glass` against `solid`: `gpu` and `interval` | under 1 ms more | glass stays off |

**What the Swift program cannot see:** its times are those of its main thread's display link, not of the display. A frame the window server shows late is
invisible in it. So also run step 3 before saying who is smoother.

## 3. The same judge for both: Instruments

```sh
xcrun xctrace list templates | grep -i -E 'hitch|animation|core animation|metal'
for p in ui-frames swift-frames; do
  xcrun xctrace record --template 'Animation Hitches' --time-limit 20s --output $p.trace --launch -- /tmp/render/$p list1000 push
done
xcrun xctrace export --input ui-frames.trace --toc        # then export the hitch table by its xpath, for both
```

The template's name and whether it supports macOS programs are from memory. If it is not there, use "Metal System Trace" and compare the
display's "Surface" track by eye, or "Time Profiler" for the main thread, and say which.

**The real apps:** the Swift experiment app with the 5,000-row test vault: record the same template while the list is scrolled by a script for 10 seconds and one entry is
opened and closed five times. For a Blood screen, start it with `BLOOD_UI_FRAMES=/tmp/x.csv`, quit with Cmd+Q, then `./ui-frames --read /tmp/x.csv`.

## 4. CPU, wake-ups and energy

```sh
./ui-frames --seconds 30 ring & sleep 5; top -l 5 -s 2 -pid $! -stats pid,cpu,idlew,power; wait     # the same with swift-frames
```

At rest: the system probe built from this branch (`sysprobe` with no argument; it uses `ui.app`), untouched for a minute: CPU 0.0 and next to no idle wake-ups.
Not `ui-smoke`: programs on `ui.run` still wake every 16 ms.

## 5. To look at (a script for the window, a person's eye for the rest)

1. Drag the window's edge while `./ui-frames --seconds 60 list1000` runs: the rows follow the width. Blank space below while it grows is expected, filled when released.
2. Scroll by trackpad: even, no lag behind the fingers compared with `--at-once`.
3. After a slide ends, the text must be sharp at once.
4. `./ui-frames --seconds 30 glass` beside `./swift-frames --seconds 30 glass`: a picture of each. What differs: rim, blur, brightness, tint over light and dark rows?
5. System Settings, Reduce transparency: does the Swift program's material turn solid? The benchmark ignores it on purpose; `ui.Backdrops` is what follows it.
6. In the Swift experiment app: do the toolbar and sheets have Apple's glass by themselves on this system? A picture of the vault list and one sheet.

7. While `./ui-frames --seconds 60 ring` turns: does a click still answer at once?

**Typing.** The secure probe prints the time for 300 letters. Run it on a build of this branch, and time the same 300 letters, posted the same way, into a SwiftUI `TextField` and
`SecureField`. Good: 0.3 s or less and no longer than SwiftUI. Over 0.6 s: send the numbers. Near 2.5 s at 120 Hz (5 s at 60 Hz): a frame goes out for each letter; say so.

## 5b. Second run: the losses of the first (about 25 minutes, the two dialogs closed first)

Build `e6f49289` (before) and the commit above (after) into two folders with `build.sh`. Everything here in turn: before, after, Swift.

1. **Compile first**, macOS and the iOS simulator. New and never compiled by Apple: `ui_frame_sig`, `shown_still_right`, the presented handler in `metal_mac.m`, six lines in `onDisplayLink:`.
2. `for i in 1 2 3; do ./ui-frames all; done` for both. Look at: `latency` (32.1 before, 24.4 after?), `unchanged` (new: in `type` some 600 of 700, in `ring` half), `judder` p99 in
   `busy` (41.7 before), `resize` (now with intervals), and **`over-8.3ms` in `push` and the lists: still 0?** A tick let pass must not show as a late frame.
3. CPU as in step 4 for `ring`, `type`, `list1000` and the new `spin`, three times each, with the window server's. `spin` after the change: the app near 0 %, `frames` about one a second,
   and `vmmap -summary` ten seconds in should read as at rest (49 MB before), not 355.
   **Look at the spinner** (new: `sys_spin_view` in `system_mac.inc`, never compiled by Apple): same place, size, colour and direction (clockwise) as with `e6f49289`; no jump, gap or double arc
   in the first tenth of a second, when a page slides in with it, or when a menu opens over it; still there after the window was hidden and shown; right size and place after a zoom, sharp after a move between a 1x and a 2x display (no such display: say so).
4. **Is every picture right?** The risk of the change is a frame wrongly held back. In `ui-smoke` and the checklist: type in a field, hover rows, open a menu, switch light and dark, resize,
   move the window to a display with another scale, let file icons and pictures load late, hide and show the window. Anything stale: say which, and try with `if (sig != 0u &&` in `metal_mac.m` made `if (false &&`.
5. **Memory:** not here; queue entry 23 (`mac/ui-probes/system/parts.sh`) does it.
6. Should `latency` stay at 32: `ui_metal_note_tick`'s neighbour `ui_drain_note` never fired. Print its three arguments for one scene and send them. As a second try set the main layer's `maximumDrawableCount` to 2.

## 5c. Third run: the faults of the second (about 20 minutes)

Before: `5f311d57` with the Mac's two imports. After: `0c65b09f` (`vulti/ui-render`, holds `vulti/ui-all` at `d494b014`). The two dialogs closed first if the owner allows it. Forecasts are in `reports/ui/render.md`, 2c.

1. **Compile**, macOS and the iOS simulator. New: `CGPathAddRelativeArc` and `strokeEnd` in `system_mac.inc`, `ui_frame_hold` in `metal_mac.m`.
2. **First hand-over of a process**, as in the second run: 60 launches, 0 double arcs wanted. In a film, for the first tenth of a second two arcs lie on each other: do they coincide? A thicker or
   darker edge, or a jump when Blood's goes: say so. Then the end of a spinner: no still arc, no gap, and the text that changed with it is right.
3. **The same for `ring`** (new): place, size, colour, round ends, direction (clockwise from the top), no jump at the hand-over or at the wrap after 30 s, the digits change each second. A full circle must
   grow from a dot, never show whole at the start. Zoom, hide and show, a menu over it.
4. `./ui-frames all` three times: late frames in **`push`** (0 or 1 wanted), and alone, `./ui-frames push`, three times. Still late: run `push` with `UI_HOLD_AWAKE_S` set to `1e9` and send both frame lists.
   In `ring` the recorder now sees about one frame a second; that is right.
5. Instruments for `ring`, `push`, `spin`: pictures a second in `ring` (120 wanted) and Swift's.
6. CPU, app and window server, for `ring`, `type`, `spin`, `push`: `type` must stay near 9 %. In `ring` the window server draws the arc itself now: more than Swift's 22.8 is a loss, say so.
7. If time is left: in `sys_spin_view` add `turn.preferredFrameRateRange = CAFrameRateRangeMake(30, 60, 60);` for spinners only and measure the window server in `spin` (22.4 before, Swift 8.6).

## 5d. Fourth run: the second and third step (about 25 minutes)

Before: `0c65b09f`. After: **`6b9e8120`** (`vulti/ui-render`, second and third step; holds `vulti/ui-all` at `e63e3896`). Forecasts: `reports/ui/render.md`, 2d and 2f. All ten points apply.

1. **Compile**, macOS, iOS simulator, iPhone SDK; `mac_smoke_tests` (it reads the atlas back, now in shared memory).
2. **Text is right:** the 34 steps of the picture probe, before against after, pixel by pixel; also many sizes and emoji, after a zoom, and `list10000` while it scrolls. Any torn, missing or speckled letter is a fault
   of the new upload: say so.
3. **Memory** ten seconds in: `ring` (362 before, about 230 wanted), `spin`, `type`, `list1000`. And `parts .. upload` of the system probe, for the first frame after a rest.
4. **Covered window:** the 8 launches with another window over all of the probe's: 0 double arcs wanted. Beside it: still 0.
5. **Hand-over film:** how far apart are the two arcs, in degrees (5.9 before)? If it is more, or the other way round, send the number.
6. `spin`: window server and pictures a second. `ring` must still show 120.
7. `./ui-frames all` twice: late frames as in the third run.

**The third step:**

8. **Dots along a wire:** the share screen while it sends, or a canvas with a line and three strokes `s0: i / 3, s1: s0 + 0.01, drift: .Slide { period_ns: 1_400_000_000 }`: three dots a third apart, before and after macOS takes them, no
   jump at the hand-over; the same along a `quad_bezier` and an arc.
9. **Glyph atlas:** a window with many letters in many sizes and with emoji, so that the atlas grows (more than some 500 different letters): no letter wrong in the frame it grows in or after. `vmmap` at rest against `7e59718b`.
10. **A shown secret:** `secret_text` in a window that gets a message a second and changes nothing: the recorder shows `unchanged`, and memory falls to that of a window at rest. Then change the secret, hide and show it, and
    change it while the window is covered: the picture must always be the new one. **A stale secret on the display is the risk of this change.**


**11. Does the first letter after a rest come late?** (about 5 minutes; nobody at the Mac.) `ui-frames pause` and `swift-frames pause`, half a minute each: three letters every three seconds, so that the first of each three follows a rest of
   2.6 s, the second 0.3 s, the third 60 ms. The scene is newer than the hash of this run and touches only the benchmark: take the one file into the worktree you build from,
   `git show 18d02464:pkg/ui/examples/frames.blood > pkg/ui/examples/frames.blood`. `SwiftFrames.swift` on main has its scene; neither was run on a Mac, and the Swift one never compiled.
   - `for i in 1 2 3; do ./ui-frames pause; done`: three lines each, `letters`, `latency` (hand-over to display: median, p99, longest), `work`, `gpu`.
   - The same judge for both: `Animation Hitches` with `--time-limit 40s` on `ui-frames pause` and on `swift-frames pause`, start of commit to display as in `lat.py`, but **sorted by the time since the commit before**: over 2 s, 0.2 to 0.4 s, under 0.1 s.
     Leave out the first two seconds.
   - Wanted: `after-rest` no later than `after-0.3s`, by less than half a refresh (4 ms). Then there is nothing to mend. If it is later: by how much, and does Swift have it too? The step from 0.3 s to 60 ms is the display waking up and belongs to neither program.

## 5e. The real app at rest (3 minutes; once the app stands on the toolkit with the countdown)

Test vault only. Start the app with `BLOOD_UI_FRAMES=/tmp/x.csv`, open a login with a one-time code, take the hands off for a minute, quit with Cmd+Q; again with its password shown. In the file, column `shown_ns` 18446744073709551614 means "nothing new,
not handed over". Count the others after the first five seconds: 2 or 3 wanted, at the code's changes. More: the times of the first ten, in seconds from one to the next. `vmmap -summary` twenty seconds in: as at rest. The file holds times and
counts, no text.

## 6. Two facts to read for me

- `print(SwiftUI.Animation.default, Animation.snappy(duration: 0.2), Animation.easeOut(duration: 0.2))` in a small Swift program: the default's and snappy's real numbers.
- `grep -n -A30 'NSGlassEffectView' $(xcrun --show-sdk-path)/System/Library/Frameworks/AppKit.framework/Headers/NSGlassEffectView.h`: the public properties and
  whether several can share one container.

## Report

`reports/handoff/mac/ui/render-mac.md`, with the text files under `render-mac/`: the display and its Hz, the three runs' tables, what compiled only after a mend, and a plain
answer to the question at the top. A case where Swift is better is the most useful result.

## 5f. Motion (branch `vulti/ui-motion`, `5bdff386`; after entry 50, not in its place)

Motion itself has no Objective-C of its own; the branch also holds `vulti/ui-system` c2c29570, which has. What only a Mac can say:

1. `blood build ui.frames.main --release -o ui-frames`, then `./ui-frames --seconds 6 push pages sheet rows lock` three times, hands off. **Bar: 0 or 1 late frames in each scene.** Send the whole output.
2. `BLOOD_UI_FRAMES` as in 5a while looking at `pages`: does the badge of the third row travel without a flicker, are the old page's words sharp as they go, does anything jump where the third turn interrupts?
3. System settings, "Reduce motion" on: the pages fade where they stand, no travel.
4. `lock`: take the screen at 60 frames a second and look at the first three frames after the list goes: one plain box, no letter and no row.
5. Memory a second and a half after the last frame of `pages`: back where `push` ends?
6. A password shown with `v.secret_text`: its letters look and stand as before. Their runs are now marked as a secret's, so the host sets each anew at every frame it draws. What that costs (the two scenes are in `a425c6c2`, not in `5bdff386`): `./ui-frames --seconds 6 letters secret`, three times. Same page, 64 characters, plain and secret; send both `work`, `submit` and the late frames.

## 5g. The start with Metal on another thread (`BLOOD_UI_METAL_EARLY=1`; `vulti/ui-motion` `a425c6c2`)

Off unless that variable is `1`. Never compiled on a Mac: only the thread's own part of `metal_mac.m` was type-checked, against hand-written stubs (`mac/ui-probes/render/check-early.sh`).

1. Does it build? Then the toolkit's Mac tests, with and without the variable.
2. The same program ten times each way, `BLOOD_UI_START=1` set in both, one after the other in turn, so that nothing else tells them apart. Compare `Metal: the first pipeline` or `the page's view`, `first frame: the other pipelines`, and `the window is ordered front`. With the variable new steps appear: `Metal: begun on another thread`, `beside: the device`, `beside: a page's other pipelines`.
3. The same under a name never run before (as `sysprobe start` does), three times each way: there the pipelines are slow and the gain should be largest.
4. Memory at rest after ten seconds, both ways: it makes up to four pipelines that a page may not need.
5. Open a second window, and close the first within its first second: no crash, both draw.

**It is worth keeping if the window comes 5 ms or more sooner in the middle of ten.** Below that I take it out again.

## 5h. Swipe back and VoiceOver (`vulti/ui-motion` `c7b92f6f`)

No scene plays a swipe: it takes two fingers, in any program that uses `v.pages_back`.

1. Slowly to the right: the page stays under the fingers, no jump at the start beyond some 6 points. Back to the left without letting go. Let go before half, after half, and with a flick.
2. Let go and catch it again at once.
3. A list in the page still scrolls up and down, also when the fingers go a little askew.
4. With VoiceOver, on a change of page: is the new page read at once, does the frame round the item lie where the item comes to rest, and does it bother that it is there up to 0.7 s before the item is?

## 5i. After the fifth run: what to run again (`vulti/ui-motion` `4c2c2f58`)

Compare with `d07d9792` where it says "before". No figure below was measured by me; the causes of 1 and 4 are read from your recordings and the code.

| | What was wrong | What changed | Run | Wanted |
|---|---|---|---|---|
| 1 | `sheet`, `lock`: 6 late frames each, always the second picture after a rest | Your files show it: the first picture after a rest is on the display 2 refreshes after its time, those of a stream 3. The second frame now goes out at once behind the first, for half a refresh later | `./ui-frames --seconds 6 push pages sheet rows lock`, three times | 0 or 1 in each |
| 2 | A page swiped away turned see-through, a darker strip at the right | A page with an opaque ground stays opaque and goes out at the edge | `swipe.blood` again, let go past half | no mixing of the two, no strip |
| 3 | A frame that got no drawable was not drawn again | It comes again by itself after 16 ms, then more slowly. This may be the old text while another window comes and goes: not proved | `mac_smoke_tests`; the film "another window comes and goes", two films, now and before | 9 of 9; no old text beyond 60 ms |
| 4 | Double arc in a covered window | The frame without the arc goes with the window's transaction, not through the queue | `covered`, 8 launches | 0 of 8. If it is still 8, leave it: nobody sees it, and I take the change out |
| 5 | The badge in `pages` was cut off at the page's left edge | It is cut off only by the window's place for pages. The leaving page may still cover it for a moment | look at 8 pictures | not cut off |

**6. The first letter after a rest: a trial, no mend yet.** I do not know the cause. Three programs' worth of one binary, Instruments, three recordings each, `ui-frames pause`:

- as it is; `BLOOD_UI_REST=tx` (the first frame after a second of rest goes with the window's transaction); `BLOOD_UI_REST=keep` (the layer keeps its pictures while at rest).
- For each: after-rest, 0.3 s and 60 ms, and the memory 5 s after the last letter. `keep` will cost memory at rest, so it only tells where the time goes.
- `ui-frames pause` now counts the letters for which Metal names no time of display, instead of leaving them out. Their latency only Instruments tells.

**7. Nothing to do:** `motion.sh broken` misses "forgets-too-late" on a Mac because the test that notices it searches the process's own memory, which it does on Linux only; there all 8 are noticed.

## 5j. One thing to look at again (`vulti/ui-motion-2` `3406e069`, on `vulti/ui-all` a280c9a6)

5i is done (`render-mac-6.md`). This branch has its points 2, 3 and 5 only; the lead frame, the covered arc's second attempt and `BLOOD_UI_REST` are out.

- **The badge in `pages`, on the way back:** whole all the way, in 8 pictures. It followed the list, which itself was still off to the left; now it goes straight to where it will stand.
- `sheet` and `lock` once: 6 late frames as in `d07d9792`, and **no** run of frames whose handing over takes 8 to 9 ms.
- `mac_smoke_tests`: 9 of 9.

## 5k. Strokes, signs, line pitch (`vulti/ui-text`, on `vulti/ui-all` e83a66ea; about 20 minutes)

**The cause of the thin strokes is not the blend.** Measured in your pictures, `health`, same words, share of full ink summed over a word:

| | Swift ÷ Blood, light | dark |
|---|---|---|
| 13 pt regular, black or white and their quiet grays | 1.18 | 1.35 |
| red | 1.22 | 1.26 |
| 13 pt semibold | 1.14 | 1.26 |

Blood's own words have the same ink in both looks (508 and 506), so text already was blended as AppKit does. Swift covers pixels beside the stroke that Blood leaves empty: CoreGraphics' font smoothing, which thickens a glyph, more for a lighter ink. Blood had it off. It is on now (`47d7dd7f`). **Signs** were blended in linear light, as you said; mended in the shader (second commit).

1. The shader changed: `sh pkg/ui/mac/build-metallib.sh`, then commit the two files it makes (`shaders.metallib`, `shaders_metallib.inc`) on a branch of yours from `vulti/ui-text` and name it. Without them the program compiles its shaders at every start; measure nothing before this.
2. `mac_smoke_tests`. New lines: `text_weight: light= quiet= dark=` (send the three numbers, also if it passes) and `line_pitch`. Red before: for the first let `ui_metal_test_set_font_smoothing` set `false` whatever it is given (the ratios are then 1.00); for the second delete the line `if (pitch > 0.0f) by = …` for the second.
3. `parity-mac-2` again on the app at `2d29ce84` with this branch: rows left of "strokes of words and signs" and of the later lines. If the first line of a wrapped text has moved, say so: it must not.
4. Cost, this branch against e83a66ea, one after the other, three times each: `./ui-frames --seconds 6 push pages rows letters` (`work`, `submit`, late frames) and the start to the first frame. Expected: nothing per frame that can be measured. A page with accent-coloured or button text rasters those letters once more, on its first frame only. **If any of it is slower beyond the scatter, it does not go in.**

Linux: whole suite 2,272 tests run, 3 fail: the known C23 one, and two that ask for the rebuilt shader library (point 1). Seven broken copies, seven caught.

Not known here: the exact thickness CoreGraphics gives a coloured ink (four steps; black, white and grays are exact, red should be within 3%), and whether `kCGImageAlphaOnly` with smoothing gives the thickness AppKit has. The first test answers both.

## 5l. After your run of 5k (`vulti/ui-text` `2224d653`; about 15 minutes)

| Yours | Done |
|---|---|
| Old shader library | Yours is committed; `--check` passes. The shaders have not changed since: no rebuild |
| `color_emoji` | The **test**: another ink may upload the ten letters again, emoji never |
| Trim cap | The **test**: a letter may be one pixel taller at its top, as Swift's is; the other way still counts as a fault |
| `mac_sign_test.cc` | Your diff |
| First opening 7.68 → 8.29 ms | Once the window has been quiet for 50 ms, a thread rasters letters and digits of the faces and weights in use; a frame takes them from there |
| Red 6 % short in the dark | Eight weights in place of four |

1. `mac_smoke_tests`, 9 of 9 wanted; `mac_text_tests`, 3 of 3. New line `glyph_ahead: rasters in the frame=0, without it=…, same pixels=yes`. If a few are left, send the number: SF then has another form of a letter there.
2. First opening of a login's page, e83a66ea and this in turns, 14 each. Wanted: 7.68 or less. The list must have been open for a second. If it is not reached, send `submit` and where Instruments sees the time: that glyphs are the cause is still a guess of ours.
3. Start to the first frame, 6 each: your 8 ms were not settled. The thread begins after the first frame, so it should not touch it.
4. Scrolling (work a frame, 95th percentile) in the first three seconds after the start, when the thread works, and memory with the list open: at most about 2 MB more.
5. Ink of the red words again: 0.98 or more in the dark.

Linux: 2,272 tests, 1 fails (the known C23 one); ten broken copies, all caught. The glyph code is type-checked against stubs (`mac/ui-probes/render/check-ahead.sh`), not run.

## 5m. Where this stands (28 December; work resumes on Wednesday 30 December)

- **Waits for the Mac (106):** section 5l on `vulti/ui-text` `2224d653`. Everything is pushed; nothing merges before that run. Open above all: is the first opening of a page 7.68 ms or less.
- **Also for the Mac, before the signs can be mended:** one symbol (`plus`, 13 pt, 2x) drawn three ways: a SwiftUI `Image`, `NSImage drawInRect:` as the toolkit does, and the same with `CGContextSetShouldSmoothFonts` on. The ink's box and sum of each.
- **Next, none of it begun:** 1. signs (most are about 1 pt smaller than Swift's; perhaps the thickening that letters now have, not proven); 2. switches (36 pt wide for Swift's 37, paler, no soft shadow); 3. sideways scrolling. After these: the search field's focus and glass, sheets, caret and dots, Back's dark ring, the specks in the red shield.
