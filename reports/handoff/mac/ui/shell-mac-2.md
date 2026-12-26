# The Blood shell probes on the Mac, second run

2026-12-26, 21:39 to 21:52. macOS 26.6, Apple silicon. Queue entry 1, main at `247e33a5` (contains `ce68b7a3`). First run: `shell-mac.md`.

**The device keys work across Swift and Blood, both ways, and the quick key moves with the profile.**

- **Existing keys keep working:** Blood opened the identity, quick key and SSH key that the app's own unchanged Swift made in the Secure Enclave. The app's Swift opened Blood's identity and quick key.
- **`DeviceKeys.swift` compiled the first time,** with no error or warning. No change to it.
- **A refused delete says "no (-25244)"** everywhere it should, never "yes".
- **A helper gets through the app's door;** a stranger does not.
- **Both test extensions build, sign and are listed by macOS.** Neither was switched on.
- **Three script and test faults** stop the build or the checks on a Mac. Mended in scratch only; diffs below.
- **My mistake: a keychain password window is probably still on the screen. Press Deny** (see "Needs the owner", 1).

Not judged, since it needs a touch: the quick key's agreement and the SSH key's signature.

**Registered with Apple: nothing new.** Used: the ids and profiles of the first run, team 243DQ8379V, group `243DQ8379V.org.vulti.blood.shared`.

Compiler: the fork, `blood-out/all-0.0.23/blood` (`#a6b7e1c4`), with a copy of the first run's `BLOOD_STD_STORE`. `BLOOD_SRC` was `blood-fork` at `v0.0.23`. Stock 0.0.23 was not needed. No step built the vault core.

## The three faults

**1. `door_tests.blood`: the socket's path is too long for macOS.** `build.sh` stopped at 19 of 21 tests with `std.os.Errno`. The errno is 63, "name too long": the test's path is 149 bytes, macOS allows 104, Linux 108. The app's own path is well inside that. A test that fails now leaves a folder `.d.blood-tmp-*` in `/tmp`.

```diff
--- blood/ui_shell/door_tests.blood      (twice: lines 20 and 50)
-        let dir = std.r#test.TempDir.with_prefix("door")?
+        let dir = std.r#test.TempDir.new_in("/tmp", "d")?
```

**2. `keys/build.sh` runs the tests before it builds the Swift library they link.** All 18 tests: `ld: library 'vulti_keys' not found`.

**3. `broken-copies.sh` never builds that library on a Mac.** All 20 broken copies of `ui_keys`: "does not compile".

```diff
--- a/mac/ui-shell/keys/build.sh
+++ b/mac/ui-shell/keys/build.sh
@@ -20,6 +20,13 @@
 git -C "$BLOOD_SRC" archive v0.0.23 pkg/objc | tar -xf - -C "$src"
 cp -R "$root/blood/ui_shell" "$root/blood/ui_keys" "$src/"
 echo 'Workspace { members: ["pkg/objc", "ui_shell", "ui_keys"] }' > "$src/workspace.blood"
+# On a Mac the tests link the library too, so it comes first.
+if [ "$(uname -s)" = Darwin ]; then
+    sdk=$(xcrun --show-sdk-path)
+    xcrun swiftc -swift-version 5 -O -parse-as-library -target arm64-apple-macos15.0 -sdk "$sdk" -module-name VultiKeys \
+        -emit-library -static "$here/DeviceKeys.swift" -o "$out/libvulti_keys.a"
+    mkdir -p "$src/ui_keys/vendor/lib"; cp "$out/libvulti_keys.a" "$src/ui_keys/vendor/lib/"
+fi
 cd "$src" && blood check ui_keys && blood test ui_keys
 if [ "$(uname -s)" != Darwin ]; then
     blood build ui_keys.main --release --target macos-arm64 --emit ir -o "$src/ir"
@@ -27,10 +34,6 @@
     echo "$(ls "$src"/ir/*.o | wc -l) objects for arm64 macOS; the Swift was not compiled"
     exit 0
 fi
-sdk=$(xcrun --show-sdk-path)
-xcrun swiftc -swift-version 5 -O -parse-as-library -target arm64-apple-macos15.0 -sdk "$sdk" -module-name VultiKeys \
-    -emit-library -static "$here/DeviceKeys.swift" -o "$out/libvulti_keys.a"
-mkdir -p "$src/ui_keys/vendor/lib"; cp "$out/libvulti_keys.a" "$src/ui_keys/vendor/lib/"
 blood build ui_keys.main --release -o "$out/ui-keys-probe"
 echo "built $out/ui-keys-probe"
 [ -n "$vulti" ] || exit 0
--- a/mac/ui-shell/broken-copies.sh
+++ b/mac/ui-shell/broken-copies.sh
@@ -8,6 +8,13 @@
 export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
 w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
 git -C "$BLOOD_SRC" archive v0.0.23 pkg/objc | tar -xf - -C "$w"
+# On a Mac the tests of ui_keys link the Swift library.
+lib=
+if [ "$(uname -s)" = Darwin ]; then
+    lib=$w/libvulti_keys.a
+    xcrun swiftc -swift-version 5 -O -parse-as-library -target arm64-apple-macos15.0 -module-name VultiKeys \
+        -emit-library -static "$here/keys/DeviceKeys.swift" -o "$lib"
+fi
 k=0
 file=ui_shell/keychain.blood
 # Three at a time, each in a folder of its own.
@@ -17,6 +24,7 @@
 }
 try() {
     mkdir "$1"; cp -r "$w/pkg" "$all/ui_shell" "$all/ui_keys" "$1/"; echo 'Workspace { members: ["pkg/objc", "ui_shell", "ui_keys"] }' > "$1/workspace.blood"
+    if [ -n "$lib" ]; then mkdir -p "$1/ui_keys/vendor/lib"; cp "$lib" "$1/ui_keys/vendor/lib/"; fi
     sed "$4" "$all/$2" > "$1/$2"
     if cmp -s "$1/$2" "$all/$2"; then echo "$3: nothing was changed"; return; fi
     r=$(cd "$1" && blood test "${2%%/*}" 2>&1 | tail -1)
```

