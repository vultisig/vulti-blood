# Review: the toolkit (`pkg/ui` in vultisig/blood, `blood/apple_glass`)

2026-12-30. No Mac, phone or Windows here: what needs one was read, not run, and is marked so.

## The two questions

**What the app pins now** (chosen by the compiler's version; with 0.0.23 the old pins stay):

| App | Pin with 0.0.25 | Branch, and what it lacks |
|---|---|---|
| Mac | `cf3bd4f7` | `apple-ui-0.0.25`; lacks `f29d7ce1` (menu commands off screen are scrolled to) |
| iPhone | `60c5c2d2` | `ios-paste-0.0.25` |
| Android | `8b779f47` | `cloud-android-0.0.25` |
| Linux | `6975d555` | behind `cloud-linux-png`, which has more of its own since |
| Windows | `3c1f9dbb` | `cloud-windows-0.0.25` |

**Is all of `ui-all` `e83a66ea` in it? In code, yes.** It is an ancestor of all five. I read every conflict the merge `77080b7b` settled, and compared each of the lines `ui-all` added with `cf3bd4f7`: kept presses and clicks, the badge, pages, sheets and swipe, wiped field texts, the readers' tree and secrets are there. Two things went wrong in the settling: findings 1 and 7.
**`ui-text` `2224d653` is in none of them:** AppKit's stroke weight, the signs' blend, letters rastered ahead. On the Mac words are thin again: 0.88 (light) and 0.78 (dark) of Swift's ink, as `text-mac.md` measured for `e83a66ea`.

## Findings, worst first

1. **Android announces radio buttons and pictures wrongly.** The merge kept `ui-all`'s `basic()` over 0.0.25's own roles: TalkBack gets "button" without the checked state, and a label for an image. The app uses both (`screens/pills.blood:93`, `pictures.blood:188`). `pkg/ui/android/access.blood:197`. **The toolkit's own test was red for it and stayed so** (`android_tests.blood:2603`, 7 for 12). A range also took over the role of a radio button (`a11y.blood`, `said_role`). Mended: `vulti/review-toolkit` `48fbf072` in vultisig/blood, from `cloud-android-0.0.25`; red before, green after, 138 of 139 of the readers' and Android's tests (the other is finding 5).
2. **Four of the five toolkit branches do not compile with their own `std`.** The merge dropped `reserve_wiping`, `wipe_spare`, `trap_wipe_begin` and others that `pkg/ui` calls to wipe secrets (`window/forget.blood:51`, `window/reserve.blood:12`). `cab85ffb` put them back on `apple-ui` only. `cloud-web-stroke` and `cloud-linux-png`: tried, refused; the pins of iPhone, Android, Linux and Windows lack the same functions. No wipe is lost in a program that builds, but each needs the `std` of another branch, and `linux/ui_shell/workspace.sh:4` says "its own std", as do the READMEs of Android and iPhone.
3. **The checks of the native glass were red on `main`, and could not see the faults that matter.** `checks/apple-glass/test.sh`: 2 of 11 refused (`phone_shape` got a second argument); `feedback.sh`: did not compile (`app.this_os`). Both since the merge of Lab 42. Mended: `vulti-wip/review-toolkit` `b0b0bc3e`, 11 of 11 and 3 of 3. **Then six broken copies of `views.blood`, six missed:** a view leaked at each attach, the bar 40 points off on the Mac, stale glass left behind in two ways, no stop in the background, a leak on failure. `place` and `sync` have no test.
4. **On the Mac the first line of a wrapped text probably moves down** (`metal_mac.m`, `950738f5`): the pitch became CoreText's line height, which also applies to the first line, by about 0.7 pt at 11 pt. Our Mac pictures had the first line where Swift has it. Lines set closer than the face's own are not at risk. `ui-text` keeps the first line and was seen on a Mac. Read, not run.
5. **The suite is red and was left red.** Three tests want a `Style` of 456 bytes where it is 488 (`android_tests.blood:154`, `overscroll_tests.blood:819`, `scale_xy_tests.blood:34`), while a fourth wants 488. `linux_shell_tests.blood:460` refuses `__asm__`, which the wipe uses. On `cloud-linux-png` two more: `:2205` forbids `ti_entered`, which the branch itself brought back, and a stand-in at `:3933` no longer compiles.
6. **The Mac's new window resizing and Tab order came without a test** (`cf3bd4f7`). A press within 4 pt of the window's edge no longer reaches AppKit; Blood sets the frame itself, outside the live resize that keeps picture and frame together (`in_live_resize` stays false). Tearing at the edge, the saved frame and tiling have to be looked at. Read, not run.
7. **The colour glyph atlas is no longer cleared when made** (`metal_mac.m:2835`; `ui-all` had `fill_atlas`). The gray one still is. Its comment says why it must be; the shader does not read past a glyph, so perhaps nothing shows.
8. **Native glass costs a walk through the windows in every frame:** `surface()` lists windows, compares titles and views, then sets the frame of each piece, changed or not (`views.blood`, `sync`). The window's ground is now see-through under the bar, so the system has to blend the window with what lies behind it (read, not measured). During a page's slide the glass jumps, as it is not part of the page. **No time was measured**; the README asks for it. By decision 40 that is owed before it counts as done.
9. **Linux: the seventeenth link is refused.** With 16 openers still running, `blood_linux_open_with_desktop` does nothing (`system_linux.inc`); before, it started them all. An opener that stays with its browser fills this.

## Tests on Linux

Compiler 0.0.25 built by `fork-0.0.25/setup.sh`, the expected sum. `std` of `apple-ui`.

| | Run | Failed |
|---|---|---|
| `ui-all` `e83a66ea`, 0.0.23, recorded on 27 December | 2,269 | 1: C23, needs a newer clang |
| `cf3bd4f7`, whole suite | 2,258 | 6: C23, and the five of findings 1 and 5 |
| `cloud-linux-png`: Linux host, reach, text | 101 | 3: finding 5 |
| `cloud-web-stroke`: reach, spins | 35 | 0 |
| `checks/apple-glass/pitch.sh` | 2 builds | 0 |
| `checks/desktop-toolkit/test.sh` | 1 | 0 |

No test of `ui-all`'s was taken out but those that moved with `motion` to `pkg/motion`. The new tests of `f29d7ce1` and `8f6e3b7b` are real ones.

## Speed and size

Windowless on Linux, median work a frame in ms, 7 runs each (list: 9 more). **Nothing slower; about a tenth faster**, which is the newer compiler and upstream together. No scene has more allocations.

| | `e83a66ea` | `cf3bd4f7` | | `e83a66ea` | `cf3bd4f7` |
|---|---|---|---|---|---|
| list, 1,000 | 0.075 | 0.066 | sheet | 0.047 | 0.039 |
| push | 0.110 | 0.100 | rows | 0.041 | 0.035 |
| pages | 0.036 | 0.030 | lock | 0.027 | 0.023 |
| typing | 0.066 | 0.058 | letters | 0.117 | 0.104 |
| resize | 0.064 | 0.056 | secret | 0.121 | 0.110 |

In the seven full runs the list, first in line, showed 0.105 in the median; alone it is 0.066 in 7 of 9 runs. This leaves out CoreText, Metal and the native glass: **no frame time from a Mac exists for these branches.**
`ui-frames`, release: 1,606,232 → 1,623,376 bytes (+1.1 %).

## Re-use

- One change, "scroll to a menu command", was committed separately to six branches. Five branches differ in the shared files (`step.blood`, `view.blood`, `routing/`, `std`): the Tab order exists only for the Mac, the pitch only for Apple. One branch with all hosts would end this; the hosts' own files hardly touch.
- `field-tabs.patch` carries `cf3bd4f7` for the old pin; it applies. `origin.patch` is needed by both and belongs in the toolkit.

## What was drawn differently, and did a Mac see it

Native glass behind the bar, the pitch, resizing, thinner words than `ui-text`: I found no report, picture or figure from a Mac for any of it, and `apple_glass/README.md` lists the same as still to be verified.

## Not checked

Anything on a Mac, iPhone, Android device or Windows; the Linux window (no GPU library here); whole suites of the iPhone, Android, Linux and Windows branches; the accessibility rewrite of `a11y_linux.c` (1,110 lines) beyond its tests; upstream's own changes between 0.0.23 and 0.0.25. The Linux clipboard and input code was read: sizes are bounded, buffers wiped, no fault found. No cryptography was changed in these commits; `cab85ffb` restores wiping only.
