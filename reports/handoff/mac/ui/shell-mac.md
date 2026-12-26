# The Blood shell probes on the Mac

2026-12-26, 21:10 to 21:20. Apple silicon, macOS 26.6 (25G72), Xcode 27.2. Answers `shell.md`.

**macOS answers Blood with no Swift in everything that was run.**

- **Caller checks: right in all five.** One let in, four refused.
- **It links.** All 53 constants are there. All 18 broken copies are caught.
- **The probe needed one mend:** it read its arguments one place too far, so every command printed only the help text.
- **Keychain and Secure Enclave work.** An Enclave key kept by the keychain needs the profile (-34018 without it). A loose key, and a CryptoKit key opened by Security, do not.
- **Each side opens the other's test key,** CryptoKit's and Security's. This changes nothing by itself: `shell.md` leaves it to the owner and a cryptographer.
- **Touch ID passed three times** with real touches, one for each check. Cancel was not tried.
- **Both test extensions compiled without an error or a warning.** macOS lists them, but only after the app is registered. Neither has run yet.
- **Found: without a profile, one program cannot delete or replace a keychain item that another program made,** and Blood's delete does not say so (below).
- **Not run, needs a person:** camera, login item, Safari, AutoFill, Cancel on Touch ID.

## The five caller checks

Run by `callers.sh` in the scratch folder, with the commands of `shell.md`. The probe was signed by team 243DQ8379V as `org.vulti.blood.probe`. `Q` is the probe's own path.

| # | Server | Caller | Expected | Got |
|---|---|---|---|---|
| 1 | `peer-serve $s $Q org.vulti.blood.probe` | `$P peer-call $s` | yes | **yes** |
| 2 | `peer-serve $s /bin/ls org.vulti.blood.probe` (another place) | `$P peer-call $s` | no | **no** |
| 3 | `peer-serve $s $Q org.vulti.blood.other` (another identifier) | `$P peer-call $s` | no | **no** |
| 4 | `peer-serve $s $Q org.vulti.blood.probe` | `nc -U $s` (another program) | no | **no** |
| 5 | `peer-serve $s <ad-hoc copy> org.vulti.blood.probe` | the ad-hoc copy (not our team) | no | **no** |

"Signed by a team" was yes and "started by a browser" was no in all five. The first run, before the mend, reached no check.

## Compiler

The fork, `blood-out/all-0.0.23/blood` (0.0.23, `#a6b7e1c4`), as the task says; upstream's was not needed. It needs `BLOOD_STD_STORE`: without it every `Option` is "unbound". I used a copy of the store of `mac3/a3`. `BLOOD_SRC` was `blood-fork` at tag `v0.0.23`. Everything was built in a scratch copy.

## The one mend

`std.sys.Env.arg(0)` is the first argument after the program's name (`std/sys/host.blood`). **Not changed in the repo: `blood/ui_shell/main.blood` needs this.**

```diff
--- blood/ui_shell/main.blood
+++ blood/ui_shell/main.blood
@@ -249,9 +249,9 @@
 pub fn main() -> u8 needs { std.sys.Env, std.sys.Stdio, std.sys.Fs, std.os.Libc } {
-    let which = std.sys.Env.arg(1) ?? ""
-    let a = std.sys.Env.arg(2) ?? ""
-    let b = std.sys.Env.arg(3) ?? ""
+    let which = std.sys.Env.arg(0) ?? ""
+    let a = std.sys.Env.arg(1) ?? ""
+    let b = std.sys.Env.arg(2) ?? ""
@@ -268,7 +268,7 @@
-                "peer-serve" => peer_serve(a, b, std.sys.Env.arg(4) ?? "")?
+                "peer-serve" => peer_serve(a, b, std.sys.Env.arg(3) ?? "")?
```

`mac/ui-probes/password-row/main.blood:217` also reads `arg(1)` for "check"; it probably has the same fault. Not tried.

## Probes without a person

