# For the Mac agent: menus, look, files, links and native views (topic system)

Blood's toolkit on the branch `vulti/ui-system` of vultisig/blood. Mac runs so far: `system-mac.md` (24 checks passed) and `system-mac-2.md`
(41 of 42, one test failed). **Next: steps 1 and 2 again; they answer what the second run left open:**

| Second run | Cause | Now |
|---|---|---|
| The quit test ends with 68 | a fault of the toolkit's, found by reading and shown on Linux only for the queue itself: a system event nobody reads ended every wait at once, so the run loop, and the quit in it, got no turn. It takes a program that never reads system events and has no window; an app on `ui.app` reads them | mended; step 1 must pass whole |
| 30,720 lines about colour spaces | the probe's own test picture, painted with a named system colour. No picture of Blood's | mended; there should be none |
| 18 pieces of the mark in memory | not yet known. One copy (6) was the probe's own, made just before it searched. The mark is 48 made-up bytes behind the test picture's end; the search looks for them in six pieces | the probe wipes its copy, first lets AppKit read the picture without Blood, and says where in memory each piece lies |
| "dragged to a program: it can take the bytes" fails | not yet known, and not to be told from Linux | another process now takes the bytes, as a real receiver does, from three kinds of offer |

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

It must end with **`49 ok, 0 failed`** and exit 0. Leave mouse and keyboard alone while it runs. Lines starting with `note:` are what Blood received.
**Send the whole output.** These lines matter whether the checks pass or not:

- `N pieces at ..., region kind K`: where the picture's mark lies. Kinds 1 to 12 are malloc. 6 pieces are one copy.
- `pieces of the pictures' mark left: A by AppKit alone, B after Blood's drop`.
- `Blood's provider: written .., types ..; read in this process: ..`, the two lines like it, and `another program got: ..`. If only "bytes at once" arrives, the
  promise is the fault and I change it; if none does, not even the plain item's, it is the probe.

If only "status item" fails, look at the menu bar: finding the item uses a private name of AppKit's that may have changed, so judge it by hand (step 4).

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
- **Not shown:** what the 141 MB are for.
- **What follows for the app:** let a window that shows nothing new stand still. One code that ticks keeps all of it in use (`system-audit.md`, first line).

**To run**, after step 2, some 3 minutes, windows come and go:

```sh
mac/ui-probes/system/parts.sh ~/blood-ui /tmp/sysprobe-out 2>&1 | tee /tmp/parts.txt     # send the whole of it
```

A bare Metal window takes on what Blood's renderer has, one thing at a time, with Blood's own compiled shaders, and says what each adds while it draws 20 frames a second.
Then Blood's own window, saying what it makes and how the memory follows. The figures come from the process itself (`task_info`, the graphics it is charged for). Before reading
on, compare one with `vmmap`: Blood's highest should be near the 311 MB of the second run. If not, the ledger counts something else, and only the blocks at the end hold.

| Question | Where it shows | What would follow (the render session's to mend) |
|---|---|---|
| Is it the pipelines? | "pipeline .. made" and "and drawn with" add a like amount each, in both orders | fewer pipelines, or one shader for several kinds |
| Is it the copy pass? Blood uploads glyphs with one, a bare window has none | "a copy pass into it" adds a large step, in both orders | upload glyphs without a copy pass, or only in frames that have new ones |
| Is it a fixed cost of the first new kind of work? | the large step comes with whatever is first, and moves when the order is turned round | little to gain by removing any one thing |
| How long until it goes, and does letting go of pipelines or the queue hasten it? | the three "let go" runs, half a second a line | if dropping them helps: let go when a window has stood still. If not: nothing to do, the driver does it |
| How often may a still window draw? | "one frame every ..": the slowest rate at which the lowest figure falls | the rate a ticking code should keep to |
| What does it cost to come back? | "last frame" of "one frame after that" | whether letting go would be seen |

What this cannot say: the rectangle it draws is empty, so a cost that comes only with much to draw is missed. Blood's own trace would show that.

## 4b. The words of the standard menus

```sh
mac/ui-probes/system/menuwords.sh /tmp/sysprobe-out      # half a minute, a window comes and goes eleven times
```

Send `/tmp/sysprobe-out/menu-words.tsv` whole and what the command prints: some 30 lines for each of 11 languages. If a count is 0, or all languages read alike, say so.

## 5. With a person

`/tmp/sysprobe-out/sysprobe` with no argument.

1. Right-click and two-finger click a login in the list: a native menu, "Not now" grey; "Copy login N" names the right one.
2. Drag two files from Finder over "Drop files here": it turns green and the pointer shows a plus; elsewhere in the window it does not.
3. Drag from "Drag a file out of here" to the desktop and to Mail: a file `probe note.txt` with one line of text.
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

## 6. Checked on Linux, and what is not

- The whole `pkg/ui` suite at 14f06bb7: 2,078 passed and 1 failed. That one needs clang 19 (`#embed`); the machine has 18.
- 47 of 47 deliberately broken copies are caught (`mac/ui-probes/system/broken.py`).
- `mac/ui-probes/system/check-stub.sh <checkout>` is the type-check against the hand-written declarations in `stub-sdk/`.
- **Known gaps:** no pop-up menu, menus or drops on Linux and Windows. Promised files (dragged from Mail, probably Photos) are not accepted as drops. A click straight into a
  native view gives it the keyboard; Blood now hears of it (`NativeFocus`). VoiceOver reads a native view after the page Blood draws (topic a11y).
- **Secrets:** a link or path waits in memory that is overwritten when Blood takes it. AppKit's own `NSURL` and `NSString` copies, and the `str` the app gets, are not.
  A dragged-out file is plain text where the user drops it.
- **Pictures:** Blood holds one copy, in memory, overwritten when it is read, dragged out, refused or forgotten, or when its window closes; there is no temporary file. The Linux
  test searches the whole process for a marked picture after each of these. A picture dragged out leaves the drag pasteboard once a folder has written it, otherwise after a
  minute. Not covered: AppKit's and the pasteboard server's copies, and what the other program keeps.
