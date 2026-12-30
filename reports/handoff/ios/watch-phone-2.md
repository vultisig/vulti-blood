# Queue entry 15 (b), second round: built, linked, tested and started with compiler 0.0.25

DRAFT. 2026-12-30, on the Mac (macOS 26.6, Xcode 27.2 27B52, iPhoneOS/WatchOS SDK 27.2). Continues `watch-phone-1.md`,
which stopped for want of a compiler. Branch `vulti-wip/watch-phone-ios` at `be1f9cec`, worktree
`/Users/dev/Dev/Vulti/vulti-blood-ios-e15b`. Nothing committed, pushed or signed with an identity (ad hoc for the
simulator alone); no device. Logs, the picture and the patch: `watch-phone-2/`.

## What was used

| | |
|---|---|
| Compiler | `blood-out/all-0.0.25` (read only): `blood 0.0.25 (#54359f13, store vintage #e480e909)`, the fork's `f81cf33e`, built on this Mac today by the coordinator's side |
| std store | `blood-out/all-0.0.25/std-cab85ffb9`: **the std of fork commit `cab85ffb9`, not of `f81cf33e`**. Needed because toolkit `b403ece4` calls four `std.crypto` wipe functions that `f81cf33e`'s std lacks (the coordinator's word; I did not try the plain store) |
| Toolkit | `b403ece4`, which `workspace.sh` picks by itself for 0.0.25 |
| Cache | my own (`BLOOD_CACHE_DIR` in scratch), so nothing was written under `blood-out/all-0.0.25` |
| `WORDS` | `/Users/dev/Dev/Vulti/vulti-watch/i18n/words` |
| The watch's source | a local clone of the released repository at `v26.9` (`fd40ba83`), made in scratch for this alone; nothing downloaded |

## In short

| | Result |
|---|---|
| `build.sh sim` | **0 errors, 0 warnings**; linked; 13,569,968 bytes stripped; 42 s |
| `build.sh device` (unsigned) | **0 errors, 0 warnings**; linked; 13,668,216 bytes stripped; 44 s; `code object is not signed at all` |
| The watch app (Blood core, watch simulator) | `drop-in.sh` done; `xcodebuild` `** BUILD SUCCEEDED **` |
| The iPhone app with the watch app inside | built; `Watch/VultiWatch.app` is `org.vulti.blood.watch`, companion `org.vulti.blood`; `codesign --verify --deep --strict`: ok (ad hoc) |
| Usage texts in the BUILT app | both keys in `Info.plist` (simulator and device) and in all 11 `InfoPlist.strings` |
| `check/watch.sh` with 0.0.25 | **4 passed, 0 failed, 0 not run** |
| `blood test app` (debug) | **68 picked, 0 run, 68 refused**: it does not link on the Mac (below) |
| `blood test app --release` | **68 passed, 0 failed, 0 refused, 0 skipped** (`entry_tests.blood` and `watch_host_tests.blood` among them) |
| `phone_walk`, `first.txt` then `again.txt` | built, ran to its end, exit 0 |
| One start in a simulator of my own | starts, draws the first screen (picture), the watch link says its state once; no `Vulti Blood:` line, no crash |

## 1. The builds

`ios/ui_shell/build.sh sim` and `device`, as the branch has them. Neither log has an error or a warning, from Blood
or from Apple's compiler (`build-sim.log`, `build-device.log`; `grep -ci warning`: 0 and 0). The lines that are not
plain progress:

```
build: the shaders will be compiled at the app's first start: this toolkit has no ios/build-metallib.sh
build: __getdirentries64 is in it (reports/ios/ui-plan.md)
```

