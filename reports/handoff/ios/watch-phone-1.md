# Queue entry 15 (b): the iPhone's side of its watch, met by Apple's compiler

DRAFT. 2026-12-30, on the Mac (macOS 26.6, Xcode 27.2 27B52, Apple clang 21.0.0 clang-2100.4.1.1, iPhoneOS/WatchOS SDK 27.2).
Branch `vulti-wip/watch-phone-ios` at `be1f9cec`, in a worktree of its own (`vulti-blood-ios-e15b`, detached). Compiler
`blood-out/all-0.0.23/blood`, `blood 0.0.23 (#a6b7e1c4, store vintage #ce5d0f30)`, read only. Toolkit clone
`blood-ios-src` (fetched; `b403ece4` and `f29d7ce1` are in it now; its checkout untouched). A std store of my own
(384 files, 175 MB, 7.4 s). Nothing committed, nothing pushed, nothing signed, no simulator made or started, no
device touched. Logs and the patch: `watch-phone-1/`.

## In short

- **The whole app was NOT built and NOT linked.** The branch's entry asks for the fork's compiler 0.0.25 (`f81cf33e`).
  This Mac has 0.0.23 only (three builds of it under `blood-out/`). 0.0.23 refuses the iPhone entry, so there is no
  `libapp.a`, no app, no watch app inside, no size. I did not fetch or build a compiler.
- **The new Objective-C was compiled by Apple's compiler, simulator and device: 0 errors, 0 warnings** with
  `build.sh`'s own flags (`-std=c23 -fobjc-arc -O2 -Wall -Wextra`, min iOS 17.4). So no call in it is newer than 17.4
  (`-Wunguarded-availability` is on by default and said nothing).
- **The Objective-C objects link against the SDK's frameworks** with only Blood's own names left open (11 simulator,
  12 device).
