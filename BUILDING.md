# Building

For someone with a clean machine and this checkout. An experiment, for test vaults only; nothing here ships.

This page names no version and no commit. Those are in the files the builds read, and one command prints them:

```sh
scripts/pins.sh
```

When a pin moves, `BLOOD_VERSION` and the `workspace.sh` of each platform change; this page does not.

Lines marked *(run for this page)* were run on Linux x86-64 on 30 December 2026. The others are the scripts' own headers, not
run again.

## 1. The three things every build needs

**The compiler.** `BLOOD_VERSION` names the version the core, the harnesses and the proofs use: install that release of
upstream Blood (`anomalyco/blood`, its release archive and `install.sh`) so that `blood --version` says it. The hash in the
file is the Mac build's; scripts that compare versions leave the hash out, except `verification/run.sh` and
`verification/cic/run.sh`, which today accept the Mac's alone.

The apps (every `*/ui_shell`, the watch views, `checks/net/iroh`) are built with **the fork's compiler**, a branch of
`vultisig/blood`. Build it from a clone, with an upstream release as the seed, which the script downloads and checks by its SHA-256:

```sh
R=/some/folder bash reports/fork/fork-0.0.25/setup.sh fork      # five minutes on 4 cores; prints the compiler's SHA-256
export PATH=$R/fork:$PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
```
*(run for this page: the SHA-256 is the one in `reports/fork/fork-0.0.25.md`.)* `blood/ui_app/next.sh` builds the same one for
the gate. Which compiler version a platform's script expects is the second column of `scripts/pins.sh`.

**The toolkit.** A clone of `vultisig/blood` with every branch, at `BLOOD_SRC`. Each platform's `workspace.sh` takes its own
commit out of it by `git archive`; nothing is checked out or downloaded. `UI_REV=<commit>` or `UI_TREE=<a checkout>` overrides it.

**The std store.** `BLOOD_STD_STORE`, built from the toolkit commit the platform uses, by the compiler above:

```sh
(cd <a checkout of that commit> && blood build --std-store <folder>)
```
A store from another commit can print the same "store vintage" and still lack functions the toolkit calls
(`std.crypto.wipe_spare`, `reserve_wiping`): build it from the commit `scripts/pins.sh` shows. *(seen while running the
watch checks for this page.)*

## 2. The core and its comparison with the Rust

```sh
git clone https://github.com/vultisig/vulti ../vulti    # once; VULTI_CLONE and VULTI_REPO name another place
cargo fetch                     # the Rust reference comes from github.com/vultisig/vulti at the pin in each Cargo.toml
sh crypto-seam/build.sh         # target/crypto/libvulti_crypto: blob, device, share and vaults link it
scripts/build-blood.sh          # target/blood/libvb_<module>, for every harness of the root workspace; or name the modules
cargo test                      # the root workspace
(cd blood/<module> && blood test)
sh harness-<module>/build-blood.sh && (cd harness-<module> && cargo test --release)     # the harnesses with a lock of their own
scripts/loc.sh                  # lines of Blood beside the Rust at each module's pin
```
The proofs: `verification/README.md`. `python3 -B verification/check-evidence.py` compares hashes and runs anywhere; a replay
needs what that page lists.

## 3. The apps

All of them are `blood/ui_app` (the screens and the core as one package) with a platform's own files put in its place. A
workspace is made in a folder of its own, outside the checkout, and built there.

