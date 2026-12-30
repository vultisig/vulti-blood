# Release builds: what there is and what ran

2026-12-30, release session; branch `vulti-wip/release-2` (a748b343, one commit on main efc0f2f7, waiting for session A's
gate) and `vulti-wip/release-apple` (8a4197db, the Apple files, for after a Mac agent has run them). Linux x86-64, this
machine: 4 processors, no Mac, no Windows, no phone. **Every build below is a rehearsal**: main does not build on
the pinned Blood 0.0.27 toolkit yet, so the compiler was 0.0.23 and the packages are named `REHEARSAL-…`; they are
for nobody. Nothing was signed for distribution, notarized, uploaded or published; no identifier was registered.
Nothing here says ready.

## The pieces (`release/`, see its README)

| Asked | Is | State |
|---|---|---|
| One version file | `release/version` (27.0, build 1: a placeholder until the owner says) | read by Linux packages, extensions, the Apple scripts, the iPhone project; Windows and Android in work |
| One pin file | `release/pins`: compiler, toolkit, tools, URL and SHA-256 each | the 0.0.27 compiler built here from the pinned seed has the fork session's bytes (`8f7c8837…`); **only release/ reads it so far**: the ten toolkit pins in the platform scripts and the three compilers they name stay until main moves to 0.0.27 |
| One switch | `VB_KIND=release`; Blood code by file selection (`blood/ui_app/in_release/` laid over the app as `on_mac/` is), scripts by `release/lib.sh` | honoured by the shared app, Linux, the Apple scripts (unrun), the iPhone entry; Windows, Android in work |
| Names from the environment | `release/lib.sh` `vb_id`; `release/names.py` | no default in a release build; a lab's name (`…screens`, `.lab`, `preview`, the personal team) or the released app's stops it |
| One command | `sh release/build.sh PLATFORM OUT` | `linux-amd64`, `extensions` run; `windows-*`, `android` in work; `mac`, `ios` asked of the Mac agents |
| The check | `release/check.py` + `release/forbidden.tsv` (38 needles; ASCII and UTF-16; inside zip, apk, deb, rpm, tar, xz, zlib) | ends every release build; `--must-find N` is its own test |
| In the gate | `release/gate.sh`, a line in `blood/ui_app/slow.sh` | run here: below |

## What ran, with counts

| What | Result |
|---|---|
| Linux app, test build | check finds **17** of 38 needles |
| Linux app, release build | **1** left: `org.vulti.blood.test`, the network identity kept in a plain file (`linux/ui_shell/on_linux/real_app.blood:33`); two helper programs hold a test variable's *name* and read no variable (allowed by name, with the reason, in `forbidden.tsv`). The program is 1.3 MB smaller: no driver |
| `release/build.sh linux-amd64` | .deb 8.3 MB and .rpm 8.3 MB, version 27.0-1 from the one file; **ends red**, as it must, on the line above |
| …twice, in two separate clean checkouts and folders | **the same bytes**: .deb `84242eb1…`, .rpm `1b24b895…`; program, helpers, font, words each the same |
| `release/build.sh windows-x64`, `windows-arm64` | NSIS installer 6.5 MB / 6.0 MB, version 27.0.1.0 in program and installer; app and helpers with `--release`; **ends red** on the same line (`org.vulti.blood.test`). Test build 26 marks, release 1. `VULTI_TEST_KEYS`, `VULTI_TEST_CAMERA`, the driver, the lab's names: 0. The release app is 4.7 MB smaller (x64 21.8 → 17.0 MB). **Nothing ran on Windows** |
| …twice, two folders, fresh caches | **the same bytes**, both processors: installer, program, both helpers (x64 installer `a2f91e87…`, arm64 `8be5be92…`) |
| `release/build.sh web` | the demo's page as one archive, 14 MB; check **0**; twice: the same bytes (`9981f468…`), `demo.wasm` and `hide.wasm` too |
| `release/build.sh android` (branch `vulti-wip/release-android-2`) | unsigned APK 14.6 MB and bundle 8.2 MB, arm64-v8a, versionCode 1 / 27.0, id and label from the environment, not debuggable; compiler 0.0.25. Check: test build 5 marks and 4 faults, release **1** mark (the same plain-file identity). Twice from two clones with empty caches: **the same bytes**. Installed on nothing. Detail: `android.md` |
| `release/build.sh extensions` | Chrome, Edge, Firefox packages, version 27.0.1; check **0**; twice: the same bytes |
| `release/gate.sh` | test program: 21 needles (must be ≥ 10); the Mac app compiled in release kind to IR (291 MB, 311 files): **0**. 3.5 minutes |
| iPhone entry | `enclave.py` deleted; `entry.blood` (67 items) + `entry_sim.blood` (12) or `entry_device.blood` (15). The item sets equal the old entry's and enclave.py's output, compared as text. **Not compiled** (no iOS SDK on Linux) |
| Apple scripts | shell syntax only. **Ran on no Mac** |

The first gate run found two things: `on_mac/real_app.blood` compared the app's id with a literal Lab id (now a
named constant that a release build empties), and a release Mac build did not compile for want of a constant.

## Not reproducible, and why

- Nothing found so far on Linux and for the extensions: same commit, same pins, same bytes, in different folders.
- The inputs that are *not* in this repository and are pinned by commit instead: the toolkit and std
  (`vultisig/blood`), the translators' words and the extension's source (`vultisig/vulti`, v26.9).
