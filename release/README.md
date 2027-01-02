# Release builds

One command per platform makes, from a clean checkout, the package the owner signs and uploads. Nothing here signs
for distribution, notarizes, uploads or publishes: those steps are the owner's, in
`reports/production/release-steps.md`. Nothing here says the apps are ready: that is the ledger's to say.

    sh release/build.sh linux-amd64 /somewhere/new
    sh release/build.sh windows-x64 /somewhere/new        # and windows-arm64
    sh release/build.sh mac /somewhere/new                # on a Mac: below, "The Mac"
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
| `linux.sh`, `windows.sh`, `mac.sh` | a platform's steps, called by `build.sh` |
| `elsewhere.sh`, `pins-mac`, `libllvm-functions` | Android's library made on a Mac with the same versions of LLVM and the NDK, and held against the Linux build's by `checks/packages/same_code.py`: red unless the machine code is the same |
| `mac-sign.sh` | signs what `build.sh mac` made, by a development certificate or by Developer ID; builds and uploads nothing |
| `mac.py` | what `check.py mac` holds an .app to; `checks/mac/release_check.py` tries it with broken copies, on any system |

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

## The Mac

`build.sh mac OUT` makes the .app, signed by nobody, and `sign/` beside it: what each program may ask for, and the order to sign in. `mac-sign.sh` signs that very app. Three
sets of names, one script: `mac.sh` says how each is asked for. `scripts/test-now/mac-release.sh` runs both, with the profiles that are on the Mac; as it stands it is the dry run.

| | test build (`scripts/test-now/mac.sh`) | release kind | held to it by |
|---|---|---|---|
| tests' driver, words on the command line | the driver is not linked in; words are read | no driver, and with words it starts nothing | `in_release/by_words.blood`, `mac/ext/one/main.c`; `check.py` |
| the toolkit's switches for tests (`BLOOD_UI_*`, `--headless-*`) | there | not compiled in | `pkg/ui/release.sh` in `workspace.sh`; `check.py` |
| the runtime's switches (`BLOOD_RT_*`, `BLOOD_PROFILE_*`) | heard | taken out of the environment before it looks | `in_release/no_switches.c`; `switches.py` in `mac.sh` |
| `VULTI_WORDS`, `VULTI_LANGUAGE`, `VULTI_DARK` | heard | not there | `in_release/build_kind.blood`; `check.py` |
| iroh from device to device (`IROH_DIRECT`), all ways at once (`WAYS`) | on | **off**, until a cryptographer has read them | `lib.sh` `vb_unread_off`; `check.py` |
| a phone's look for news out of sight (`LOOKS`) | off | off | `in_release/build_kind.blood` |
| a watch that is added by this device | the same | the same | |
| logs of sessions | none | none | |
| crash files | none | none | `no_dumps_apple.c` |
| screenshots of its windows | `release/capture` | `release/capture` (`allowed` today), in the released app's place too | `names.py`; `check.py` |
| setup links for 2FA codes (`otpauth:`) | taken | taken; not in the dry run | `check.py` |
| what other apps export (`--exports`) | not taken | not taken; **the released app takes it** | |
| network services it may look for | the app's, the tests', its own echo | the app's and its own echo | `check.py` |
| hardened runtime | on | on, each of the six programs | `check.py` |
| entitlements | camera; with a profile the groups, the keychain and AutoFill | the same and no other; no `get-task-allow`, nothing under `com.apple.security.cs` | `check.py` |
| AutoFill or Safari's extension cannot be built | the app is made without, and it says so | the build stops | `mac.sh`; `check.py` |
| team | the lab's | `VULTI_TEAM`, no default | `lib.sh` |
| version | `release/version` | `release/version` | `check.py` |
| words "an experiment" | there | there until `VULTI_REVIEWED=yes` | `names.py` |

The dry run is the release kind in all of this but its names, its team and the setup links. A Mac's compiler and Xcode are in no pin yet: `BUILT-WITH` says
which they were, and `check.py` holds the compiler to the pin's version, vintage and std. Nobody has compared two builds on two Macs.

## Same inputs, same bytes

A release build is of a commit (`build.sh` refuses a checkout with changes), with the pinned compiler (checked by
SHA-256 on Linux x86-64) and tools, and `SOURCE_DATE_EPOCH` = the commit's time. What was built twice and compared
is in `reports/production/release.md`, with what is not reproducible and why.

## Windows

`build.sh windows-x64` and `windows-arm64` (`windows.sh`) make `<name>-<version>-windows-<arch>-setup.exe`: the NSIS installer for one
account, and the same files as `….msi` (`windows/pkg/msi.py`, by `wixl`, also for one account), both UNSIGNED, with the app, its two helpers, the font, the words and the licence. From 26.256 on the MSI says
26.255.256 of itself, as Windows Installer takes no more than 255 in the second place (`windows/pkg/msi_version.py`); the files' names and the app stay 26.256. On Linux, with the tools of
`windows/pkg/toolchain/get.sh` (each download in `pins`), `makensis`, and `blood` on the path with `BLOOD_SRC` and `BLOOD_STD_STORE`.

On a machine with nothing on it but Ubuntu 24.04 (x86-64, as root, 15 GB, about an hour), in this order; `windows.yml`'s job `clean` runs these very lines:

```sh
apt-get update && apt-get install -y git curl ca-certificates unzip xz-utils python3 python3-venv nsis wixl msitools faketime libllvm20 clang-18 lld-18
git clone https://github.com/vultisig/vulti-blood vulti-blood && cd vulti-blood && git checkout "${COMMIT:-main}"
export WIN=/opt/win && windows/pkg/toolchain/get.sh
export PATH=$WIN/fork:$PATH BLOOD_SRC=$WIN/src-ui BLOOD_STD_STORE=$WIN/fork/std-store
# The names of reports/production/release-steps.md, 0.5, from the owner's file; these are the ones proposed there, with a GUID of your own.
export VULTI_APP_NAME="Vulti Blood" VULTI_BUNDLE_ID=org.vulti.blood VULTI_HOST_NAME=com.vulti.blood.host VULTI_CHROME_ID=- VULTI_EDGE_ID=- VULTI_WINDOWS_UPGRADE_CODE=a3a0d8a5-5a3e-4b0c-9d0e-3c6e0c1b7f52
sh release/build.sh windows-x64 /root/windows-x64 && sh release/build.sh windows-arm64 /root/windows-arm64
```

- **Version**: every build is called `YY.BUILD` (26.64) and nothing else (decision 103); `release/version` has it, and the whole number the systems count by (4464),
  which no file's name and no screen holds (`release/check.py`). On Windows the program's version resource has four places, `VERSION`
  and noughts (26.64.0.0), with the text `26.64`; the app reads it from that resource, and from `app.build_kind` when no installer stamped it.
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