- **Host tests: 4 passed, 0 failed, 0 not run** (with 0.0.23, not the entry's 0.0.25). Broken copies: 20 of 20 caught.
- **`os_sync_wait_on_address` is there from iOS 17.4 and watchOS 10.4**: the header says so (below).
- One mend, uncommitted, as a patch: `check/watch.sh` is not executable in git.

## 1. Build and link

### The Blood side: stopped

| Try | Result |
|---|---|
| `build.sh sim` as written, 0.0.23, the toolkit the script picks for it (`1137f818`) | refused, `build-sim-nowatch.log` |
| the same with `UI_REV=b403ece4` (the toolkit the script picks for 0.0.25) | refused, `build-sim-0.0.23-toolkit-b403.log` |

The errors whole:

```
[load] rejected unbound_name: ui.engine.BLUR_POINTER (app/main.blood) at app/main.blood:447:71
   --> app/main.blood:447:71
    |
447 |     let cancel = ui.engine.HostEvent { kind: ui.engine.EV_BLUR, mods: ui.engine.BLUR_POINTER, a: 0, b: 0, t_ns: now }
```

```
[access] rejected block_expand: a callee uses its block formal, or a place parameter inside a closure, as a value (vulti_app:app.turn) at app/main.blood:670:9 (expr 656)
   --> app/main.blood:670:9
    |
670 |         d.view.frame_with(d.front, h) { f, mut v =>
671 |             let native = BarMaterial.apply(f, mut v)
672 |             paint_phone(f, mut v, native)
673 |         }
error: 1 definition(s) refused
```

Neither is this branch's doing: both lines are in `ios/ui_shell/entry.blood` on `main` (a3e0b89e) and on
`vulti-wip/ios-first-page` (3f25767a) too (the second since `0dfad127`). The first is the old toolkit; the second is
the compiler: **the iPhone entry needs the 0.0.25 compiler (or 0.0.27 once the pins move), which is not on this Mac.**
Not done for that reason: `libapp.a` for either target, the app, the device link, the watch app (the entry's step 1:
`drop-in.sh` with `VB_BLOOD=0.0.25`, and `scripts/build-ios.sh` of a v26.9 checkout), `embed.py` on a real watch app,
the simulators (step 5), sizes with and without the branch.

### Apple's compiler on the Objective-C: done

`build.sh`'s compile line, per file, toolkit `b403ece4` (`pkg/ui` of the assembled workspace). `BloodApp.h` is the
stand-in `ios/ui_shell/check/BloodApp.h` and not the one `blood build --emit-header` writes, since there was none.

| File | Simulator (`arm64-apple-ios17.4-simulator`, `-DVB_DRIVE`) | Device (`arm64-apple-ios17.4`) |
|---|---|---|
| `WatchSeam.m` | 0 errors, 0 warnings | 0 errors, 0 warnings (CoreBluetooth and NearbyInteraction are compiled here only) |
| `main.m` | 0, 0 | 1 error, the stand-in header's, see below; with the declaration added: 0, 0 |
| `drive.m` | 0, 0 | not in a device build |
| `BloodView.m`, `metal_mac.m` (toolkit) | 0, 0 | 0, 0 |

The one error, whole (`clang-device-main.log`):

```
ios/ui_shell/main.m:76:12: error: use of undeclared identifier 'vulti_ios_storage_ready'
   76 |     return vulti_ios_storage_ready(a.bytes, a.length, g.bytes, g.length) ? dest : nil;
      |            ^~~~~~~~~~~~~~~~~~~~~~~
1 error generated.
```

`vulti_ios_storage_ready` is what `enclave.py` adds to a device entry; the stand-in header does not have it. With
`extern bool vulti_ios_storage_ready(const uint8_t *, size_t, const uint8_t *, size_t);` appended to a copy of the
header in scratch, `main.m` compiles for the device with no output. Not a fault of the branch; the real header
would have it.

**Warnings of the new Objective-C with the build's flags: none.** With more asked than the build asks
(`-Wpedantic -Wnullable-to-nonnull-conversion -Wimplicit-retain-self -Wstrict-prototypes -Wdeprecated`), three, whole
(the first in both builds, the other two in the device build):

```
ios/ui_shell/WatchSeam.m:116:21: warning: implicit conversion from nullable pointer 'NSData * _Nullable' to non-nullable pointer type 'NSData * _Nonnull' [-Wnullable-to-nonnull-conversion]
  116 |     [all appendData:[UIDevice.currentDevice.name dataUsingEncoding:NSUTF8StringEncoding]];
      |                     ^
ios/ui_shell/WatchSeam.m:198:89: warning: implicit conversion from nullable pointer 'NIDiscoveryToken * _Nullable' to non-nullable pointer type 'id _Nonnull' [-Wnullable-to-nonnull-conversion]
  198 |     NSData *mine = session.discoveryToken ? [NSKeyedArchiver archivedDataWithRootObject:session.discoveryToken requiringSecureCoding:YES error:NULL] : nil;
      |                                                                                         ^
ios/ui_shell/WatchSeam.m:209:110: warning: implicit conversion from nullable pointer 'NIConfiguration * _Nullable' to non-nullable pointer type 'NIConfiguration * _Nonnull' [-Wnullable-to-nonnull-conversion]
  209 |     if (reason == NINearbyObjectRemovalReasonTimeout && session.configuration) [session runWithConfiguration:session.configuration];
      |                                                                                                              ^
```

198 and 209 are checked for nil just before; 116 is nil only if a device's name cannot be written as UTF-8. Nothing
mended. `clang --analyze` of `WatchSeam.m`, both builds: no finding.

### The partial link

All Objective-C objects of a build linked with `build.sh`'s frameworks (WatchConnectivity, CoreBluetooth and
NearbyInteraction among them; the device with Security, LocalAuthentication, CryptoKit) and no `libapp.a`. The linker
fails, as it must, and what it lists as undefined is Blood's alone:

- simulator, 11: `blood_ios_close`, `blood_ios_event`, `blood_ios_open`, `blood_last_trap_code`, `blood_last_trap_msg`,
  `vulti_ios_bell`, `vulti_ios_busy`, `vulti_ios_can_find`, `vulti_ios_can_step_photo`, `vulti_ios_gallery_hit`, `vulti_ios_left`
- device, 12: those and `vulti_ios_storage_ready`

