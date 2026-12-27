# The iPhone host, step by step, on the cloud's code (host-1)

Continues `sim-1.md`: same machine, same build, the red look by default. Everything below ran on the cloud's BloodView and shell with
the fixes of sim-1.md; my own earlier host is set aside and nothing of it is in the tree except the pieces named here.

HOW IT WAS DRIVEN, and what that leaves unproved: the simulator tool that sends real touches and folds the Duo refused both of my
simulators ("Claude doesn't have access to ... for this call"), so every step was made by `drive.m` inside the app and pictures by
`simctl io screenshot`. A `press` is VoiceOver's activation; `touch`, `scroll`, `back` enter at BloodView's own methods. UIKit's delivery
of a real finger to the view, the fling's physics, the edge recognizer and a real fold were NOT exercised by anything.

## Rebuild and run

    export PATH=<blood-out>/all-0.0.23:$PATH BLOOD_SRC=<toolkit clone at 1137f818> BLOOD_STD_STORE=<a std store>
    UI_TREE=$BLOOD_SRC nice -n 15 ios/ui_shell/build.sh sim OUT          # red; VB_LOOK=none for the screens as they are
    xcrun simctl boot <simulator>                                         # headless
    FRESH=1 TIME=70 ios/ui_shell/run.sh <simulator> "OUT/Vulti Blood Screens.app" SHOTS ios/ui_shell/scripts/first.txt
    SCREEN=1 TIME=11 ios/ui_shell/run.sh <iPhone Duo> "OUT/Vulti Blood Screens.app" SHOTS <a script>

Last build: no warning, no error, 13690624 bytes.

## Steps

| step | state | shown by |
|---|---|---|
| 1 version | done | "Version 26.6 (1)" in `host-1/phone-resize.log`, `host-1/duo-outer-again.png`. Ported from mine: the `OnPhone` layer (sim-1.md) |
| 1 the layer fills the screen, the app gets the insets | done, the cloud's, one thing wrong | `sim-1/3-list.png`; room line "402 by 874 ... inside 0 62 0 34". Wrong: a sheet's dim covers the safe area only (`host-1/settings-scrolled.png`: the strips above and below stay light) |
| 2 buttons | done by the driver | `sim-1/first-script.log` (49 lines done); `touch 200 580` opens the login, `touch 372 104` Settings (`host-1/touch-scroll-back.log`) |
| 2 scrolling | partly | `scroll 300 200 500` moves Settings ("SSH agent" comes to y 234), `scroll -120` back (same log, `host-1/settings-scrolled.png`). Through the hidden scroller's offset, animated; no finger, so fling and rubber band unseen |
| 2 back | partly | `back` (Escape, what the edge swipe sends at its end) closes Settings: the list is back (same log). The recognizer itself unseen |
| 3 size changes while running | done on the view, a fold not made | below |
| 4 typing, secret entry, a TEST vault, unlock, the list | done, the cloud's | `sim-1/1-secret-typing.png`, `sim-1/3-list.png`, `sim-1/4-reopened-login.png`, both script logs |
| 5 clipboard | partly | Copy username: the simulator's board read "lamp". Copy password: 11 bytes on the board (length only read), 0 bytes 100 s later. The exact time, and "this device only", not measured |
| 5 the rest of the 39 | not done | not gone through against the first-screen report's table |

## Step 3 and iPhone Duo

The app's settings are right for a room that changes: a launch screen (`UILaunchScreen`), no `UIRequiresFullScreen`, the scene life
cycle, no main screen, no orientation or idiom asked anywhere in BloodView.m, main.m or drive.m; all four insets are read, each on its
own, and again when they change. One line read the scale from `window.screen.nativeScale`; it is now the view's `traitCollection.displayScale`.

On the Duo simulator (booted headless, its hinge never moved, shut down after): the outer screen is 466 by 678 at 3x with insets
0 0 84 34: the clock and signal sit in a column on the RIGHT. The app keeps out of it and fills the rest (`host-1/duo-outer.png`).
The inner screen (2007 by 2853 px) was dark throughout: nothing was seen on it.

`size W H` sets the view's frame while the app runs, the nearest I could come to a fold:
- phone, 300 by 500, 402 by 700, back to the window's: laid out anew each time, no restart (`host-1/phone-resize.log`, `host-1/phone-300x500.png`).
- Duo, 300 by 400 (`host-1/duo-300x400.png`) and back: A FAULT FOUND. The width came back, the height stayed that of 400
  (`host-1/duo-stale-before-fix.png`; "Version" at y 387, was 624). Cause: BloodView read the keyboard guide's place from what is on
  the glass, a frame behind the layout, and no frame followed. Mended in the toolkit (1137f818): the layout's place unless the keyboard is
  moving. After: `host-1/duo-resize.log`, `host-1/duo-outer-again.png`; first.txt run again whole on the phone with it, the keyboard as before.

Not shown: the fold itself (closed, half open, open), the move from one screen to the other, the scale changing, landscape (the
shell is portrait only: Info.plist and `supportedInterfaceOrientations` in main.m; on an open Duo that may be the wrong choice, the owner's to say).

## Copies of a secret left

What I saw, and read in BloodView.m; I did not audit the Blood side this round.
- Each key arrives as an NSString of UIKit's (`insertText:`): not ours to wipe. BloodView copies its bytes to a buffer and wipes it (`memset_s`, both places).
- A secret field hands the keyboard no text: dots and a length (`sim-1/1-secret-typing.png`).
- The system keyboard's own process holds what it holds.
- The clipboard holds a copied password until it is forgotten (seen gone within 100 s).
- The driver: the test passphrase is in the script file and in the app's environment (`VB_SCRIPT`), simulator builds only. The log says "type: done"
  without the text: no passphrase or password in any log (searched). The vault's name is in the log, as a tab's name in `tree`.
- The app switcher's cover and the lock on leaving (main.m) were not exercised: `leave` cannot press Home.

## Wrong on screen

- A sheet's dim stops at the safe area (above).
- "software key" label stays brown in the red look (the palette patch does not reach it).
- Settings shows the Mac's rows on a phone ("SSH agent ... stays in the menu bar").
- The login's title is cut to "amber.ex…" beside free room.
- In a room of 300 by 500 the locked screen's last lines ("Needs your key", the version) run off the bottom (`host-1/phone-300x500.png`).
- On the Duo's outer screen the first screen's grid lines stop at the column's edge, leaving a plain strip.

## Of mine, not ported

EV_LOOK (text size, bold, contrast), `Surface.room_changed`, the back swipe's preview, `blood_ui_font`, `gpu_fence`, `now_ns`,
`window_display`, `system_get`: the cloud's host ran every screen of both scripts without them, so none was needed to get this far.
Larger text and the bold setting are the first I would bring over.

## What I did not do

- No real touch, fling, edge swipe, fold, Home press, VoiceOver session, hardware keyboard, dark look.
- No run of `entry_tests.blood`, `phone_walk.blood`, `check/`, or the toolkit's `ios_*_tests.blood` after my changes.
- No device build. Nothing pushed. No cryptography touched.
