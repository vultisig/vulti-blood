# The cloud's iOS host and shell, first met by Apple's compiler and a simulator (sim-1)

Mac, Xcode's iPhoneSimulator 27.2 SDK, compiler `blood-out/all-0.0.23/blood` (read only). Simulator "BloodIOS-first" (iOS 27.2, a 402 by 874
phone), headless: no Simulator window was opened. Toolkit `vulti/ui-ios` at 65272463, repository `main` at d663e17b.
EXPERIMENT, test vaults alone: the vault's name and passphrase are those of `ios/ui_shell/scripts/first.txt`.

## In one line

One slip stopped the compiler (`memset_s`). With that mended, the app builds, starts, and both scripts run to their end at the first try:
a new vault, its code and picture key checked, a login saved, the app started again, the vault opened by the picture key, the login found.

## Build, unchanged

    export PATH=<blood-out>/all-0.0.23:$PATH BLOOD_SRC=<toolkit clone> BLOOD_STD_STORE=<a std store>
    nice -n 15 ios/ui_shell/build.sh sim OUT

The Blood archive was built ("ok: built vulti_app"). clang stopped at the first file. Whole output: `sim-1/build-unchanged.log`.

    pkg/ui/ios/BloodView.m:202:9: error: use of undeclared identifier 'memset_s'; did you mean 'memset'?
    pkg/ui/ios/BloodView.m:202:53: error: too many arguments to function call, expected 3, have 4
    pkg/ui/ios/BloodView.m:620:5: error: use of undeclared identifier 'memset_s'; did you mean 'memset'?
    pkg/ui/ios/BloodView.m:620:25: error: too many arguments to function call, expected 3, have 4
    4 errors generated.

Mended: `#define __STDC_WANT_LIB_EXT1__ 1` before the first header of BloodView.m (local commit c8b2f3d2 on `vulti/ui-ios`, not pushed).

## Build, after that (`UI_TREE=<toolkit clone>`): passes

Whole output: `sim-1/build-after-memset.log`. One warning, no error, no link error:

    ios/ui_shell/main.m:52:29: warning: 'atomic' attribute on property 'window' does not match the property inherited from 'UIWindowSceneDelegate' [-Wproperty-attribute-mismatch]

and the build's own note `build: __getdirentries64 is in it (reports/ios/ui-plan.md)`. 13663152 bytes, not stripped.
metal_mac.m, main.m, drive.m and the link had nothing else to say.

## Run

    FRESH=1 TIME=70 ios/ui_shell/run.sh <simulator> "OUT/Vulti Blood Screens.app" SHOTS ios/ui_shell/scripts/first.txt
    TIME=25 ios/ui_shell/run.sh <simulator> "OUT/Vulti Blood Screens.app" SHOTS2 ios/ui_shell/scripts/again.txt

- It started at once; no crash, no trap, nothing from `view.failed`.
- `first.txt`: every line "done" down to `tree`; `leave: NO`, as the script says for the simulator (`sim-1/first-script.log`).
- `again.txt` (the app started again, same container): every line "done" (`sim-1/again-script.log`).
- run.sh's one fault: `simctl launch --stderr=PATH` opens PATH inside the simulator's own folder when PATH is under /tmp or /private/tmp,
  so `SHOTS/log.txt` was not where run.sh looked and it printed nothing. Mended (below).

Pictures (`sim-1/`): `0-unchanged-brown.png` the list as the cloud's build draws it; then with the red look: `1-secret-typing.png`
(the keyboard is the system's, in its "Passwords" form; the fields show dots), `2-qr.png`, `3-list.png`, `4-reopened-login.png`.

## What was changed, and where

Toolkit, two local commits on `vulti/ui-ios` (also as `sim-1/toolkit-fixes.patch`):
- c8b2f3d2 the `memset_s` line above.
- 1137f818 two things for a room that changes while the app runs (found in host-1.md, step 3): the scale is `traitCollection.displayScale`
  and not `window.screen.nativeScale`; and the keyboard's guide is read from the layout unless the keyboard is moving.

`ios/ui_shell`, in the working tree, not committed; the diff is `sim-1/ui_shell-fixes.patch` (76 lines added, 11 removed):
- workspace.sh: the red look by default. `reports/handoff/ios/red-look-1/red-palette.patch`, its paths cut to the workspace's `app`,
  is handed to `blood/ui_app/workspace.sh`; `VB_LOOK=none` for the screens as they are, `VB_LOOK=<patch>` for another. `blood/ui_app` is untouched.
- run.sh: finds the log where simctl put it; `SCREEN=N` names the screen for pictures (a simulator with two needs it: iPhone Duo).
- main.m: `nonatomic` on `window` (the warning); a fifth line in `begun`, the bundle's version.
- entry.blood: a layer `OnPhone` that answers `Now.Version` from that line and hands everything else to `app.host.Desk`; four lines
  are still taken, so `entry_tests.blood` and `phone_walk.blood` call it as before. The first screen said "Version ? (?)", now "Version 26.6 (1)".
- drive.m: steps `touch X Y`, `scroll DY X Y`, `back`, `size W H`, and a line of the view's room in `tree` (host-1.md says what each proves and does not).

## Not done here

- `entry_tests.blood`, `phone_walk.blood` and `check/` were not run after the change to entry.blood.
- `build.sh device` was not run (no identity, no device).
- The bundle id stays `org.vulti.blood.screens` (own_name.blood); not mine to change.
- `tree` prints VoiceOver's names, and the open vault's name is one of them (a tab): it is in the log of a run.