The first: `b403ece4` has no `ios/build-metallib.sh` (the Mac's own toolkit branch `vulti/ui-ios` has it), so these
builds compile their shaders at the first start.

The whole link, in the program itself:
- simulator: links `WatchConnectivity`, `CoreBluetooth`, `NearbyInteraction`; `_OBJC_CLASS_$_WCSession` is among its
  undefined names, resolved by the system.
- device: `platform IOS`, `minos 17.4`; `_OBJC_CLASS_$_WCSession`, `_OBJC_CLASS_$_CBPeripheralManager`,
  `_OBJC_CLASS_$_NISession`, and the four `os_sync_*` (`wait_on_address`, `..._with_timeout`,
  `wake_by_address_all`, `..._any`: from iOS 17.4 by the SDK's header, `watch-phone-1.md` section 3).

`main.m` for the device compiled against the header `blood build --emit-header` wrote: the stand-in's missing
`vulti_ios_storage_ready` of the first round was the stand-in's alone.

### The watch app, and it inside

The entry's step 1 without its Rust part: `scripts/build-ios.sh` (the Rust core, "for the iPhone app and
`speed.sh`") was NOT run; the watch target built without it. One linker warning in the watch build, from that:

```
Vulti.xcodeproj: VultiWatch: ld: warning: search path '../bindings/ios' not found
```

and one note of Xcode's (`appintentsmetadataprocessor … warning: Metadata extraction skipped, no AppIntents.framework dependency found`).

- `VB_BLOOD=0.0.25 watch/drop-in.sh <v26.9> watchos-sim-arm64`: exit 0, 20 s (`watch-drop-in.log`).
- `xcodebuild -target VultiWatch -configuration Release -sdk watchsimulator … CODE_SIGN_IDENTITY=-`: succeeded.
  The program: 2,937,984 bytes; 264 names with `vb_mac_`, 0 with `uniffi_vulti` (the Blood core, no Rust).
- `VB_WATCH_APP=… build.sh sim`: `embed: VultiWatch.app is org.vulti.blood.watch, for org.vulti.blood`.

`plutil -p "$A/Watch/VultiWatch.app/Info.plist"`:

```
"CFBundleIdentifier" => "org.vulti.blood.watch"
"CFBundleShortVersionString" => "26.6"
"CFBundleVersion" => "41"
"MinimumOSVersion" => "10.4"
"NSBluetoothAlwaysUsageDescription" => "Vulti checks that your iPhone is near when it helps unlock."
"NSNearbyInteractionUsageDescription" => "Vulti measures how near your iPhone is, so it helps unlock only when it's with you."
"WKApplication" => true
"WKCompanionAppBundleIdentifier" => "org.vulti.blood"
```

Both bundles: `Signature=adhoc`, `TeamIdentifier=not set`. The device build was not given a watch app: the entry
builds the watch for the simulator only, and a device one needs a signature of its own.

### The usage texts in the built app

`Info.plist` of the built app, simulator and device alike:

```
"NSBluetoothAlwaysUsageDescription" => "Vulti checks that your watch is near when it helps you unlock."
"NSNearbyInteractionUsageDescription" => "Vulti measures how near your watch is, so it helps you unlock only when it's with you."
```

11 `<lang>.lproj/InfoPlist.strings` in the app (de en es fr it ja ko nl pl pt-BR zh-Hans), each passes `plutil -lint`,
each has both keys; they are the released texts (`usage.py --check`: 0 differ, first round). `built-app-checks.txt`.

### Sizes

The program `vulti-blood`, stripped, simulator, same compiler, store, toolkit and day, all built by me:

| | Bytes | `__TEXT` used | App folder |
|---|---|---|---|
| this branch (`be1f9cec`) | **13,569,968** | 13,347,416 | 18,024 KB |
| `main` (`8935479c`, the clone's HEAD when I built it) | **13,569,536** (the coordinator's figure, and mine) | 13,356,040 | 17,980 KB |
| this branch with the watch app inside | 13,569,968 | | 21,156 KB (the watch app: 3,124 KB) |
| this branch, device | 13,668,216 | | 18,108 KB |

**These two are not "with and without the branch".** `main` is 177 commits past where the branch left it, and it
already has the engine (`blood/watch_phone`) but not `WatchSeam.m` or `watch_host.blood`. The files differ by 432
bytes because both `__TEXT` segments round to the same 13,369,344; inside, the branch uses 8,624 bytes less text
than today's main, which says more about the 177 commits than about the watch. What the branch adds by itself, as
objects: `WatchSeam.o` 32,736 bytes before linking, `libapp.a` 7,784 bytes more (44,934,232 against 44,926,448). A
true figure needs the branch merged onto main and both built. No device build of main was made.

## 2. Tests

| | Picked | Passed | Failed | Refused | Not run |
|---|---|---|---|---|---|
| `check/watch.sh` (0.0.25, `b403ece4`) | 4 | 4 | 0 | 0 | 0 |
| `blood test app` in the assembled workspace | 68 | 0 | 0 | **68** | 68 |
| `blood test app --release` | 68 | **68** | 0 | 0 | 0 |

**The debug run links nothing on the Mac.** Every one of the 68 is refused with the same linker error
(`blood-test-app.log`), whose names are:

```
"_OBJC_CLASS_$_QLPreviewController", "_OBJC_CLASS_$_UIColor", "_OBJC_CLASS_$_UIDocumentPickerViewController",
"_OBJC_CLASS_$_UIImage", "_OBJC_CLASS_$_UIImagePickerController", "_UIAccessibilityIsReduceTransparencyEnabled",
"_vulti_ios_watch_advertise", "_vulti_ios_watch_range", "_vulti_ios_watch_say", "_vulti_ios_watch_took", "_vulti_ios_watch_wait"
ld: symbol(s) not found for architecture arm64
```

The first six are UIKit's, which a Mac program does not have (not this branch's); **the last five are this branch's**:
`watch_out` in the entry calls `WatchSeam.m`, which no test links. A release build drops what is not reached, so
there all 68 run and pass (56 s). So on the Mac `entry_tests.blood` runs with `--release` only; the README's plain
`blood test app` does not. Whether main alone has the same six I did not run.

`phone_walk`: `blood build app.phone_walk.main --release` built (21 s); `./walk <fresh folder> first.txt again.txt`
exit 0 in 6.6 s, 42 lines, ending on the saved test login read back after a restart (`phone-walk-run.log`; the
password is shown as dots). The walk says what is on screen and does not count; there is no pass/fail figure but its
exit code.

Not run again: `watch-broken.py` (20 of 20 with 0.0.23 in the first round).

## 3. One start in a simulator

A simulator of my own, "BloodIOS-e15b" (iPhone 17 Pro, iOS 27.2, `C7DC6410-8706-44BD-91B0-9E8DE0058979`), made and
booted by `simctl`; Simulator.app was not running and was not opened. The app with the watch app inside, installed,
started ONCE. So that a fault could raise no dialog on the Mac, the start had a small library of mine put in
(`DYLD_INSERT_LIBRARIES`: fatal signals and uncaught exceptions end in `_exit`); it was not needed. The app was
alive at 3, 8 and 15 seconds, then stopped by `simctl terminate`; the simulator is shut down, not deleted. No crash
report.

- Picture `watch-phone-2/sim/at-15s.png` (the three are the same bytes): the first page drawn by Blood, in red:
  the shield with its orbit, "VULTI", "A private vault for passwords, files and 2FA codes", Scan, "Add vault",
  and at the foot "? (?)" over "software key".
- The log (`sim/log.txt`, 315 lines): `WCSession initialized`, the delegate set, `activateSession`, then
  **`watch: 20, 14 bytes, first 0`** once (state: not reachable, not paired, no watch app, and the device's name),
  as an unpaired simulator should say. `Vulti Blood:` lines: 0.
- **One thing to look at:** the system's own lines show the session's state arriving 0.74 s later
  (`reachable: NO, paired: NO … WCSession is not paired`), and no second `watch: 20` follows. Either iOS does not
  call `activationDidComplete` for an unpaired simulator, or the seam had let go of the view by then (`give` calls
  `end` when `view.handle` is 0, and after that every `put` is dropped without a word). One start cannot tell which;
  the paired run of the entry's step 5 would (7, then 6 or less, then 7).
- "? (?)" at the foot of the first page is where a version or build would stand. Not this branch's as far as I can
  tell; not compared with main in a simulator.

## Mended

Still the one of the first round, uncommitted in the worktree: `watch-phone-2/1-watch-sh-executable.patch`
(`ios/ui_shell/check/watch.sh` 100644 to 100755). With it the entry's command 4 runs as written.

## For the coordinator

1. The merge hazard of the first round stands: the branch's `main.m:148` logs a trap's text again
   (`NSLog(@"Vulti Blood: %@", why)`); keep main's line of `e3221d05` and add `vb_watch_end();`.
2. `blood test app` without `--release` links nothing on the Mac, and five of the missing names are this branch's.
   Either the README says `--release`, or the test workspace gets stand-ins for the five `vulti_ios_watch_*`.
3. The single `watch: 20` line (above): worth a look in `WatchSeam.m`'s `give`/`end` before the paired run.
4. The std: the 0.0.25 toolkit needs a std newer than the compiler's own commit (`cab85ffb9` over `f81cf33e`); the
   branch's report names "std of `f29d7ce1`", which is the toolkit's commit, not a std.
5. `b403ece4` has no `ios/build-metallib.sh`: shaders at first start in these builds.

## Not done

- The paired simulators (the entry's step 5: 7 / 6 or less / 7, `watch: 21`): no watch simulator was made or paired.
- `scripts/build-ios.sh` of the v26.9 checkout (the Rust core); the watch app for a device; a watch app in the device build.
- A clean with/without size (needs the merge); a device build of main.
- The `ios/lab` Xcode project, generated or built.
- Anything on a device; anything signed with an identity.

Left behind: the worktree with the one uncommitted mode change and an ignored `target/watch` from `drop-in.sh`; the
simulator "BloodIOS-e15b", shut down; everything else under
`/private/tmp/claude-501/s/190793729218/scratchpad/e15b/`.
