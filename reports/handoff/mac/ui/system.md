# For the Mac agent: menus, look, files, links and native views (topic system)

Blood's toolkit on the branch `vulti/ui-system` of vultisig/blood. Mac runs so far: `system-mac.md`, `system-mac-2.md`, `system-mac-3.md`
(tests 37 of 37 and 94 of 94, checks 47 of 49, memory and menu words read). **Next: steps 1 and 2.**

| Third run | Cause | Now |
|---|---|---|
| "nothing of the pictures' mark before a picture came": 6 pieces in the stack | the probe's search kept the mark in the clear itself: the compiler had turned the comparison round | mended |
| "dragged to a program: another process gets every byte": nothing | a fault of the toolkit's: the bytes were only promised, and AppKit never asks a file promise's writer for a type of ours. With the bytes given at once, every byte came | mended so |
| 12 pieces left by AppKit alone, 12 after Blood's drop | 6 of them the search's own; so AppKit keeps one copy of what it read, and Blood adds none | settled |

**Safe to run:** the probe opens a window of its own, takes the front for some 30 seconds, adds one item to the menu bar while it runs and
reads `/etc/hosts` by name only. It uses no network, no vault and no keychain, and does not touch the clipboard. It keeps one window frame in its own settings and removes it at the end. It starts itself four times as a second process: one puts a made-up picture on a pasteboard of its own, three take it from one. It writes that picture once into a new temporary folder that it deletes. It changes no system setting: light and dark are switched
for its own process.

## 1. Does Apple's compiler take it?

Apple silicon, Xcode's command line tools, stock Blood 0.0.23 in the `PATH` (the compiler fork is not needed; the toolkit uses the fork's `std`, which `build.sh` takes from the checkout).

```sh
git clone --branch vulti/ui-system https://github.com/vultisig/blood ~/blood-ui && cd ~/blood-ui
xcrun clang -std=c23 -fobjc-arc -Wall -Wextra -Werror -fsyntax-only pkg/ui/mac/shell_mac.m     # must print nothing
blood test pkg/ui/mac_smoke_tests.blood pkg/ui/mac_shell_tests.blood
blood test pkg/ui/system_tests.blood pkg/ui/system_host_tests.blood pkg/ui/window_host_tests.blood pkg/ui/app
```

An error in the second line is most likely in `pkg/ui/mac/system_mac.inc`: send its full text. If a test in the last two lines fails, run the same
file at commit `0236ff9a` too, and report only what fails here and not there.

## 2. The probe, without a person

```sh
cd <vulti-blood>
mac/ui-probes/system/build.sh ~/blood-ui /tmp/sysprobe-out
/tmp/sysprobe-out/sysprobe check; echo "exit $?"
```

It must end with **`74 ok, 0 failed`** and exit 0, with the toolkit at `e7ba34a6` or later. (`93b6799b`: 73, the pull with the keys gone fails. One older, `a350b25c`: 71, with two failed over a sheet. An older toolkit goes with an older commit here: `d07d9792` with `782f032a`, 70 ok.)
Leave mouse and keyboard alone while it runs. Lines starting with `note:` are what Blood received.
**Send the whole output.** These lines matter whether the checks pass or not:

- `N pieces at ..., region kind K`: there should be none before the picture, then 6 (one copy, AppKit's own).
- `alert: ...`: the size of macOS's alert and of its buttons, for the stand-in on Linux. Six checks are about alerts; two open and close by themselves.
- `the sheet's native view while it came / went`: how opaque it was on the way; a real fade has values between 0 and 1 both times.
- `pop-up menu: ... from .. to .., the click at ..`: the menu should begin above the click by about one item, not at it.
- `Blood's provider: ...; read in this process: ..` and `another program got: ..`: every byte.

If only "status item" fails, look at the menu bar: finding the item uses a private name of AppKit's that may have changed, so judge it by hand (step 4).

**Drags, one question to AppKit** (`reports/ui/system-drags.md`): `/tmp/sysprobe-out/sysprobe check ask=1`, once. Two lines more, `AppKit asks ... about files there`. It uses a name of AppKit's
that is not public, so it may crash: that is an answer too, and says nothing against the toolkit.

**The window's own size**, 12 seconds, by itself: it zooms, zooms back, goes to full screen (its own space) and out.

```sh
/tmp/sysprobe-out/sysprobe resize; echo "exit $?"        # expected: 11 ok, 0 failed
```

Each `sizes, .. drawn before AppKit went on` line says whether the page of the new size is there when the window has it. If one fails, say what is seen: an old page at the top left for a
moment, a flash, or nothing. **Send the whole output**, once with "Reduce motion" off and, if a person may switch it, once with it on.

**The start** (decision 45, `reports/ui/system-start.md`; toolkit `c5cf4a80` or later), 30 seconds at a load under 2; 25 small windows come and go:

```sh
/tmp/sysprobe-out/sysprobe start                                       # send the whole table
BLOOD_UI_START=1 "<the real app>/Contents/MacOS/<its program>" 2>&1 | grep '^start '      # three times, test vault; quit it after each
# and three times more with BLOOD_UI_METAL_EARLY=1 beside BLOOD_UI_START=1
```

In the table, "Metal beside" against "as usual" at the last line, `SEEN`, says whether proposal 1 is worth keeping; "never run" is the first start after an install, with it and without. A step
with a minus was done earlier there than in the first column, on the other thread. Say too whether the
line `first frame: its letters` ends with "some left for the next".

**Links that the system opens** need a bundle:

```sh
APP=/tmp/sysprobe-out/Sysprobe.app; mkdir -p $APP/Contents/MacOS && cp /tmp/sysprobe-out/sysprobe $APP/Contents/MacOS/
cat > $APP/Contents/Info.plist <<'P'
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>CFBundleIdentifier</key><string>org.vulti.blood.sysprobe</string><key>CFBundleExecutable</key><string>sysprobe</string>
<key>CFBundlePackageType</key><string>APPL</string><key>CFBundleURLTypes</key><array><dict><key>CFBundleURLSchemes</key><array><string>sysprobe</string></array></dict></array></dict></plist>
P
codesign --force --sign - $APP
open --stdout /tmp/sysprobe.log -a $APP 'sysprobe://pair?x=1'; sleep 3        # started by the link
open -a $APP 'sysprobe://pair?x=2'; open -a $APP /etc/hosts; sleep 2           # already running
grep note: /tmp/sysprobe.log        # link ...x=1, link ...x=2, file /private/etc/hosts
```

Quit it with Cmd+Q, then delete the bundle.

## 3. Size

`strip -x` the probe and give its size. Measured on Linux only: every `ui.app` program grows by 23 KB, one that uses menus, drops and system events by 44 KB; the
Mac's own Objective-C comes on top and was not measured.

## 4. The memory

From the second run (`system-mac-2.md`, section 3), and one more to run: what Blood's own 141 MB are.

- **The large figure is there only while something is drawn.** Five seconds after the last frame Blood has 49 MB. A bare SwiftUI window has 19, bare AppKit 15.
- **While drawing: 355 MB.** 170 MB of it any window has that draws with Metal, Blood or not. 141 MB more are Blood's own. They are the driver's memory ("owned unmapped (graphics)"),
  50 blocks against 32.
- **Not the cause:** the see-through canvas, the views behind it, a history of frames. Nor the number of drawables: the 12.3 MB of IOSurface are exactly two of this window's
  (1400 by 1120 pixels, 4 bytes each, 6.3 MB), so at two frames a second the third is never made, and forbidding it changes nothing.
- **What follows for the app:** let a window that shows nothing new stand still. One code that ticks keeps all of it in use (`system-audit.md`, first line).

- **What Blood's own part was** (third run): **128 to 132 MB come with the copy pass** that carries new glyphs into the atlas. 8 come with the first pipeline, 4 with the glyphs', 16
  with the blur's, which only frosted glass needs. Nothing else costs anything to speak of. 173 MB come with any first pass, Blood or not.
- **Everything goes 1 to 1.5 s after its last use**, by the driver itself. One frame a second keeps it; one every 2 s lets it go in between. Dropping the queue frees it at once, which gains
  a second and no more. **The first frame after a rest takes 16 to 20 ms, others 1 to 3.**

- **What an upload costs** (fourth run, `system-mac-4.md`): copy pass 128 MB, written by the CPU 4 (the shared atlas itself), a render pass 0.8. The slow first frame is not the
  upload's: 10 to 11 of its 12 to 13 ms are the kernel's without any.
- **Already ruled out for the 173 MB:** the window's size (1400 by 900: 312 MB of driver memory against 311), an opaque layer, the atlas, any upload. "Two drawables" changed nothing
  either, but that a third is ever made was not checked.

- **What the 173 MB are** (`floor`): the queue's. An empty pass at 20 frames a second adds 173.1 MB, a picture of 64 by 64 171.5, room for two command buffers 172.4, a copy in place of a render
  pass 128.4, frames without any pass 0. With the queue let go after each frame, one a second, the average falls to 1.7, but a frame then takes 14.5 ms, not 2.2. A ticking code drawn by the CPU: 0.5.
- **So:** what ticks or blinks is Core Animation's (countdown, spinner, caret), and Blood keeps its queue at rest (`reports/ui/render.md`, 2h). Nothing left to run here.

## 4b. The words of the standard menus

Read in the third run; they are in `blood/ui_app/screens/d_menus.blood`. `menutable.py <menu-words.tsv> <that file>` compares them again after a new macOS.

## 5. With a person

`/tmp/sysprobe-out/sysprobe` with no argument.

1. Right-click and two-finger click a login in the list: a native menu, "Not now" grey; "Copy login N" names the right one.
2. **Drops, 10 times each, count what fails.** Two files from Finder onto "Drop files here": (a) slowly: it turns green, the pointer shows a plus, elsewhere in the window it does not;
   (b) thrown: over the box and let go in one movement; (c) with the window behind Finder's, not in front; (d) at once after the window opens.
3. **Drags out, 10 times each, count what fails.** "Drag a file out of here" and "Or a picture" to the desktop: (a) slowly; (b) with a quick pull. The first leaves `probe note.txt` with one line
   of text; once to Mail too. "Or this up", let go over "Drop files here", slowly and with a quick pull: the first line says `chip put`.
4. The status item (a lock in a circle): its menu works, also while another app is in front.
5. System Settings: Dark, Light, Reduce motion, Increase contrast. The second line of the page and the colours follow at once.
6. Scroll the list fast on a trackpad: the text view stays glued to its place. Drag a window edge: page and text view follow without freezing.
7. Type Japanese in the text view. Turn on VoiceOver: are the menus read in order, and where does the text view come?
8. Edit, German: all menus change language. Cmd+C and Cmd+V in the Name field still work.
9. **Pictures in.** Drag a picture from a page in Safari, in Chrome and in Firefox, and a photo from Photos, onto "Drop files here". The first line names format and
   size. Which programs work, and which format do they give? A program that only promises a file is refused on purpose (AppKit would write it somewhere first); I expect
   that of Photos and cannot tell from here. The Swift app takes a photo from Photos, so note its answer beside this one.
10. **Import.** Vault, Import from iPhone: does macOS fill the item? With no responder that takes pictures (the shell session's `windows iphone` probe has one) it may stay
   empty or grey here; say which.
11. **Picture out.** Drag "Or a picture" to the desktop: one file `Probe picture.png`, 70,000 bytes, that opens as a 64 by 64 pattern, and nothing else beside it; then into a
   mail, and into a page that takes a dropped picture. Vault, Search memory: at once after the drop on the desktop, and more than a minute after the others, it should say 0.

12. **Date field**, right of "Or a picture". Hold it beside the one in the Swift app's form for an ID: same height, frame, text and highlight, light and dark? Type a day, a
   month and a year; arrows up and down; Tab through the three parts and on to the chip's side of the page, Shift+Tab back. A year before 2000 springs back, on purpose. Turn
   the Mac's region to the United States and start again: month first. VoiceOver says "Date of birth".

13. **Zoom**, once the app or a probe changes the page's zoom: a note, a date field and any other native view keep their place in the page at once, without a scroll or a resize.
   The probe has no zoom of its own, so this waits for the app.

14. **A native view in a sheet** (from 2782de82). The probe opens a sheet drawn as an overlay with the text view in it, and closes it: the five `sheet:` lines of section 2. By
   hand, in the app: the camera in a sheet shows, moves and closes with it; nothing of the page behind shines through at its edges; the sheet's frosted background is there.

15. **A code's countdown** (from 8f3ae518). The probe shows one for five seconds: the five `countdown:` lines of section 2, and the line before them with how far the ring is from the
   clock and the memory. By hand, once the app uses it, beside the Swift app: ring, colours and number alike, the red of the last five seconds, the move of the ring at each second.
   Let the Mac sleep for a minute with a code open: ring, number and code agree at once after waking. With VoiceOver on, the seconds are read as before.

16. **The caret** (from b1618a5b). Half a second after the last letter the system's own caret takes the place of Blood's: the three `caret:` lines of section 2 and the line before them
   (window key must be 1, or macOS shows none). By hand in the field "Name", beside a field of the Swift app: does the caret change its width, height, colour or place when it
   is handed over, and does it blink alike? Does it go when another window gets the keys, and come back? In a password field, in a note, and in a sheet too; with a menu open
   over it. System Settings, Accessibility: with a caret that does not blink, does ours stand still? VoiceOver: is anything new read out?

## 6. Checked on Linux, and what is not

- The whole `pkg/ui` suite at b1618a5b: 2,168 passed and 1 failed. That one needs clang 19 (`#embed`); the machine has 18.
- 81 of 81 deliberately broken copies are caught (`mac/ui-probes/system/broken.py`).
- `mac/ui-probes/system/check-stub.sh <checkout>` is the type-check against the hand-written declarations in `stub-sdk/`.
- `mac/ui-probes/system/stack-stub.sh <checkout>` runs the host's own stacking of native views against stub classes: 6 of 6.
- **Known gaps:** a native view in a sheet lies above everything Blood draws, so a menu or an alert over it is covered by it: the app leaves the slot out meanwhile. no pop-up menu, menus or drops on Linux and Windows. Promised files (dragged from Mail, probably Photos) are not accepted as drops. A click straight into a
  native view gives it the keyboard; Blood now hears of it (`NativeFocus`). VoiceOver reads a native view after the page Blood draws (topic a11y).
- **Secrets:** a link or path waits in memory that is overwritten when Blood takes it. AppKit's own `NSURL` and `NSString` copies, and the `str` the app gets, are not.
  A dragged-out file is plain text where the user drops it.
- **Pictures:** Blood holds one copy, in memory, overwritten when it is read, dragged out, refused or forgotten, or when its window closes; there is no temporary file. The Linux
  test searches the whole process for a marked picture after each of these. A picture dragged out leaves the drag pasteboard once a folder has written it, otherwise after a
  minute. Not covered: AppKit's and the pasteboard server's copies, and what the other program keeps.
