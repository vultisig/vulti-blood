# The toolkit on Blood 0.0.27

Branch `vulti/ui-0.0.27` in vultisig/blood: the joined 0.0.25 toolkit (`vulti/ui-one-0.0.25` 418ac329), with `vulti/ui-text`,
`vulti/ui-ios-mac`, the Android reader's mend (48fbf072) and the Windows wipe mend (55f6d229) taken in, then upstream's tag
v0.0.27 merged by way of the fork's `vulti/all-0.0.27`, 907a23072, then f26e8fb64 and abfcd1d60. No branch was replaced.

**Head 7877893dc,** on the fork's abfcd1d60 (registers cleared on leaving a library, `std.mem.wiping`), with the secure session's codecs for a secret picture (`pkg/image/secret.blood`) and the Linux session's `image.decode_reduced` for pictures of up to 268 million points. The merge of upstream is 943b88c10; on it stand the Linux session's mend (any number of links at once, less motion
where the processor draws), the Windows session's test of the drops, three more of Android's own role names, and the secrets session's change: the phone hosts log a trap's number, not its text,
and Android's View host exits without a crash record; and the phones forget what was drawn, Android a secret as soon as it is hidden. The suite is green on Linux, frames are faster than on e83a66ea, no wipe is lost.
It has not run on a Mac, on Windows or on a screen.

## Dropped: upstream has it now

| Ours | Upstream's commit |
|---|---|
| Our drawing of a leaving page's pictures | e8c5dce96 (`FadeImage`) |
| Our glyph textures that grow and are written by the CPU | 78189ff12, 798cef572 |
| A wrapped Mac text's own line pitch, and its tests | 25a31eef4, a4ea2ffb1 |
| Alignment of each wrapped line on Linux and Windows | a4ea2ffb1 (`ui_align_offset`) |
| Linux: Ctrl shortcuts by layout, no repeat for Quit and Full Screen | 8bda5388e, 531c15109 |
| Mac: the Edit menu's items sent to the app by us | abf7b0ec7 |
| Android: the stand-in for `blood_ui_field_offsets` | 802e2628a |
| Clearing the colour glyph texture when it is made | upstream's direct upload clears it (`ensure_color_glyph_atlas`); our smoke test of it stays |
| `Runner.end_on` | 1709d7e5a (upstream took it out; nobody used it) |
| Linux: wiping the fixed input method buffers at a forget | d6822a0b1 made them grow; ours wipes them as they change |

## Changed, and why

| What | Now | Why |
|---|---|---|
| `ui.Alert` of ours | `ui.AppAlert`; `AlertRole`, `AlertButton`, `AlertField` keep their names | upstream has a `ui.Alert` of its own, with less in it |
| `EV_SYSTEM`, `EV_DROP` | 64, 65 (were 20, 21); our host functions 64 and 65 | upstream took 20 (`EV_HIDDEN`) and 21 (`EV_ALERT`) |
| `InputMask` | two flags more: `Files`, `RevealRow` | our inputs, in upstream's mask |
| Turning pages, leaving pages | on upstream's payload index and lazy `was`/`now` | upstream redesigned the tables |
| Letters drawn ahead | direct upload, sizes in 1/64 pt | upstream's atlases and size unit |
| `size_milli` | 64 to the point (was 16) | upstream |
| Input method buffers | upstream's growing ones, with our wipe at every shrink, growth, clear and free | upstream frees them unwiped |
| Style | 488 bytes (upstream 456) | our fields |
| Frame benchmark | `tools/ui-frames/`, a package of its own | upstream lets no `main` stand in a package others use |
| Notices | text-input-unstable-v3 under its own licence text (HPND), fractional-scale and viewporter named | they were wrong or missing |

## Kept: upstream has nothing in its place

- **Secrets:** secret text, secure field, editor of a secret of several lines, reveal, copy where the store allows it, clipboard
  mark and time limit, keys that wait for the focus, no text cache for a secret, `ui_text_forget` at a lock, all wipes (below).
- **Mac:** menus, status item, system look, links and files, date field, hosted native views, alerts with fields, the caret, spinner,
  ring and countdown that Core Animation runs, frames not handed over when nothing changed, stroke weight, blending of signs,
  letters drawn before the frame that needs them, start steps.