| Platform | Make the workspace | Build | Its checks | Where |
|---|---|---|---|---|
| The screens, any desktop | `blood/ui_app/workspace.sh W` | `(cd W && blood check app && blood build app.main --release -o OUT)` | `blood/ui_app/test.sh W`; `slow.sh W`; `checks/walks/README.md` | Linux, Mac |
| Mac | the same, on a Mac | `mac/ui-shell/app.sh FOLDER`; `mac/ui-shell/helpers.sh`; `mac/ui-shell/bundle.sh --screens …` | `mac/ui-shell/*-test.sh`; `checks/apple-glass/test.sh` (Linux too) | Mac; Linux compiles for `macos-arm64` and stops |
| iPhone | `ios/ui_shell/workspace.sh W` | `ios/ui_shell/build.sh sim OUT`; extensions `ios/ext/build.sh sim OUT`; a device project `ios/lab/project.sh OUT` (read `ios/lab/README.md` first: its signing is automatic) | `ios/ui_shell/check/*.sh` (Linux), `ios/ext/check/test.sh`; `run.sh` with `scripts/*.txt` in a simulator | Mac with Xcode; assembly, `blood check app` and the checks on Linux |
| Android | `android/ui_shell/workspace.sh W` | `(cd W && blood build app --emit cdylib --target android-arm64 -o libapp.so)`, then `android/ui_shell/apk.sh` | `android/ui_shell/tests/*.sh` | Linux with the SDK and NDK (`ANDROID_HOME`, `ANDROID_NDK_HOME`) |
| Linux | `linux/ui_shell/workspace.sh W` | `linux/ui_shell/build.sh OUT`; packages `linux/pkg/build.sh APP HELPERS RESOURCES WGPU OUT` | `linux/pkg/window.sh`, `machines.sh` | Linux |
| Windows | `windows/ui_shell/workspace.sh W` | `windows/pkg/toolchain/get.sh`, then `checks/windows/runner-build.sh OUT`; installer `windows/pkg/installer.sh` | `checks/windows/*.sh`; on Windows `checks/windows/runner.sh` (`.github/workflows/windows.yml`) | Linux cross-builds; a Windows runner runs it |
| Watch views | `watch/view/workspace.sh W` | none of its own: a view for a host | `(cd W && blood test layout && blood test view)`; `watch/apple-preview/check.sh W2`; `watch/wear-preview/tests/fixtures.sh W3`, `lifecycle.sh` | Linux; the Swift adapter's type check on a Mac |
| Watch over the core | `watch/project.py` (Apple), `wear/app.sh` (Wear OS) | see `reports/watch/plan.md`, `reports/wear/plan.md` | | Mac; Linux with the Android SDK |
| Web demo | inside `web-demo/build.sh W` | the same script | | Linux |

*(run for this page: `ios/ui_shell/workspace.sh`, with and without `VB_ENCLAVE=1`, and `blood check app` on the second;
`watch/view` 7 and 7 tests, `watch/apple-preview/check.sh`, `watch/wear-preview/tests/fixtures.sh` 5;
`checks/apple-glass/test.sh` 15; `ios/ui_shell/check/{documents,downloads,photos,reminders,scan-clip,scan-worker,theme,transport}.sh`.
`blood test app` in the iPhone workspace did not end in 40 minutes on 4 cores.)*

Each folder's README has the detail: `android/ui_shell/README.md`, `ios/ui_shell/README.md`, `ios/lab/README.md`,
`watch/*/README.md`, `blood/ui_app/CONTRIBUTING.md`. `linux/`, `windows/`, `wear/` and `web-demo/` have none yet: their
steps are the first lines of the scripts named above and `reports/<platform>/plan.md`.

## 4. Before a push

- **Anything under `blood/ui_app`, `blood/ui_shell` or the core it gathers**: only through
  `blood/ui_app/push.sh <a workspace of its own>`. It rebases on main, builds for this system and for a Mac, runs the fast
  tests, asks the fork's compiler what it refuses (`next.sh`), and pushes only what is green. Never by force. Then
  `blood/ui_app/slow.sh <a workspace of its own>` on what is on main, and say what it said. The rules are in
  `blood/ui_app/CONTRIBUTING.md`.
- **A core module**: `blood test` in it, its harness against the Rust, and `python3 -B verification/check-evidence.py`.
- **A platform's shell**: its checks in the table above.
- **A document that names a file or a count**: run it. `scripts/pins.sh --check` fails when a build script stops naming its commit.
- Files by name, never `git add -A`. Author and committer `vulti-admin`. No pull requests. Decisions are the owner's and are
  recorded in `reports/decisions.md` by the coordinating session alone.
