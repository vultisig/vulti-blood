# Blood iOS, stage 2: tests, the faults on screen, the background, the id, dark (DRAFT)

2026-12-27. Simulator "BloodIOS-first" (iOS 27.2, 402 by 874), headless throughout, shut down after. Compiler `blood-out/all-0.0.23`
(read only). Toolkit `vulti/ui-ios` at 1137f818. EXPERIMENT, a test vault of made-up data (`scripts/first.txt`), in the simulator's container.
Nothing pushed, nothing committed here. No cryptography touched.

**Toolkit:** `origin/vulti/ui-ios` was at 65272463 at the start (nothing to merge); fetched again at the end it is 1137f818 and holds
c8b2f3d2 and 1137f818: the local branch and the remote are the same commit. **No new toolkit commit**: no fault of this stage was the host's.

## 1. Tests: done

| | result | log (`stage-2/logs/`) |
|---|---|---|
| `entry_tests.blood` | 3 of 3, before my changes and after | `t-entry.log`, `f-entry.log` |
| `phone_walk.blood`, first.txt and again.txt | exit 0, both scripts to their end, before and after | `t-walkbuild.log`, `f-walkbuild.log` |
| toolkit `ios_surface_tests`, `ios_typing_tests` | 11 of 11 | `t-toolkit.log` |
| `check/check.sh` | FAILED as it was, mended, passes: BloodView.m, main.m, drive.m read | below |