- **Motion:** pages, sheets, swaps, press, rows that move, easing curves, `enter_scale`, frame recorder.
- **Text:** rich editor, slanted and bold monospaced faces, what an input method replaces, a selection has no caret beside it.
- **Reader:** roles, ranges, actions, help, level, tags, focus after a sheet; Android tells a radio
  button, a tick box, an image, a list of tabs and a pop-up as such.
- **Linux, Windows, Android, iOS hosts:** as in the joined branch (clipboard pictures, drops, AT-SPI additions, UI Automation
  additions, Compose and text-input-v3 focus, single start, fractional density, room of the keyboard).

## Wipes, before and after

`pkg/ui` without tests, smoke programs and shaders; places in the text. Before: the joined branch with the additions above.

| Kind | Before | After |
|---|---|---|
| `volatile_zero` | 23 | 24 |
| `reserve_wiping` | 13 | 13 |
| `wipe_spare` | 13 | 13 |
| `trap_wipe_begin` | 4 | 4 |
| `trap_wipe_end` | 4 | 4 |
| `@scrub` | 0 | 0 |
| `grow_bytes` | 7 | 7 |
| `put_drawn` | 11 | 11 |
| `drop_stashed` | 14 | 13 |
| `wipe_input` | 8 | 5 |
| `drop_request` | 8 | 4 |
| `drop_input_request` | 7 | 5 |
| `ui_ime_wipe` | 7 | 12 |
| `ui_ime_buf_wipe` | 0 | 4 |
| `ui_linux_wipe_free` | 27 | 31 |
| `ui_linux_wipe` | 17 | 15 |
| `ui_linux_wipe_grow` | 3 | 3 |
| `ime_encode_done` | 0 | 5 |
| `mac_wiped_free` | 6 | 6 |
| `mac_wiped_grow` | 2 | 2 |
| `ui_secret_wipe` | 9 | 9 |
| `mac_secret_string` | 6 | 6 |
| `mac_secret_attributed` | 3 | 3 |
| `SecureZeroMemory` | 13 | 14 |
| `regrow` | 0 | 4 |
| `wipe_scratch` | 4 | 4 |
| `memset_s` | 3 | 3 |
| `ui_text_forget` | 3 | 3 |
| `forget` | 11 | 11 |

Fewer places in five rows, no fewer wipes: upstream joined the code that drops an input into helpers, and each helper wipes
(`drop_*`, `wipe_input`); three `ui_linux_wipe` lines cleared the tail of fixed buffers that are `ui_ime_buf_*` now.

New: every step of the input method's growing buffers (`ui_ime.h`), the encoder's copy on the Mac, two copies on Linux,
the Windows glyph buffers' real size and what growing leaves behind.

**Android, a leak that only the join would have made:** upstream's atlas of text now makes room by moving the lines in use to its top. Joined as
it stood with the wipe of a hidden secret, that left copies of keys and pixels in freed memory, forgot that a line was a secret's, and left
its old rows in the texture. Mended, with a test that is red without either half.
The buffers by which pixels go to the GPU are wiped too: while a secret is shown, as soon as the GPU is done with one; the frame that
hides it, and a lock, wait for that. A frame without any text now takes the secret from the texture as well. Each of the five parts of
this, taken out alone, turns a test red. Not compiled with the NDK here.