## Rebuild, `commands.sh` and the seven commands

| Command | Result |
|---|---|
| `mac/ui-shell/build.sh`, as on main | exit 1, 19 of 21 tests (fault 1) |
| the same, mended | exit 0, 21 of 21 tests, links; 359,579 bytes, and `strip -x` takes nothing off |
| its seven commands through `commands.sh` | `names enclave extension login lock app settings`: all "runs" |
| `commands.sh` with a made-up command | "no-such: is no command", exit 1: it can fail |
| the seven by hand | as in the first run. The import from Passwords still has no Objective-C class; login is `NotFound` |
| `broken-copies.sh`, with fault 1 mended | exit 1: 29 of 49 caught, 20 do not compile (fault 3) |
| the same, with fault 3 mended too | exit 0, **49 of 49 caught** |

`commands.sh` without arguments is for Linux only, so its full list was not run.

## Section 2: the keychain

`P` is the probe and `W` the Swift, both signed as `org.vulti.blood.probe`, no profile. In the order of `shell.md`:

| Command | Answer |
|---|---|
| `P keychain` | yes on every line, in the login keychain |
| `P keychain-clean`; `W clean` | there was none; there was none |
| `P keychain-put`; `W get` | yes; the same: yes |
| `W clean` | `Swift deleted the item: no (-25244), and it is still there` |
| `P keychain-clean` | yes |
| `W put`; `P keychain-get` | yes; the same: yes |
| `P keychain-put` | `Blood wrote an item: no (-25244)` |
| **`P keychain-clean`** | **`the item is deleted, and it is still there: no (-25244)`** |
| `W get` (added) | the same: yes, so it really was still there |
| `W clean` | yes; 0 items left |

From the bundle **with** the profile, over an item that `W` left in the login keychain: delete says no (-25244); put says "yes, but the old one is still there (-25244)". Both true.

Run again besides: the five caller checks (yes, no, no, no, no; no browser in any); `cryptokit` (yes on every line); from the bundle with the profile `keychain`, `cosigner`, `enclave-kept` (yes on every line, with and without the group where it takes one). Without the profile `cosigner` and `enclave-kept` give -34018, as before.

Not repeated: `qr`, `defaults write`, CryptoKit's names. They passed in the first run.

## Section 6: the device keys

`keys/build.sh --vulti …/worktrees/mac/baseline` (at `3f6bfc16`, clean, only read), mended: 18 of 18 tests. Both programs bare, signed as `org.vulti.blood.probe`:

| Command | Answer |
|---|---|
| `vulti-real-keys make` | identity, quick key, SSH key: yes, all in the Secure Enclave |
| **`ui-keys-probe open`** | **yes on all 8 lines:** each opens with the right public key, the identity signs, its ML-DSA seed is there |
| `ui-keys-probe make` | yes on all 3 lines |
| `vulti-real-keys open` | yes on all 3 lines |
| `move` without the entitlement | "the key moved to the shared group: no"; every other line yes. The key is not lost |
| `vulti-real-keys moved` | no, as expected |
| `ui-keys-probe clean` over the Swift's items | "no (8 items stay)", never "yes" |
| `vulti-real-keys clean`, then `ui-keys-probe clean` | empty: yes |

The probe never makes an SSH key in Blood, so that direction is untested. `otool -L` lists only the system's Swift libraries.

## The quick key's move, with the profile