| Probe | Result |
|---|---|
| `build.sh` | check ok, 14 of 14 tests, links. 343,019 bytes unsigned, 359,296 signed. `strip -x` takes nothing off |
| `broken-copies.sh` | 18 of 18 caught |
| `names` | all 53 constants: yes |
| `keychain`, bare | yes on every line, in the login keychain |
| `enclave` | yes on every line |
| `extension` | `NSExtensionMain` yes; `ASCredentialIdentityStore` yes; a provider class made in Blood yes, found by its name yes; **the import from Passwords has an Objective-C class: no** |
| `login` (reads only) | `NotFound`, also from both bundles |
| `lock` | the watch, and both notices: yes |
| `app`, bare | identifier none, group no, Finder yes, made-up app no: as expected |
| `settings` | yes on every line. A number set by `defaults write` is gone afterwards |
| `qr` | right text: yes, yes. Wrong text: yes, no. The `osascript` line works |
| `cryptokit` | CryptoKit's blob (324 bytes) opened by Security as the same key; signs: yes |
| CryptoKit's names in the `.tbd` | 13, among them `init(dataRepresentation:authenticationContext:)`, `dataRepresentation`, `signature(for:)` |

**Security to CryptoKit** is not in `shell.md`, so I wrote `sec-to-ck.swift` (scratch). It makes a loose key with the same Security calls as `make_loose`, but from Swift, not Blood. The key's `toid` is 324 bytes; CryptoKit opens it as the same key, and its signature is good.

## The bundle, and what the profile changes

`bundle.sh` ended with five yes, without and with the profile. It refused the id `org.vulti.app`, the team 5BP27CHH4Y, the name "Vulti" and `/Applications`.

| Probe, from the bundle | Without a profile | With the profile |
|---|---|---|
| `keychain`, `keychain GROUP` | yes, in the login keychain (without GROUP only) | yes, both, not in the login keychain |
| `cosigner` | **-34018** | yes on every line |
| `enclave-kept` | **-34018** (without GROUP only) | yes on every line, with and without GROUP |
| `enclave` (loose key) | yes | yes |
| `group` | yes | yes |
| `app` | its id, and the group: yes | the same |

**So Security's kept key needs the profile, and its loose key does not.** `cryptokit` ran from the bare program, so that needs none either.

## Keychain across Swift and Blood

| | Login keychain (no profile) | Data-protection keychain (profile, GROUP) |
|---|---|---|
| Swift reads Blood's item | yes | yes |
| Blood reads Swift's item | yes | yes |
| Swift deletes Blood's item | **no, -25244** | yes |
| Swift replaces Blood's item | **no, -25299** | yes |
| Blood deletes Swift's item | **no, and it says nothing** | not tried alone |
| Blood replaces Swift's item | **no, -25299** | yes |

- All programs had the same identifier and team, and no window asked anything.
- It is not about Swift or Blood: two Swift programs at different paths refuse each other too. A new build **at the same path** could replace the old one's item.
- **To decide:** `Store.delete` in `keychain.blood` drops the status, so in a build without a profile a secret can stay behind after a delete that looks done. Its comment "a refused write leaves nothing" is not true here either: the old value stays.
- As `shell.md` orders the commands, "Blood reads Swift's" passes for the wrong reason: Swift's `put` had failed, and Blood read its own item. The table is from a run with a clean start.

## Touch ID

Each was started once, from the bundle with the profile, with a limit of 30 s. Somebody at the Mac touched. The system log shows one panel, one finger and one match for each.

| Probe | Result |
|---|---|
| `touch` | allowed: yes |
| `enclave-touch` | yes on every line, one touch |
| `enclave-grant GROUP` | yes for both uses, **one touch, no second question** |

I did not see the window, so whether it names the app rightly is open.

## The two test extensions

`extensions/build.sh --sign … --profile …`: exit 0, 3 of 3 Blood tests, **no compiler error or warning, so there are no diffs.** Both have their class, and neither links Swift.

- `pluginkit -a` alone, as in `shell.md`, returns 0 but lists nothing. macOS logs "plug-ins outside containing apps must be protected by SIP".
- After `lsregister -f <the app>` and `pluginkit -a` again, **both are listed.** `shell.md` needs that line.
- This shows that macOS accepts the bundles. It does not show that the Objective-C and Blood run inside them.

