# Release builds

One command per platform makes, from a clean checkout, the package the owner signs and uploads. Nothing here signs
for distribution, notarizes, uploads or publishes: those steps are the owner's, in
`reports/production/release-steps.md`. Nothing here says the apps are ready: that is the ledger's to say.

    sh release/build.sh linux-amd64 /somewhere/new
    sh release/build.sh windows-x64 /somewhere/new        # and windows-arm64
    sh release/build.sh android /somewhere/new        # an unsigned .apk and .aab for arm64-v8a: reports/production/android.md

| File | What it is |
|---|---|
| `version` | **the one place** for the version and the build number of every app, extension and package |
| `pins` | **the one place** for the compiler, the toolkit and every downloaded tool, each with its SHA-256 |
| `lib.sh` | read by every build script: the version, the pins, the switch, the names |
| `tools.sh` | fetches what `pins` names, and refuses a file with another SHA-256 |
| `build.sh` | the one command; ends with the check |
| `check.py`, `forbidden.tsv` | searches what was built, packages inside packages too, for everything of a test or a lab |
| `names.py` | writes the version and, in a release build, the app's names into a workspace |
| `linux.sh`, `windows.sh` | a platform's steps, called by `build.sh` |

## The switch

`VB_KIND=release` (set by `build.sh`; anything else builds with `test`, the default). Honoured by:

- **the Blood code**: `blood/ui_app/workspace.sh`, where every platform's workspace begins, lays
  `blood/ui_app/in_release/*.blood` over the app's files of the same name, the way `on_mac/` is laid for a Mac.
  `in_release/by_words.blood` calls no driver, so the compiler leaves the driver out (walks, the window over a test
  folder with its key in a file, the tests' network names); `in_release/build_kind.blood` hears no test variable.
  A platform adds its own `in_release/` beside its workspace script: `android/ui_shell/in_release/` is laid over the
  phone's files by `android/ui_shell/workspace.sh`.
- **the switches of Blood's runtime and toolkit** (`BLOOD_RT_*`, `BLOOD_PROFILE_*`, most of `BLOOD_UI_*`): `blood/ui_app/in_release/no_switches.c`, in the
  app and its helpers, takes them out of the environment before the runtime looks. Their names stay in the program, so `switches.py` runs what was
  built and wants 0 bytes of a profile; `--must-write` on a test build is the check of that check.
- **the C beside it**: `#ifndef VB_RELEASE`, and `-DVB_RELEASE` from the workspace script (`android/ui_shell/phone.c`), with `-DUI_RELEASE` for the toolkit's host.
- **every packaging script**, through `lib.sh`: version from `version`; names from the environment; the commit's
  time on every file.

Then `check.py` proves it on what was built. A release build that still holds a needle of `forbidden.tsv` fails.
`check.py --must-find N` is the check of the check: a test build must show at least N.

## What a release build takes from the environment

No default. A value that is missing, a lab's (`…screens`, `.lab`, `preview`, a personal team) or the released
app's (decision 73) stops the build with a message.

| Variable | Is | Used by |
|---|---|---|
| `VULTI_APP_NAME` | the name people see | all |
| `VULTI_BUNDLE_ID` | the app's identifier; extensions, groups and keychain names are made from it | Apple, Windows |
| `VULTI_HOST_NAME` | the browsers' native messaging host | desktop apps, extensions |
| `VULTI_TEAM` | the Apple team | Mac, iPhone, watch |
| `VULTI_ANDROID_ID` | the application id; on Android also what `VULTI_BUNDLE_ID` would be, if that is not set | Android, Wear |
| `VULTI_CHROME_ID`, `VULTI_EDGE_ID` | the extension's ids as the two stores gave them at the first upload (`-`: not in that store); the app's host file allows them | desktop apps |
| `VULTI_WINDOWS_UPGRADE_CODE` | the MSI's upgrade code | Windows |

Signing identities, keystores, passwords and notary profiles are never read by a release build: the owner's
signing step takes the unsigned package.

## Same inputs, same bytes

A release build is of a commit (`build.sh` refuses a checkout with changes), with the pinned compiler (checked by
SHA-256 on Linux x86-64) and tools, and `SOURCE_DATE_EPOCH` = the commit's time. What was built twice and compared
is in `reports/production/release.md`, with what is not reproducible and why.

## Windows

`build.sh windows-x64` and `windows-arm64` (`windows.sh`) make `<name>-<version>.<build>-windows-<arch>-setup.exe`: the NSIS installer for one
account, and the same files as `….msi` (`windows/pkg/msi.py`, by `wixl`, also for one account), both UNSIGNED, with the app, its two helpers, the font, the words and the licence. On Linux, with the tools of
`windows/pkg/toolchain/get.sh` (each download in `pins`), `makensis`, and `blood` on the path with `BLOOD_SRC` and `BLOOD_STD_STORE`.

- **Version**: `VERSION.BUILD` (26.46.46) in the installer, in Windows' list of programs and in the program's version resource (26.46.46.0); the
  app reads it from that resource, and from `app.build_kind` when no installer stamped it.
- **Names**: `VULTI_APP_NAME` (the folder in `%LOCALAPPDATA%`, the shortcuts, the helpers' way to the app), `VULTI_BUNDLE_ID` (the uninstall key
  and `Local\<id>`, the mutex of the one running app, which the installer looks for) and `VULTI_HOST_NAME`. `installer.nsi` holds no name.
- **The switch**: `windows/ui_shell/in_release/kind_win.blood` over `kind_win.blood` (no `VULTI_TEST_KEYS`, no software keys, no "an experiment");
  `-DVB_RELEASE` for the C (`cc.sh`; no `VULTI_TEST_CAMERA`); `--release` for the app and the helpers; no copy of the experiment's browser extension.
- **The check** opens the installer (solid LZMA) and names each file in it. It is red on purpose on what is not done yet: the network identity in a
  plain file (`org.vulti.blood.test`), the experiment's Firefox add-on id in the core, and the helpers' "(Blood experiment)".
- **Beside each other**: the EXE and the MSI use one folder, so each refuses where the other has put the app on.
- **Not here**: signing. Nothing was run on a Windows: the workflow `windows` runs the test build's programs there.

## Rehearsal

`VB_REHEARSAL=1` lets `build.sh` run with a compiler that is not the pinned one, to try the scripts while main is
still on an older compiler. The packages are then named `REHEARSAL-…` and are for nobody.