So every class and constant `WatchSeam.m` names (`WCSession`, `CBPeripheralManager`, `CBUUID`,
`CBAdvertisementDataServiceUUIDsKey`, `NISession`, `NIDiscoveryToken`, `NINearbyPeerConfiguration`) is found in the
SDK's libraries. `WatchSeam.o` defines the five names `watch_host.blood` calls (`vulti_ios_watch_took`, `_say`,
`_advertise`, `_range`, `_wait`) and the two `main.m` calls (`vb_watch_begin`, `vb_watch_end`). Not shown: that the
five have the shape Blood calls them with, which only the real link and a run show.

## 2. Host tests

`ios/ui_shell/workspace.sh` then `ios/ui_shell/check/watch.sh`, on this Mac (arm64), compiler **0.0.23**:

| Toolkit | Passed | Failed | Not run |
|---|---|---|---|
| `1137f818` (the script's pick for 0.0.23) | 4 | 0 | 0 |
| `b403ece4` (its pick for 0.0.25) | 4 | 0 | 0 |

`ok listed=0 picked=4 executed=4 passed=4 failed=0 skipped=0 refused=0`, both times. The test leaves the entry out,
which is why 0.0.23 can run it.

`check/watch-broken.py` (not asked by the entry; 1 min 49 s): **20 of 20 caught**, each by a failing test and none by
the compiler (`watch-broken-0.0.23.log`).

**The entry's command 4 fails as written**: `nice: ios/ui_shell/check/watch.sh: Permission denied`. The file is
`100644` in git (so are `watch-broken.py`, `embed.py`, `usage.py`, which the scripts call through `python3`, and
`check/first-page.sh` of part (a)). I ran it through `sh`. Mend: `watch-phone-1/1-watch-sh-executable.patch` (the mode
of `watch.sh` alone), in the worktree, not committed.

Not run: `entry_tests.blood`, `phone_walk` (part (c); they need the entry, so the 0.0.25 compiler).

## 3. `os_sync_wait_on_address`

`usr/include/os/os_sync_wait_on_address.h`, the same file byte for byte in `iPhoneOS27.2.sdk` and `WatchOS27.2.sdk`
(and in both simulator SDKs). Lines 38 and 39:

```c
#define OS_WAIT_ON_ADDR_AVAILABILITY \
	__API_AVAILABLE(macos(14.4), ios(17.4), tvos(17.4), watchos(10.4))
```

That macro stands before each of `os_sync_wait_on_address` (line 154), `os_sync_wait_on_address_with_timeout` (268),
`os_sync_wake_by_address_any` (339) and `os_sync_wake_by_address_all` (370), the four the Blood runtime leaves open
(`reports/handoff/ios/link-1/undefined-outside.txt`), and before `..._with_deadline` (210). **Yes: all are there from
iOS 17.4 and from watchOS 10.4, exactly our lowest systems.** One version lower (17.3, 10.3) they are not.

The frameworks, from the same SDK's headers: `WCSession` `ios(9.0)`; `NISession` `ios(14.0), watchos(7.3)`;
`NISession.deviceCapabilities` `ios(16.0), watchos(9.0)`; nothing needs a weak link at 17.4, as the branch's report said.

## 4. A paired iPhone and watch: what a real test needs (written, not run)

No Apple Watch is paired to this Mac, and simulators have no radios.

Needed first:
1. The 0.0.25 compiler on the Mac, so the app and the watch's Blood core build at all.
2. The owner's word on the ids (decision 73): the iPhone app's, and `<that>.watch` for the watch app. Registered ids,
   and a development profile for EACH of the two (the watch app is signed first, then the iPhone app). Both devices
   registered with the team. None of this was done.
3. The watch app as a target of `ios/lab/project.yml` (the branch's "Not there" 4): `build.sh device` does not sign,
   and `embed.py` voids the watch app's signature.
4. An iPhone with UWB (11 or later) on iOS 17.4 or later, and an Apple Watch with UWB (Series 6 or later, not SE) on
   watchOS 10.4 or later, paired to each other; a second watch without UWB, or a second phone, for the Bluetooth-only
   path. Developer Mode on both. The oldest system available matters: 17.4 and 10.4 if any device still has them.
5. The screens ("Not there" 1): until `blood/ui_app` has them, no watch can be added on the Blood iPhone app, so on
   devices only the link's state and a co-signer that came by sync can be tried.

Then, with a test vault only:
- The link: both apps in front, the phone's log says `watch: 20, … first 7`; watch app closed: 6 or less; back: 7;
  `watch: 21` when the watch app comes to the front. (A device build has no `VB_DRIVE`, so no such lines: a debug
  build with it, or a look through the screens.)
- The two questions of iOS, each once and at the right moment: Bluetooth at the first nearby check and not at the
  app's start; Nearby Interaction at the first ranging. The texts shown are the released ones, in the phone's language.
- Each answered No: Nearby Interaction refused leaves Bluetooth (`_refused`); Bluetooth refused or switched off: the
  watch says "not near", nothing hangs, nothing crashes.
- Near: at arm's length an unlock by the watch succeeds, by UWB and, on the pair without UWB, by Bluetooth. Far: at
  more than 3 m no answer. Through a wall or with the watch off the wrist: as the released app.
- Time: how long a session's start holds the main thread (the branch's own question: Blood's keys and handshake run
  between two frames here, the released app uses another thread). Instruments, Time Profiler or hangs, on the oldest
  phone.
- The edges: the phone app in the background and back; the watch out of reach in the middle of a message (the 10 s);
  a second watch switched to (`sessionDidDeactivate`); the watch app removed; the phone restarted; a watch that
  stops helping leaves the roster within a second and the linked devices hear of it.
- After the screens: add the watch, unlock three times with seconds, a code by the watch, stop on the watch.

### The usage texts

No app was built, so **"present in the built app" is NOT shown.** What is shown:
- `watch/usage.py <v26.9> --check` against the released app's files (taken with `git archive v26.9` from the local
  clone of the released repository, `fd40ba83`, read only): `usage: 11 languages, 0 differ`; `ios/lab/Info.plist`
  has the same two English texts (lines 58 and 70).