`check.sh` as it was, whole: `clang: error: using sysroot for 'macOS 27.2' but targeting 'arm64-apple-ios17.4.0' [-Werror,-Wincompatible-sysroot]`
(a Mac's clang; `-Wno-incompatible-sysroot` added to check.sh). Then (`t-check2.log`):
`BloodView.m:340:26: error: property 'traitCollection' not found on object of type 'BloodView *'`, and after that `infoDictionary`, the
`window` property's `nonatomic`, `subviews`, `isKindOfClass:`: the stubs were behind sim-1's changes. The cloud's cd19c90e mends the same
five; I took its two stub files as they are and added only what this stage's main.m needs (background task, `getenv`, `setenv`).

Found on the way, in the driver and not the app: a second run into the same pictures folder read the log of the run before (run.sh now
removes it); `press` on a fresh install came before the first sheet (it now waits up to 5 s).
Seen once and not explained: on the simulator's very first boot the first screen stood without its sheet and with "? (?)" for the version
after 30 s; never again in some twenty launches.

## 2. Faults on screen

| | state | where | picture |
|---|---|---|---|
| (a) a sheet's dim stops at the safe area | done | `ios/ui_shell/entry.blood` | `small-room-and-dim.png` (right), `dark-2-and-switch.png` |
| (b) the home grid stops at the status area | done, as a stand-in | the same | `faults-home-open-login-settings.png` (left) |
| (c) the login's title is cut | done | `2-app-title.patch` | the same picture, third |
| (d) 300 by 500: the last lines run off | partly: it scrolls, and 16 points too much are gone | `3-app-home-height.patch` | `small-room-and-dim.png` (first two) |
| (e) Mac-only rows in Settings | done for SSH agent and the two browser rows | `1-app-mac.patch` | before: `before-settings.png`; after: `faults-…png` (right) |

- (a), (b): the screens are drawn inside the bars, so nothing of theirs can reach under them. `picture_of` now lays four pieces round the
  app: the dim's colour when a sheet's dim is declared in the frame (a style that is `overlay`, `blocks_input` and has a colour that is
  seen: all eleven dims of `blood/ui_app` are that), else on the home screen the grid's lines at the same places. The dim also goes over
  the "software key" line, which a sheet did not cover. They take no touch and are no sheet. STAND-IN: the right mend is that the screens
  know the bars (an `App.edge`), which is shared code.
- (b) "software key at the very top edge": it is the first line under the status bar by the screens' design; the grid now runs through it. Not moved.
- (d): the home page was 16 points higher than its room whenever the software-key line shows (`v.vp().h` is the window's, not the
  screen's): the patch takes the lines over every screen off. In 300 by 500 the page is still higher than the room and scrolls (second picture).
- (e): one switch `App.mac` (default true; `entry.blood` says false), as the released `isMac` and `#if os(macOS)` at VaultViews.swift 1834, 1837.
  No row for agents is in Settings on the phone's screens as they are.

Patches (`stage-2/`, each `-p1` from the repository's root, in this order; checked: all four apply, and give the files that were built):
1. `1-app-mac.patch`: the switch `App.mac`; a phone's Settings has no SSH agent and no browser-extension rows, as the released app.
2. `2-app-title.patch`: beside a page's name a phone needs 190 points for the way back and two signs, not the Mac's 360 (needs 1).
3. `3-app-home-height.patch`: the home page is as high as the screen under the lines that stand over it, not as the window.
4. `4-app-own-name.patch`: the iPhone app's identifier and groups, beside the Mac's (item 4).

`ios/ui_shell/workspace.sh` puts `stage-2/[0-9]-app-*.patch` onto the workspace's copy alone; `blood/ui_app` is untouched. **`entry.blood`
needs patch 1 to compile** (`s.mac`).

## 3. Safety as the released app does it: done in the simulator

- **Lock in the background**: `first.txt` now ends with `out away` (run.sh brings Settings to the front and ours back) and passes whole,
  51 lines, "until Unlock: done" (`first-5-script.log`). With a password revealed, and with the Settings sheet up: back on the locked home
  screen both times (`background.png`, `bg-cover-script.log`).
- **Unless a pair is under way**: `left` asks `App.in_flow()` first. "Add device" with its code on screen, then the background: the same
  screen after, not locked (`flow-script.log`). main.m holds iOS's background time and looks every 2 s while that is so
  (`vulti_ios_busy`), as `endWhenNotSharing`.
- **`bye` first**: the lock is the screens' own `App.lock`; NOT seen going out, there is no second device here.
- **The cover**: a plain window from `sceneDidEnterBackground`. What iOS kept (`Library/SplashBoard/Snapshots`, four pictures, each
  decoded with `sips` and its colours counted, `kept-pictures.txt`): **1 colour each**, with a revealed password, with a sheet, with a pair
  under way. The check can fail: with `NO_COVER=1` (simulator builds only) two of the four have 4922 and 5470 colours and show the login
  with its password and the Settings sheet (`background.png`, fifth and sixth). So without the cover it WOULD be a fault; with it, none.
- On the way back the locked picture is drawn before the cover goes.

Not as the released app, in the shared screens, not changed: `backgrounded()` also leaves the screens of a way in (scanning, key open,
vault name, ...) for the home screen; here a lock that finds no open vault does nothing.

## 4. The id

**For the owner:** `own_name.blood` is "the one setting of what this app is on a Mac", read by the Mac's bundle scripts and Windows too,
and `tests/own_name_tests.blood` asserts that none of its names is `org.vulti.blood`, because that is the first experiment app's on a Mac.
Changing `ID` in place would give the Mac's screens app the first app's keychain items, group and settings. So the patch ADDS
`PHONE_ID = "org.vulti.blood"`, `PHONE_GROUP = "group.org.vulti.blood.shared"`, `PHONE_SHARED = "org.vulti.blood.shared"` and leaves the
Mac's lines. If the owner meant every system, that is another, larger change.

`build.sh` reads the names from the workspace's copy, so the simulator's build is `org.vulti.blood` now (`made: … (org.vulti.blood)`);
without the patch it falls back to `ID`. Display name and folder (`NAME`) are unchanged.

What carries `org.vulti.blood.screens` (searched, outside `reports/`):
- `blood/ui_app/core/own_name.blood`: `ID`, `SHARED`, `SAFARI`, `HOST` (`com.vulti.blood.screens.host`).
- Read from them on a Mac: keychain services `own()` = `ID` and `shared()` = `SHARED` with its access group (`on_mac/keys_mac.blood`,
  `on_mac/host_mac.blood`, `mac/ui-shell/extensions/fill/fill_mac.blood`); the app group (`own_name.group`, `VultiAppGroup`); `may_start`
  and `another_runs` (`on_mac/real_app.blood`, `watched.blood`); Safari's extension (`screens/d_browsers.blood`); the browsers' host
  (`core/extension.blood`); `mac/ui-shell/own-name.sh`, `bundle.sh`, `extension/own.py`.
- `blood/ui_app/broken.sh` 99 to 101 and `tests/own_name_tests.blood`.
- Windows: `windows/ui_shell/real_app.blood:26`, `windows/pkg/installer.nsi:6`, `checks/windows/installer.sh:10`.
- iOS today: only `CFBundleIdentifier` in build.sh's Info.plist and the guards of build.sh and run.sh. The iPhone app has no keychain
  item, app group or Bonjour entry yet (keys are a file; `NSBonjourServices` is not in the Info.plist); `_vultiblood._tcp` has no id in it.
- Words: `reports/ios/ui-plan.md` ("Keys": bundle, app group and keychain group).

## 5. Dark, and the host's functions: partly

- Dark: home, key, name with the keyboard, list, login, Settings, the Add menu (`dark-1.png`, `dark-2-and-switch.png`); the look changed
  twice while the app was open and the screen followed (last three of the second picture).
- Clipboard, measured by the board's length alone: a copied password (11 bytes) was gone **60.0 s** after it was seen, with the app in
  front (`clip-front.txt`), and **60.0 s** with the app ended 2 s after the copy (`clip-ended-measure.txt`): the system's expiry does it.
  "This device only" cannot be seen in a simulator.
- The app's archive asks for 12 `blood_ui_*` names and BloodView.m has all: `a11y_update`, `clipboard_forget`, `clipboard_write`,
  `clipboard_write_secret`, `field_offsets`, `font_metrics`, `image`, `image_release`, `measure_text`, `present_frame`, `set_ime_cursor`,
  `system_set` (answers 0). Seen working here: all but `system_set`, and `clipboard_forget` by itself.
- **Not done: text size, Bold Text, more contrast.** The screens' fonts are fixed sizes (`look.font`) and this branch of the toolkit has
  no text scale: an event would have nobody to hear it. Needs the screens first.

## The coordinator's addition: build size

Adopted in build.sh: `-Wl,-x -Wl,-deduplicate -Wl,-no_function_starts` beside `-dead_strip`, and `strip` before codesign; `VB_DEBUG=1`
leaves them out. Not adopted: `--strip-blame`, `--opt`, `--lto`, `-no_compact_unwind`.

| simulator build | binary | all files of the .app |
|---|---|---|
| `VB_DEBUG=1` (as before) | 13,711,600 | 14,995,381 |
| default now | 10,521,104 | 11,804,885 |

first.txt (49 done, then `leave: NO` as it then was) and again.txt (11 done) on the small build: `again-small-script.log`. Unsigned device
build links: 10,449,520 (`build-device.log`).
"Early Metal": ported, two lines at the start of `main` (the toolkit has `ui_metal_begin_early`); first.txt passes whole with it. Its
effect on the start was not timed by me. "Lazy text field": NOT ported, there is nothing to port: BloodView has no `UITextField`.

## ui_shell.patch and the cloud's cd19c90e

`stage-2/ui_shell.patch` is the whole diff of `ios/ui_shell` against HEAD (13 files). Overlap with cd19c90e: `check/stubs/Foundation/Foundation.h`
and `workspace.sh`'s `PIN` line are the cloud's lines exactly; `check/stubs/UIKit/UIKit.h` is the cloud's file plus one hunk of mine
(`UIBackgroundTaskIdentifier`, `beginBackgroundTaskWithName:`, at `UIApplication`). Nothing else of mine is in that commit.

## Copies of a secret left

- Nothing new in the host. The cover hides the last frame; the Metal layer itself still holds that frame until the app draws again on
  its way back (nothing is drawn in the background, iOS forbids it).
- The clipboard, 60 s, as above.
- Test data in what I wrote: `background.png` shows the made-up test password revealed, as the script does it; `ui_shell.patch` has
  first.txt's lines as context. No log has a passphrase or password (searched); `tree` lines have the test vault's name.

## Still wrong on screen

- Under a sheet the round Add button shows through the dim's corner (its box is `overlay`; `before-settings.png`).
- "Last used today 18:51" at 22:52 local: the time is not the phone's zone. The same line touches the card's lower edge.
- Mac's words on a phone: "System Settings › General …" (released iOS: "Settings › General …"), "or drop it here", "This computer" in a setup's name.
- "software key" stays brown in the red look.
- On a phone the screens' own ids (`App.base`) do not know the phone's two boxes above `root`: nothing focuses a first field by itself.
- (d) as said: a room of 300 by 500 scrolls.

## What I did not do

- No real finger, fling, edge swipe, Home press (another app was launched instead), VoiceOver session, fold; iPhone Duo left alone.
- No test of the new "pair under way" rule in `entry_tests.blood` (a vault's key picture is too slow for a test); shown in the simulator only.
- The four app patches were built and run only in the iOS workspace: `blood/ui_app`'s own tests were not run with them.
- Text size, bold, contrast; haptics; `bye` on the wire; a signed device build; any toolkit change.