**A lock, and the unused parts of a `Style`:** what lay on the stack where a style was made stays in the bytes of its empty optional parts, a
user name for one. `forget_drawn` makes the tables of styles anew and zeroes the old ones (the secrets session's find). As it came, it also
did so when a window closed, where nothing may be allocated: an app would have stopped at each window it closed. A closed window's
tables are now zeroed and freed, with a test.

**Android's reader** is told a text that only its value says, such as a code's seconds (the Android session's).

**From outside:** a message sent from outside the tree can focus a field of the page that it brings (the Android session's; iOS has it too).
On Linux `blood_linux_open_in_firefox` opens Firefox's own pages.

## Checked

With a compiler built here from abfcd1d60. A fresh checkout with an empty cache gives the announced SHA-256
`a74e793878986398ff0df51862175ade960b4c284ccc881a3efe3bc2554085f6`. The one these tests ran with was built beside an old store and has another
hash (4824c93f…): it differs in one 256-byte identity stamp and in no machine code.

| What | Result |
|---|---|
| `pkg/ui`, whole suite in four parts | 2,484 run on the head by `pkg/ui/test.sh`, 2,483 pass, 1 fails, 2 skipped |
| `pkg/image`, `pkg/motion` | 486 of 486, 51 of 51 |
| `tools/ui-frames`, its scenes | 5 of 5 |
| `apps/bdu`, `apps/bpm`, `apps/bterm`, `pkg/terminal`, which use the toolkit | check |
| Linux's window host with Wayland, X11 and xkbcommon | compiles, no warning (`-Wall -Wextra`) |
| X11 asks for its window's display only when it may have changed (`vulti/linux-x11-rest-0.0.27`) | its test skips itself here for want of headers; built by hand with declarations of RandR written for it: passes, two broken copies fail |
| Broken copies (`mac/ui-probes/render/broken.py`): one line broken at a time | 136 of 136 noticed by a test; 3 for our dropped line pitch taken out |
| Tests of either parent that are gone | none but the renamed ones and two of our Mac line pitch |

One test measures time: a key in a note of 100,000 bytes in less than 1 ms, in an unoptimised build. It takes 0.74 ms alone and failed in
two of eight runs beside the others. It has the tag "timing" now, and `pkg/ui/test.sh` runs such tests by themselves, after the rest.

The one that fails reads the shaders with C23's `#embed`, which clang 18 of this place does not know.

One expected number changed for a reason worth knowing: a mouse drag of 36 points in a field scrolled to its end now selects five
letters, not six. The field stands scrolled a little otherwise; the selection still ends where the pointer is, with no lag.

### Frame times

Seven runs each of `ui-frames --windowless`, taken in turn, against e83a66ea on 0.0.23. Median work of a frame, and the 99th of a hundred, in ms.

| Scene | Before | Now | | 99th before | 99th now |
|---|---|---|---|---|---|
| list of 1,000 | 0.075 | 0.062 | −17 % | | |
| list, wheel | 0.081 | 0.067 | −17 % | 0.162 | 0.122 |
| push | 0.111 | 0.096 | −14 % | 0.173 | 0.126 |
| pages | 0.036 | 0.025 | −31 % | 0.097 | 0.089 |
| sheet | 0.046 | 0.038 | −17 % | 0.129 | 0.121 |
| rows | 0.041 | 0.034 | −17 % | 0.180 | 0.160 |
| lock | 0.027 | 0.022 | −19 % | 0.085 | 0.075 |
| typing | 0.066 | 0.055 | −17 % | 0.082 | 0.074 |
| resize | 0.064 | 0.052 | −19 % | 0.095 | 0.072 |
| letters | 0.117 | 0.094 | −20 % | 0.166 | 0.118 |
| a shown secret | 0.122 | 0.099 | −19 % | 0.205 | 0.178 |
| solid, glass | 0.079 | 0.065 | −18 % | 0.124, 0.099 | 0.095, 0.094 |
| ring, busy, spin | 0.002 | 0.002 | same | | |

The plain list runs first, and this machine is slow at the start of about half the runs, of the old program (10 of 24) as of the new
(11 of 24). The seven runs' medians fell on the slow side for the new one (0.105) and the quick side for the old (0.076). 24 more runs of
that scene each, in turn, gave the row above, for the quick runs; the slow ones are 0.13 before and 0.11 now.

Measured on 943b88c10, and again on each new compiler, on the head too: no scene differs by more than the noise, so neither
`std.mem.wiping` nor the cleared registers cost the toolkit anything. Allocations in a frame are the same in every scene. The program: 1,606,232 bytes before, 1,643,352 now (+2.3 %).

## A JPEG that breaks off (decision 67)

`JpegOptions { cut: true }`, or the last argument of `image.decode_reduced` and `decode_reduced_secret`, opens a JPEG whose data ends too
early, as the released app does: what is there, and gray below. `decode` and a camera's frames refuse it as before. Compared with
Pillow and libjpeg-turbo at 19 places in each of 8 files: the baseline ones are the same in every point but for the one group of blocks
that the data ends in, which libjpeg fills from bits that are not there; an unfinished progressive one differs, as libjpeg smooths it.
Refused still: no whole first row of blocks, wrong data before the end, an end marker in place with data missing.

## Release builds: `UI_RELEASE`

A program that people get is compiled with `-DUI_RELEASE`; without it nothing changes, so the gates keep all switches.

| Out with it | Stay |
|---|---|
| `BLOOD_UI_FRAMES`, `_HEADLESS_SCRIPT`; Mac `_TEST_PASTEBOARD`, `_METAL_TRACE`, `_START`; Windows `_D3D12_DEBUG` | `BLOOD_UI_CLIP_GUARD`, `_METAL_EARLY`, `_FORCE_WARP`, `_PREFER_WARP`, `_CLEARTYPE` |
| the command line: `--headless-render`, `--headless-daemon`, `--frames` | |

- `sh pkg/ui/release.sh set DIR`: puts the define into the three desktop hosts' flags in the release's own copy of `pkg/ui`.
- `sh pkg/ui/release.sh check FILE..`: fails if a finished program or library still has one of the names as text (UTF-16 too).
- Android's and the iPhone's hosts are compiled by the app's own build: it passes `-DUI_RELEASE` itself.

Checked: `pkg/ui/release_tests.blood` reads all hosts' sources and compiles the part that writes frame times both ways (with the define
the named file keeps its contents). Five hosts broken one at a time each turn it red. `ui-frames` built whole with `set` passes `check`;
built without, it is refused. Linux's window host compiles both ways with the real headers, no warning. Mac and Windows: sources and
stand-in headers only, no program built.

## Android's images (30cb4254a): the other platforms are untouched

All images of an Android window share 64 MiB (was 16), in one copy for both frame slots, and a released picture is wiped. The commit
changes three files of `pkg/ui/android/host`. Everything outside `pkg/ui/android/` has the same `git ls-tree` hash before and after
(8108c3ee755d5486a6f22f2808920c5661a204100586d3d5029b3bd65fc137f3), and no C of another host includes a file of Android's.

`ui-frames`, `--release`, `BLOOD_CPU=generic`, each time with an empty cache at the same path. Without an SDK there is no program for
Windows, Apple or wasm here, so for these it is the compiler's whole IR (SHA-256 over the SHA-256 of its files). Every line is the
same at 2579547b5 and at d8f45f359:

| Target | SHA-256 at both |
|---|---|
| linux-x64, the program | 97b39b09fb6e82111ef67751fb78f1f34c93c8722840c7d7067caa413f015868 |
| linux-arm64, IR | d7aae2c45e293cd2af133db25b92c785baa97bded4d6ea870b82c1f769ad406d |
| windows-x64, IR | a8209df0cf7068757512e79292bc1be8ebc7b3d3c7c944f18c2cee477ae74773 |
| windows-arm64, IR | 3d53870290d18246c2bdf6c9c65f9842215c575246295f2c741bd603e99e0d16 |
| macos-arm64, IR | 101b20eeca26943d9b671a96a7b2981f551fe81018c06d073770b891c4ccded9 |
| ios-arm64, IR (an empty stand-in for the SDK) | 7aa99687b7288fa23bf2d94a7da917a8db17d6031ad9c8c3151aa986ea332b10 |
| wasm32, IR | 22adea1668401b87ab10ccab9e154f04c1f75e3561ada6d411809e13dd2462a5 |

Not measured: the frame after an image is added or released waits for the frame before it and copies all images again.

**The Linux program above has no window host in it:** without Wayland's headers on this machine `shell_linux.c` compiles to stand-ins, so
that row says nothing about it. The host compiled as an object with the real headers (RandR's declarations written by hand) has the same
SHA-256 at 2579547b5 and d8f45f359: 4a61ab3efb5d078abb499fde0c79038512b2c34ac8415b5ad2d7f6e4ac866b5a. The same holds for the
`ui-frames` programs named under `UI_RELEASE`: of the names they show only `BLOOD_UI_FRAMES`; the others were looked for in that object.

## X11's second connection (a099afadd): the other platforms are untouched

A click on X11 could be answered up to 2 s late: another thread's reply took the event out of the socket, and the window's thread slept on.
The renderer and the screen reader have a connection of their own now. The Linux session counted 6 late of 300 saves before, 0 of 200 after;
not repeated here. Where the processor draws, what moves is drawn 30 times a second, not 120.

Outside `pkg/ui/linux/`, `linux_shell_tests.blood` and Android's README the tree hash is the same at d8f45f359 and 83bd1933d
(9add32c6e79ffc31894529971786ab584546df4ca0c7617ab21b2991b4b9666e), and no C of another host includes a file of Linux's. The IR for windows-x64,
windows-arm64, macos-arm64, ios-arm64 and wasm32 has the hashes of the table above at both. Linux's own differs, as it should (linux-arm64
96784200bef598c27a4e40827602b7ccfbc75ce6b6bf2ce44661aa499e6a6035, the host's object 85da28b5ef7900470e762cf2d848dcbc5f47217d02ce139df633022f30d18f7e).

Its two tests skip themselves here for want of headers; their programs built by hand pass, and one broken copy of each fails. They hold
which connection is used and the 30 a second; no test makes a late click itself.

## 7877893dc: every platform is to be built again

`step.blood` and `view.blood` changed, which all platforms share; the hashes above are of earlier heads.

## Not checked here

No Mac, no Windows, no screen in this place. Not compiled with the real headers: `mac/*.m`, `win/*.c`, and Linux's `text_linux.c`,
`a11y_linux.c`, `wgpu_linux.c`. For each of these the compiler's complaints with stand-in headers were compared with those of both
parents: none is new, so no name was lost in the merge; types of the real headers are not proved by that.

**A Mac must build `pkg/ui/mac/shaders.metallib` again** (`sh pkg/ui/mac/build-metallib.sh`): the one in the branch is upstream's and
does not have our shader changes. Until then our drawing on a Mac is not to be judged.

**Android's words for roles:** a link, a tab and a menu item are buttons to TalkBack unless the app says its word:
`v.describe_role_word(word)` beside `v.describe_role(.Link)`, in the person's language. The Java compiles against android-36; no phone ran
it. `view_jni.inc` was not compiled with the NDK.

## What the apps must change when the pin moves

- `blood/ui_app/origin.patch` is in the toolkit now (`Cmds.tap_origin`, `Cmds.pressed_control`, `Cmds.key_activation`); every
  `workspace.sh` already leaves it out where it finds `fn Cmds.tap_origin`. It can go with the old pins. `Cmds.scope` hands these on, and
  the time, which was 0 there before.
- Pictures that a person opens: pass `cut` as true, `image.decode_reduced(bytes, side, max_pixels, true)`; not for a camera's frames.
- Android: `v.describe_role_word` for links, tabs and menu items.
- `ui.Alert` → `ui.AppAlert`: `blood/ui_app/screens/entry.blood:530`, `mac/ui-probes/system/main.blood:132-134`.
- `ui.FieldSelection` → `ui.doc.Selection`; `ui.sat_add_u64` → `std.u64.saturating_add`.
- `size_milli` divided by 64, no longer 16: `blood/ui_secure/linux_text/words.c` and others.
- The numbers of `EV_SYSTEM` and `EV_DROP` where a host writes them out.
- `checks/apple-glass/pitch.sh` looks for our line pitch, which is dropped: it goes, or checks upstream's.
- `mac/ui-probes/render/check-ahead.sh` and `broken.py` are already for the new toolkit.

## Downloads

- Blood 0.0.27, github.com/anomalyco/blood release `blood-0.0.27-linux-x86_64.tar.gz`,
  SHA-256 `cf8ed8424b7a6bf28425c3464ba9f4d4c005bd0a3c424a14df612ece0e28878a`.
- Ubuntu, archive.ubuntu.com, unpacked in the scratch folder only (decision 59): `libwayland-dev` 1.22.0-2.1build1,
  SHA-256 `7e03d8f017d364c7e08d3e294f53ec993e9ffd71e4975cbad11ad07f55047ebe`; `libxkbcommon-dev` 1.6.0-1build1,
  SHA-256 `e0b2b61efbadc516303d3bf27ee7b397cfbff120a178f938dd6570d5b53bc359`.