## Registered with Apple

Team 243DQ8379V only, by automatic signing of a small stub project (`prof/` in the scratch folder). `shell.md` says not to make a profile without the owner; I went by the later update of 17:15 UTC and the task.

| New | Value |
|---|---|
| App id and profile | `org.vulti.blood.probe`, to 2027-12-26 |
| App id and profile | `org.vulti.blood.probe.autofill`, to 2027-12-26 |
| Capability on both | AutoFill credential provider |
| App group asked for by both | `243DQ8379V.org.vulti.blood.shared` (there already; not named in the profiles) |

`org.vulti.blood.probe.safari` is signed without a profile. The list of signing certificates was the same before and after. The developer site was not opened.

## Keychain items made and removed

All service `org.vulti.blood.probe`, this device only:

| Account | Class | Where |
|---|---|---|
| `item` | generic password | login keychain; data protection, in the shared group and the app's own; the co-signer's store |
| `cross` | generic password | login keychain; data protection, shared group |
| tag `org.vulti.blood.probe.key` | Enclave key | data protection, shared group and the app's own |

**None remains in the login keychain.** `security dump-keychain` gave 85 items before and after, five of them the signed app's, and 0 of the probe's. It does not list the data-protection keychain: there `cross` reads as absent, and `item` and the key were deleted by the probes themselves.

## What is left on the Mac

- `~/Library/Containers/org.vulti.blood.probe.safari` and `.autofill`, made by macOS for the sandboxed extensions.
- The two profiles in Xcode's folder, and the two ids at Apple.
- The bundles, for the steps below: `/private/tmp/claude-501/s/599319929471/scratchpad/mac3/shell/`. **Temporary: a restart may clear it.**
- Launch Services and `pluginkit`: nothing of the probe. No login item was made.

## Needs the owner

These commands were not run as written. First, in Terminal:

```sh
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/shell
APP="$S/appp/Vulti Blood Probe.app"; A="$APP/Contents/MacOS/vulti-blood"
L=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
```

1. **Touch ID, Cancel:** `"$A" touch`, press Cancel. Expect "allowed: no" and a normal end. Does the window name "Vulti Blood Probe"?
2. **Camera:** `open -W --stderr $S/camera.txt -a "$APP" --args camera; cat $S/camera.txt`. Allow it and hold up a QR code that is not private, within 30 s. Expect "a code was read: yes", and the light goes off. Does the question name the app? Then switch it off in System Settings > Privacy & Security > Camera and run it again: "the camera is allowed: no". Then on again, with a browser's passkey code: "seen and passed over".
3. **Login item, needs your yes:** `"$A" login change`. It turns "open at login" on and off again, and macOS shows a notice. Check that nothing stays in System Settings > General > Login Items.
4. **Register the extensions,** for 5 and 6:
   `$L -f "$APP"; for x in Safari AutoFill; do pluginkit -a "$APP/Contents/PlugIns/Vulti$x.appex"; done`
5. **Safari:** Settings > Extensions > Vulti Blood Probe on, then press its toolbar button. "Answer: no, Vulti app did not start" is the good answer: the code ran. For "Answer: yes", run the Python of `shell.md` section 5 first.
6. **AutoFill:** System Settings > General > AutoFill & Passwords > Vulti Blood Probe on. On a login form served from `localhost`, choose it and press Fill: `test-name` appears. Another site says "nothing for this site".
7. **Afterwards** switch 5 and 6 off, then:
   `for x in Safari AutoFill; do pluginkit -r "$APP/Contents/PlugIns/Vulti$x.appex"; done; $L -u "$APP"`

## Not run, and why

- `camera`, `login change`, both extensions in use, Cancel on Touch ID: need a person.
- The camera's picture in a window: needs the toolkit and the screens (`shell.md`).
- "Started by a browser: yes": needs a helper that a browser starts.
- `bundle.sh` with `--helper`, `--words`, `--core`, `--icon`: they belong to the real screens.