- From the machine, pinned by version only: clang 23.1.8 (apt.llvm.org), `dpkg-deb`, `rpmbuild`, `xz`, `patchelf`,
  the Wayland, xcb, HarfBuzz, FreeType, Fontconfig and D-Bus headers of Ubuntu 24.04. Another distribution's may
  give other bytes; not tried.
- Expected not to be: anything signed (a signature has a time and, for Apple, a random part), a `.dmg`, an
  `.xcarchive`. To be measured on a Mac.

## Found on the way

1. Main does not assemble on `vulti/ui-0.0.27` (943b88c1): `blood/ui_app/origin.patch`, 1 of 5 hunks fails.
2. The Linux toolkit builds an app **with no window, in silence**, when a header is missing, and its C needs
   `#embed` (clang 19 or later). `release/linux.sh` stops on the first and pins clang 23.
3. wgpu-native was a hand build found in `/usr/local`; now the project's release archive, by SHA-256.
4. `VULTI_WORDS`, `VULTI_LANGUAGE`, `VULTI_DARK` were read by every desktop app as shipped; now only by a test build.
5. The helpers keep the names `VULTI_AGENT_SOCKET` and `VULTI_BROWSER_SOCKET` even when built for the app.
6. A store's copy of the extension cannot reach the app: the app's host file allows the id of its bundled copy only.
7. What a platform still holds in a release build is that platform's to mend; the check names it each time:
   the plain-file network identity (Linux, Windows, Android), and what the Mac and iPhone agents report.

## Since the first version of this page

- Pins: compiler `f26e8fb6`, toolkit `c17aed84` (the coordinator's, not final); `vulti/targets-0.0.27` is not pushed.
- Decision 74: `REPLACES_RELEASED=yes` lets the released app's names into a release build; without it they are
  refused. What an update must carry: `as-update.md`.
- "An experiment, for test vaults" stays in a release build's package texts until the owner sets `VULTI_REVIEWED=yes`.
- The app's browser host allows the extension's store ids (`own_name.STORE_IDS`; test 1/1, `-k extension` 6/6).
- Linux arm64: the app (15.5 MB, with its window host) and a helper cross-build on this machine (`--target
  linux-arm64`, clang 23 for aarch64, Ubuntu's arm64 -dev packages unpacked into a folder, wgpu's aarch64 archive).
  Not packaged, not started (no arm64 machine or emulator here).
- Windows: merged from a worker's branch; `check.py` opens NSIS installers. A release installer carries **no browser
  extension** yet (the bundled copy has the lab's key and names). An MSI is not built: `wixl` made a per-user x64 one
  from the staged files in seconds, but refuses arm64 and stamps a random product code and the clock.
- After rebasing on main: the extension tests 6/6, the gate 0 of 40 marks in 296 MB. The platform builds were not
  repeated on the rebased head.
- The Linux session has taken the plain-file identity out (a keyring item, `vulti-wip/linux-0.0.27`), makes a missing
  header a build error, and takes arm64 packaging and `linux/pkg/build.sh` from here.
- Wear: `release/build.sh wear` calls the Wear session's `wear/release.sh` (on `vulti-wip/wear-production`); not run.
- The iPhone entry split was redone on the entry as the other agent left it at 09:47; `entry_device.blood` still
  names the lab's team and keychain services, as `enclave.py` wrote them: a release check will find them.

## What makes the machine code (found 12:00 to 12:30 UTC)

Blood takes the newest libLLVM a machine has as its back end and calls clang for its C and ThinLTO libraries; another
of either gives other machine code from the same source (here: the 0.0.27 compiler at 907a2307 was `8f7c8837…` in the
morning and `54320c6f…` after libllvm23 was installed for the Linux toolkit's C; the fork session found the cause).
So: every same-bytes result on this page holds **under one unchanged setup on this machine**, and all but the first
Linux pair were built with libllvm23 present; none is comparable with another machine's yet. The mechanism is in
(`vulti-wip/release-android-2`): `release/pins` names libLLVM (path, package, SHA-256), the C compiler and lld;
`release/lib.sh` sets `BLOOD_RELEASE_CC`, `BLOOD_LIBLLVM`, `BLOOD_CC` in every release build and refuses a machine
where the pinned files are missing or differ; each build writes `OUT/BUILT-WITH`, which `release/check.py` holds
against the pins. **Which** LLVM (20.1, as the compiler's recipe and the proofs so far, or 23.1.8) is open again:
the owner asked for a measurement first. No platform has been rebuilt under the pinned set.

One Linux release build was made under the named set (libLLVM 20.1, the toolkit's C by clang 23.1.8, lld 23.1.8;
compiler 0.0.23; commit 2b87cc4): it builds (the app in 2m49s from an empty cache), `BUILT-WITH` is written and
checked, and on today's main the check finds **0 of 41 marks** in the Linux packages: the app no longer keeps the
network identity in a file. Its two faults are the notices, which the Linux packages do not carry yet. Built once.

## Did not do

Linux arm64; MSI; the notices and privacy manifests of `vulti-wip/review-store` in the packages; a run of any
package on a clean system; `push.sh` and `slow.sh` whole on the branch (only: the Linux build, the gate's own
check, the Mac IR build in both kinds, `blood test app -k own_name`).