| Where the Swift's key was | The move | Swift opens it at its new place |
|---|---|---|
| Data-protection keychain (Swift program in its own bundle with the profile) | yes on every line; no old key left | yes |
| Login keychain (bare Swift program, same identifier) | yes, and it tells: "Keychain delete failed (-25244). The item may still be there." | yes |
| Login keychain, made by `--helper vulti-real-keys` as `shell.md` says | **stopped: macOS asked for the login password** | not reached |

- In the first case `open` and `make` were also run both ways, with yes on every line.
- **In the second case the old key stays in the login keychain.** It is told, but only the program that made it can delete it.
- **The third case is a fault of the recipe.** `bundle.sh` signs that helper as `org.vulti.blood.real-keys`; an item in the login keychain is readable without a question only to the same identifier. A small reader that may show no window confirmed it: 0 for the same identifier, -25293 for the helper's.
- Suggested for `shell.md`: a second bundle, `bundle.sh --exe $K/vulti-real-keys --name "Vulti Blood Probe Swift" --id org.vulti.blood.probe --profile …`, in place of `--helper`.

## Section 7: a helper through the door

`helpers.sh --folder "Vulti Blood Probe"`, the bundle and its five checks: yes.

- **Stranger** (`nc`): back at once, exit 0, and the door went on waiting.
- **Helper:** "a caller was let in: yes", "a browser started it: no", "it sent something: yes". The helper then answered `"The Vulti app closed"`, which is right here.
- `helpers-check.py`: yes, yes.
- My first try let nobody in, because my own time-limit script gave the helper no input. Not a fault of the code.
- `mkdir -p` in `shell.md` makes the folder `0755`; the door sets `0700` only on a folder it makes itself. The socket was `0600`.

## The two test extensions

`extensions/build.sh --sign … --profile …`: exit 0, 3 of 3 tests, no compiler message, each has its class, neither links Swift. After `lsregister -f` and `pluginkit -a`, macOS listed both. Then both were unregistered.

## Keychain items made and removed

All generic passwords, for this device only. The keys themselves are Enclave handles inside them, except the ML-DSA seed.

| Service | Accounts | Where |
|---|---|---|
| `org.vulti.blood.probe` | `item`, `cross` | login keychain; data protection (`item` only, or `cross` by one put) |
| `org.vulti.blood.probe` (key tag `….probe.key`) | Enclave key, not a password | data protection |
| `org.vulti.blood.probe.keys.swift` | 8: identity, its seed, quick key, SSH key, four public keys | login keychain; data protection |
| `org.vulti.blood.probe.keys.blood` | 5: identity, its seed, quick key, two public keys | login keychain; data protection |
| `org.vulti.blood.probe.keys.shared` | the quick key | data protection, group `243DQ8379V.org.vulti.blood.shared` |

**None remains that I can find.** `security dump-keychain`, before and after: 86 items; `org.vulti.blood` 3, `org.vulti.blood.shared` 2, probe 0. It does not list the data-protection keychain. There the probes' own deletes said yes, or "there was none"; afterwards the Swift found no moved key. The signed app's items were never named by any command.

## Left on the Mac

- **The password window** (below).
- The bundles and mended copies in `/private/tmp/claude-501/s/599319929471/scratchpad/mac3/shell2/`. A restart may clear them.
- Launch Services and `pluginkit`: nothing of the probes. Running a bundle by its path did register it, contrary to `shell.md`; I removed that.
- `Application Support/Vulti Blood Probe`: removed.

## Needs the owner

1. **Press Deny** on the window that asks for the login keychain password for "Vulti Blood Probe". My test caused three such questions between 21:44 and 21:45. The programs that asked have ended and the test items are gone, but one window was still there at 21:50. I did not close it: it belongs to macOS, not to a program I started. If Deny brings another, deny that too.
2. **One touch for two keys,** never tried. In Terminal:

   ```sh
   S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/shell2; G=243DQ8379V.org.vulti.blood.shared
   A="$S/appk/Vulti Blood Probe.app/Contents/MacOS/vulti-blood"
   W="$S/apps/Vulti Blood Probe Swift.app/Contents/MacOS/vulti-blood"
   "$W" make; "$A" open-touch     # touch once: yes on every line, and no second question
   "$A" open-touch                # Cancel: "allowed: no", and nothing else is asked
   "$A" clean $G; "$W" clean
   L=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
   for a in "$S/appk/Vulti Blood Probe.app" "$S/apps/Vulti Blood Probe Swift.app"; do $L -u "$a"; done
   ```
3. **Still open from the first run,** steps in `shell-mac.md`: Cancel on Touch ID, the camera, the login item, and switching on the Safari and AutoFill test extensions. For the new build, set `APP` there to `/private/tmp/claude-501/s/599319929471/scratchpad/mac3/shell2/appp/Vulti Blood Probe.app`.

## Not run, and why

- `open-touch`, `touch`, `enclave-touch`, `enclave-grant`, `camera`, `login change`, the extensions in use: need a person.
- "Started by a browser: yes": needs a helper that a browser starts.
