# Release builds

One command per platform makes, from a clean checkout, the package the owner signs and uploads. Nothing here signs
for distribution, notarizes, uploads or publishes: those steps are the owner's, in
`reports/production/release-steps.md`. Nothing here says the apps are ready: that is the ledger's to say.

    sh release/build.sh linux-amd64 /somewhere/new
    sh release/build.sh windows-x64 /somewhere/new        # and windows-arm64
    sh release/build.sh android /somewhere/new        # an unsigned .apk and .aab for arm64-v8a: reports/production/android.md
    sh release/build.sh mac /somewhere/new                # on a Mac

| File | What it is |
|---|---|
| `version` | **the one place** for the version and the build number of every app, extension and package |
| `pins` | **the one place** for the compiler, the toolkit and every downloaded tool, each with its SHA-256 |
| `lib.sh` | read by every build script: the version, the pins, the switch, the names |
| `tools.sh` | fetches what `pins` names, and refuses a file with another SHA-256 |
| `build.sh` | the one command; ends with the check |
| `check.py`, `forbidden.tsv` | searches what was built, packages inside packages too, for everything of a test or a lab |
| `names.py` | writes the version and, in a release build, the app's names into a workspace |
| `owner/mac-sign.sh` | the owner's signing step for the Mac: no build and no agent runs it |
| `linux.sh`, `windows.sh`, `mac.sh` | a platform's steps, called by `build.sh` |

## The switch

`VB_KIND=release` (set by `build.sh`; anything else builds with `test`, the default). Honoured by:

- **the Blood code**: `blood/ui_app/workspace.sh`, where every platform's workspace begins, lays
  `blood/ui_app/in_release/*.blood` over the app's files of the same name, the way `on_mac/` is laid for a Mac.
  `in_release/by_words.blood` calls no driver, so the compiler leaves the driver out (walks, the window over a test
  folder with its key in a file, the tests' network names); `in_release/build_kind.blood` hears no test variable.
  A platform adds its own `in_release/` beside its workspace script: `android/ui_shell/in_release/` is laid over the
  phone's files by `android/ui_shell/workspace.sh`.
- **the C beside it**: `#ifndef VB_RELEASE`, and `-DVB_RELEASE` from the workspace script (`android/ui_shell/phone.c`).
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
account, UNSIGNED, with the app, its two helpers, the font, the words and the licence. On Linux, with the tools of
`windows/pkg/toolchain/get.sh` (each download in `pins`), `makensis`, and `blood` on the path with `BLOOD_SRC` and `BLOOD_STD_STORE`.

- **Version**: `VERSION.BUILD` (27.0.1) in the installer, in Windows' list of programs and in the program's version resource (27.0.1.0); the
  app reads it from that resource, and from `app.build_kind` when no installer stamped it.
- **Names**: `VULTI_APP_NAME` (the folder in `%LOCALAPPDATA%`, the shortcuts, the helpers' way to the app), `VULTI_BUNDLE_ID` (the uninstall key
  and `Local\<id>`, the mutex of the one running app, which the installer looks for) and `VULTI_HOST_NAME`. `installer.nsi` holds no name.
- **The switch**: `windows/ui_shell/in_release/kind_win.blood` over `kind_win.blood` (no `VULTI_TEST_KEYS`, no software keys, no "an experiment");
  `-DVB_RELEASE` for the C (`cc.sh`; no `VULTI_TEST_CAMERA`); `--release` for the app and the helpers; no copy of the experiment's browser extension.
- **The check** opens the installer (solid LZMA) and names each file in it. It is red on purpose on what is not done yet: the network identity in a
  plain file (`org.vulti.blood.test`), the experiment's Firefox add-on id in the core, and the helpers' "(Blood experiment)".
- **Not here**: an MSI (the released app ships one; `wixl` makes one for x64 from the staged folder, not for arm64, and not the same bytes twice);
  signing. Nothing was run on a Windows: the workflow `windows` runs the test build's programs there.

## Mac

`build.sh mac OUT` (`mac.sh`) makes `OUT/<name>.app`, `OUT/…-mac-arm64-local.dmg` and `OUT/sign/`, on a Mac with Xcode, node, and `blood` on the path with
`BLOOD_SRC` and `BLOOD_STD_STORE`; `VULTI_SRC` may name a clone that has the pinned commit of the released app's repository, and then nothing is fetched.

- **The form**: the app and AutoFill's rules are one library in `Contents/Frameworks` (`mac/ext/one`), so the core is in the bundle once.
- **Signed for that Mac only, and it does not start so**: the library loads only into a program of the same team. Info.plist is final (the keys' group is in
  it); the owner's step (`owner/mac-sign.sh OUT IDENTITY NOTARY APP-PROFILE AUTOFILL-PROFILE`) adds two profiles and the signatures of `OUT/sign/ORDER`, no more.
- **The switch**: `lib.sh`'s `vb_cflags` gives `-DVB_RELEASE` to every clang these scripts start (`Awake.m`, `mac/ext/one/main.c`, `AutoFill.m`, `Safari.m`);
  the toolkit's C is compiled by Blood, which passes no flag on, so `blood/ui_app/workspace.sh` takes its two test doors out of the copy.
- **The check** puts the disk image together itself (it mounts nothing), wants every file of the .app in it byte for byte, and searches the rest.
- **Not pinned**: Xcode, node (it makes the browser files smaller), LLVM's library (`BLOOD_LIBLLVM`). On a Mac the compiler is known by its version alone.

## Rehearsal

`VB_REHEARSAL=1` lets `build.sh` run with a compiler that is not the pinned one, to try the scripts while main is
still on an older compiler. The packages are then named `REHEARSAL-…` and are for nobody. It alone may say the lab's Apple team, which the check then names without counting it.
