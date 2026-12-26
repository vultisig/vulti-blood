# For the Mac agent: menus, look, files, links and native views (topic system)

Blood's toolkit on the branch `vulti/ui-system` of vultisig/blood. **Nothing here has run on a Mac.** The Objective-C was type-checked on Linux
against declarations written from memory, so a class or method of Apple's may differ. The first two steps find that out.

**Safe to run:** the probe opens a window of its own, takes the front for some 20 seconds, adds one item to the menu bar while it runs and
reads `/etc/hosts` by name only. It uses no network, no vault and no keychain, and does not touch the clipboard. It changes no system setting: light and dark are switched
for its own process.

## 1. Does Apple's compiler take it?

Apple silicon, Xcode's command line tools, stock Blood 0.0.23 in the `PATH` (the compiler fork is not needed).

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

It must end with **`24 ok, 0 failed`** and exit 0. Leave mouse and keyboard alone while it runs. Lines starting with `note:` are what Blood received.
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
grep note: /tmp/sysprobe.log        # link ...x=1, link ...x=2, file /etc/hosts
```

Quit it with Cmd+Q, then delete the bundle.

## 3. Size

`strip -x` the probe and give its size. Measured on Linux only: every `ui.app` program grows by 23 KB, one that uses menus, drops and system events by 44 KB; the
Mac's own Objective-C comes on top and was not measured.

## 4. The 400 MB while something ticks

```sh
/tmp/sysprobe-out/sysprobe memory | tee /tmp/sysprobe-memory.txt       # 81 seconds; a vmmap summary appears in it
```

Keep the window visible and touch nothing. Each line gives, at the end of a ten-second phase: the footprint, what Metal says this process holds, and the size of one drawable.

**Known from Linux:** 50,000 frames of the same page without a window or GPU stay at 4.2 MB. Layout, paint and encoding do not hold the memory.
**Computed from the source:** the renderer's own textures at this window size are three drawables, a 4 MB glyph atlas, and 4 MB or more each for colour glyphs and icons, some 60 MB in all.

| What you see | It means |
|---|---|
| the *bare window* line rises by as much as the ticking lines | Metal and its driver, for any program that draws once a second. Nothing to mend in Blood; fewer frames is the only lever |
| ticking is high, bare window is not, and the Metal column rises with it | the renderer holds textures or buffers. Send the vmmap summary |
| ticking is high, bare window is not, and the Metal column stays low | the window server's or Core Animation's surfaces: transparent layer, vibrancy view, more drawables than three |
| the rise grows with the window (700x560 against 1400x900) | surfaces; divide the rise by the size of one drawable to count them |
| nothing rises | gone since 0.0.22, or it needs the prototype's own page |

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

## 6. Checked on Linux, and what is not

- The whole `pkg/ui` suite: 1,983 passed and 1 failed, against 1,967 and the same 1 on the commit before. That one needs clang 19 (`#embed`); the machine has 18.
- 16 new tests pass; 18 of 18 deliberately broken copies are caught (`mac/ui-probes/system/broken.py`).
- `mac/ui-probes/system/check-stub.sh <checkout>` is the type-check against the hand-written declarations in `stub-sdk/`.
- **Known gaps:** no pop-up menu, menus or drops on Linux and Windows. Promised files (dragged from Mail or Photos) are not accepted as drops. A click straight into a
  native view gives it the keyboard without telling Blood. VoiceOver reads a native view after the page Blood draws (topic a11y).
- **Secrets:** a link or path waits in memory that is overwritten when Blood takes it. AppKit's own `NSURL` and `NSString` copies, and the `str` the app gets, are not.
  A dragged-out file is plain text where the user drops it.
