# For the Mac agent: menus, look, files, links and native views (topic system)

Blood's toolkit on the branch `vulti/ui-system` of vultisig/blood. **First Mac run, 2026-12-26: `system-mac.md`.** Steps 1 to 3 passed
after three lines, now in the branch. Open: step 4, rewritten since, and step 5.

**Safe to run:** the probe opens a window of its own, takes the front for some 30 seconds, adds one item to the menu bar while it runs and
reads `/etc/hosts` by name only. It uses no network, no vault and no keychain, and does not touch the clipboard. It keeps one window frame in its own settings and removes it at the end. It starts itself once as a second process, which puts a made-up picture on a pasteboard of its own, and writes that picture once into a new temporary folder that it deletes. It changes no system setting: light and dark are switched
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

It must end with **`47 ok, 0 failed`** (24 in the first run, 36 before pictures, 42 before the date field) and exit 0. Leave mouse and keyboard alone while it runs. Lines starting with `note:` are what Blood received.
Send the line `pieces of the pictures' mark left in memory` too. It is not judged: Blood's own copies are wiped (searched on Linux), but AppKit's
`NSData` from the pasteboard is not ours to overwrite. 6 is one whole copy, so the figure says how many AppKit leaves.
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

**The first run (`system-mac.md`) does not answer the question, through two faults of the probe:**

- "Still" was not still. The memory run asked Blood twice a second whether to tick, and each question redrew the page. So all its phases drew.
- The bare Metal window ran inside Blood's process, after any fixed cost of using Metal had been paid. It showed only what a second window adds.

What it does show: of 255.6 MB, 184 MB is "owned unmapped (graphics)", while Metal counts 45 MB for the process. **Drawable count, pixel format, backing scale and kept frames all
live inside those 45 MB**, so changing them cannot remove the 184. A window three times as large added 23 MB in all, so the 184 does not follow the window either. (The format is
4 bytes a pixel already, and the source keeps no history of frames beyond the drawables.) The one reading of 367 MB came with no rise in Metal's count and did not repeat.

**The new run** gives each case a process of its own, draws for 7 seconds, then stands truly still:

```sh
mac/ui-probes/system/build.sh ~/blood-ui /tmp/sysprobe-out
mac/ui-probes/system/memory.sh /tmp/sysprobe-out 2 | tee /tmp/memory.txt      # 10 cases, two rounds, some 5 minutes; windows come and go
```

Leave the Mac alone meanwhile, and give the table and `vmmap-blood.txt`, `vmmap-bare-metal-draw.txt`, `vmmap-bare-swiftui.txt`.

| Guess | The case that decides it | If so |
|---|---|---|
| Metal's driver costs this much in any program that draws | `bare-metal`, `bare-metal-draw`: "graphics" near Blood's while drawing | not Blood's to mend, except by drawing less often |
| it goes away when nothing is drawn | "still" against "drawing"; `blood-never-ticks` | a still window is the figure to compare; a ticking code could be drawn by a layer of its own |
| Blood's shaders and pipelines | `blood` high, `bare-metal-draw` low, the three layer cases unchanged | build pipelines when first needed; I would then write a probe for each |
| the see-through canvas | `blood-opaque-layer` lower | make the canvas opaque where the page has a background |
| the views behind the canvas | `blood-no-backdrop` lower | make them only when a sidebar or glass asks for them |
| three drawables | `blood-2-drawables` lower, by one drawable at most: 6 MB, or 19 MB for the large window | two drawables; costs smoothness at 120 Hz |
| Blood is lighter than SwiftUI | `blood` against `bare-swiftui`, both moments | the owner's question. `bare-appkit` is the floor |

Known from Linux: 50,000 frames of this page without a window or GPU stay at 4.2 MB.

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

## 6. Checked on Linux, and what is not

- The whole `pkg/ui` suite at 5a7c038b: 2,043 passed and 1 failed; `vulti/ui-all` at dff512b0: 2,026 and the same 1. a867a941 adds one line of test to that. That one needs clang 19 (`#embed`); the machine has 18.
- 40 of 40 deliberately broken copies are caught (`mac/ui-probes/system/broken.py`).
- `mac/ui-probes/system/check-stub.sh <checkout>` is the type-check against the hand-written declarations in `stub-sdk/`.
- **Known gaps:** no pop-up menu, menus or drops on Linux and Windows. Promised files (dragged from Mail, probably Photos) are not accepted as drops. A click straight into a
  native view gives it the keyboard; Blood now hears of it (`NativeFocus`). VoiceOver reads a native view after the page Blood draws (topic a11y).
- **Secrets:** a link or path waits in memory that is overwritten when Blood takes it. AppKit's own `NSURL` and `NSString` copies, and the `str` the app gets, are not.
  A dragged-out file is plain text where the user drops it.
- **Pictures:** Blood holds one copy, in memory, overwritten when it is read, dragged out, refused or forgotten, or when its window closes; there is no temporary file. The Linux
  test searches the whole process for a marked picture after each of these. A picture dragged out leaves the drag pasteboard once a folder has written it, otherwise after a
  minute. Not covered: AppKit's and the pasteboard server's copies, and what the other program keeps.