- `build.sh`'s own lines for the texts, run on an empty folder: 11 `<lang>.lproj/InfoPlist.strings`, each passes
  `plutil -lint`, each with both keys. Its `usage` function gives for `Info.plist`:
  `NSBluetoothAlwaysUsageDescription` = "Vulti checks that your watch is near when it helps you unlock.",
  `NSNearbyInteractionUsageDescription` = "Vulti measures how near your watch is, so it helps you unlock only when it's with you."
- `embed.py` on made-up apps: 5 of 5 as they should be (1 taken as `org.vulti.blood.watch` with companion
  `org.vulti.blood` and the phone's version; refused: the released id, a child of it, no watch app, a watch app
  without the texts).
- `ios/lab/project.yml` names `WatchSeam.m`, the `usage` folder and the three frameworks. The project was not
  generated or built.

## 5. Mended

`watch-phone-1/1-watch-sh-executable.patch`: `ios/ui_shell/check/watch.sh` 100644 to 100755. In the worktree,
uncommitted. Nothing had to be mended for Apple's compiler.

## For the coordinator

1. **The compiler.** Entry 15 cannot be built here with what the Mac has: the iPhone entry on `main` itself is
   refused by 0.0.23 (`block_expand` at `d.view.frame_with(d.front, h) { … }`). Which compiler should the Mac build
   (the fork's 0.0.25 `f81cf33e`, or 0.0.27 `f26e8fb64`), and may this agent build it?
2. **A trap's text would go to the log again.** The branch's `main.m:148` is
   `view.failed = ^(NSString *why) { NSLog(@"Vulti Blood: %@", why); vb_watch_end(); };`. `main` has, since `e3221d05`
   (decision 63, not in this branch), `(void)why; NSLog(@"Vulti Blood: the view failed, trap %d", (int)blood_last_trap_code());`
   with the note that `why` may hold values. The merge must keep main's line and add `vb_watch_end();` to it.
3. The stand-in `check/BloodApp.h` lacks `vulti_ios_storage_ready`, so `check.sh` cannot read `main.m` as a device
   build would.
4. The three nullable warnings above, if the build is ever to ask for them.
5. The branch's README still says the entry tests run on Linux (the branch's report says so itself).

## Not done

The app for the simulator and for a device; the link of the whole; the watch app and its embedding; sizes; anything
in a simulator (none was made: there is no "BloodIOS-e15b"); the Xcode project of `ios/lab`; `entry_tests` and
`phone_walk`; anything on a device.
