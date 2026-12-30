# The iPhone app's side of its Apple Watch: the system part

2026-12-30, branch `vulti-wip/watch-phone-ios`, on main 4bccc3d4, with `vulti-wip/ios-idle` and `vulti-wip/ios-port` in it. The engine there (`blood/watch_phone`) decides and speaks; this is what is around it on iOS. Original: `apple/PhoneWatch`, `CosignPhone.swift`, `CosignerModel.swift` of release 26.9. No cryptographer has reviewed the core. **Nothing here has been compiled by Apple's compiler or run on a Mac, a simulator, an iPhone or a watch.**

## What is there

| File | What |
|---|---|
| `ios/ui_shell/WatchSeam.m` | WCSession, one message at a time (10 s for the answer); the 16-byte token by Bluetooth for 2.7 s, a later one stays on; a UWB session for 2.7 s, again after a timeout; the time of the next step. All on the main thread |
| `ios/ui_shell/watch_host.blood` | between that and the engine: both apps in front, the vault in front and its live co-signers, `app.wrist.Own` over `app.device.Keys` (no new key), what leaves the roster when a watch stops helping |
| `entry.blood`, `main.m` | six hooks and two. `enclave.py`'s edits for a phone still apply |
| `ios/ui_shell/watch/embed.py` | puts a built watch app in as `<the iPhone app's id>.watch`, the release session's rule, with that app as its companion. No id is written in it. Refuses the released app's id, what is no watch app, and one without the usage texts |
| `ios/lab` | the Xcode project for a phone has the new file, the frameworks and the texts too. With `VULTI_WATCH` the watch app is a target of it, below |
| `ios/ui_shell/watch/usage/` | why it asks for the two radios, the released texts in 11 languages (`usage.py VULTI --check`) |

As released, and worth knowing: the simulators have no radios, so there a watch counts as near; iOS asks for Bluetooth at the first check and not before. Nothing needed a weak link: all three frameworks and every call used are older than iOS 17.4 by Apple's documentation (the Mac's compiler will say).

## Not there

1. **The screens**: add a watch, ask it at an unlock and for a code, the parts after a key change, Remove with a watch. They are in `blood/ui_app`, under its turn rule. The engine's news for them waits in `Watch.news` and is wiped at the end. **Until then no watch can be added on the Blood iPhone app, and none unlocks it.** A co-signer that came by sync gets its session, its nearby checks and its leaving.
2. The pieces for codes (`give_pieces`) go out with those screens.
3. A watch that left with no vault named (a watch app older than 26.9) is taken out only where this phone has one vault: 26.9 counts the vaults it helps, and this app has the files of the vault in front alone. One that named another vault goes when that vault is in front.


## Run, on Linux

Compiler: the fork's 0.0.25 (`f81cf33e`, SHA-256 `901550667b71c4a2…`), std of `f29d7ce1`, toolkit `b403ece4`.

| | Result |
|---|---|
| `check/watch.sh`: the host over the real core, the app's files and a device's keys, with a watch app of the test's that answers offers | 4 of 4 tests: a session with the device's identity, one message at a time, the three nearby checks, the background and back, a stranger's watch, a lost message, leaving (this vault, another, none named), removal within a second |
| `check/watch-broken.py`: the host broken in one place at a time | 20 of 20 caught, before the merge of main; the host is the same since |
| `WatchSeam.m` against stand-in headers, phone and simulator | reads, no warning. They are written from the documentation: this proves names and types against those alone |
| The whole app for `ios-sim-arm64` and, with `enclave.py`, for `ios-arm64`, to a static library | both built after the merge, 41,286,928 and 41,465,808 bytes; the five calls into `WatchSeam.m` are the only new open names. Not linked |
| `embed.py` on made-up apps | 1 taken, 3 refused as they should be |

**Not testable here:** the entry with its hooks. Since the camera and the photo picker came in, the iPhone entry no longer links on Linux (`dispatch_semaphore_wait` is reachable), so `entry_tests.blood` does not run there either; the README still says it does.

The first round of broken copies caught 17 of 18, and the one missed was a real fault, mended before the push: a watch that had stopped helping could be offered one more session.

## A build for a real iPhone and watch, once the owner says yes

`ios/lab/project.sh` takes `VULTI_WATCH`, a v26.9 checkout that `watch/drop-in.sh` made the Blood watch app's for a real watch. The project then has the target `VultiWatch`: the released watch app's own files over the Blood core, id `<the iPhone app's>.watch`, that app as its companion, the version of `release/version`. Xcode builds it first, signs it and puts it into the app. Without `VULTI_WATCH` the project is as before. The watch app's id and team follow the iPhone app's in `ios/lab/project.yml`, or `VB_APP_ID` and `VB_TEAM`, which `vulti-wip/release` sets from the owner's variables.

`ios/lab/check.sh VULTI` makes the project on any computer with XcodeGen, with the watch, without it, and under another id and team, and reads what came out: 0 faults; 6 of 6 broken copies caught. Run on Linux with XcodeGen 2.49.0 (`yonaskolb/XcodeGen` 45ad520d, built with Swift 6.4.2, SHA-256 in `reports/watch/linux.md`). **It says that the project is what was meant, not that it builds.**

```sh
git clone https://github.com/vultisig/vulti $V && git -C $V checkout v26.9; watch/drop-in.sh $V watchos-arm64
export VULTI=$V VULTI_WATCH=$V; sh ios/lab/check.sh <another, untouched v26.9 checkout>; sh ios/lab/project.sh $OUT
cd $OUT/xcode && xcodebuild -project VultiBlood.xcodeproj -scheme VultiBlood -configuration Release -sdk iphoneos \
    -destination generic/platform=iOS -derivedDataPath $OUT/dd CODE_SIGNING_ALLOWED=NO build      # asks Apple nothing
ls "$OUT/dd/Build/Products/Release-iphoneos/VultiBlood.app/Watch"      # VultiWatch.app
```

What the owner has to give, beyond the iPhone's three profiles, which `device-build-1.md` found on the Mac:

1. A yes to register `org.vulti.blood.watch` (or the chosen id and `.watch`), and a development profile for it. There is none on the Mac.
2. The watch in that profile's devices, paired with the phone, in developer mode.
3. **Which watch.** This has arm64 alone, so Series 9, Ultra 2 or later on watchOS 26. An older one needs the `arm64_32` slice, which is not made yet: then `VB_WATCH_ARCHS="arm64 arm64_32" VB_WATCH_FLOOR=10.0`, and both libraries in `drop-in.sh`. The store wants that slice too.

`release/version` says 27.0, build 1. The app on the owner's phone is 26.45 (4420) by `device-build-1.md`: the build number goes down, which was not tried.

## Entry for the iOS queue

On the Mac, from this branch. `V` is a checkout of `vultisig/vulti` at `v26.9` made for this alone. Test vaults only. Simulators of your own, an iPhone paired with a watch (`simctl pair`).

```sh
git fetch && git worktree add ../vulti-watch-phone origin/vulti-wip/watch-phone-ios && cd ../vulti-watch-phone
export BLOOD_SRC=<vultisig/blood> BLOOD_STD_STORE=<std of f29d7ce1> PATH=<the fork's 0.0.25>:$PATH WORDS=$V/i18n/words
# 1. The watch app with the Blood core (reports/production/watch-apple.md, entry W)
(cd $V && scripts/build-ios.sh); VB_BLOOD=0.0.25 watch/drop-in.sh $V watchos-sim-arm64
(cd $V/apple && xcodebuild -project Vulti.xcodeproj -target VultiWatch -configuration Release -sdk watchsimulator \
   SYMROOT=/tmp/vw/sym OBJROOT=/tmp/vw/obj ARCHS=arm64 CODE_SIGN_IDENTITY=- build)
# 2. The iPhone app with it inside
VB_WATCH_APP=/tmp/vw/sym/Release-watchsimulator/VultiWatch.app ios/ui_shell/build.sh sim /tmp/vp
# 3. Does it link for a phone? Unsigned, not installed.
ios/ui_shell/build.sh device /tmp/vpd
# 4. The host's tests on this Mac
ios/ui_shell/workspace.sh /tmp/vws && ios/ui_shell/check/watch.sh /tmp/vws
# 5. Both apps in the paired simulators; what the link says is in the phone's log
A="/tmp/vp/Vulti Blood Screens.app"
xcrun simctl install $PHONE "$A"; xcrun simctl install $WATCH "$A/Watch/VultiWatch.app"
xcrun simctl launch $WATCH org.vulti.blood.watch
SIMCTL_CHILD_CFLOG_FORCE_STDERR=YES xcrun simctl launch --stderr=/tmp/vp/watch.log $PHONE org.vulti.blood
```

Report each with its output:

- 1 to 4: every error and warning of `WatchSeam.m` whole. Mend what is plainly a slip and say what.
- 5: lines `watch: 20, … first N` in the log. N adds 1 (reachable), 2 (paired), 4 (watch app there): **7 with both apps in front**, 6 or less after the watch app is closed (`simctl terminate`), 7 again when it is back. `watch: 21, 17 bytes, first 2` each time the watch app comes to the front. No `Vulti Blood:` line, no crash, the phone still draws.
- `plutil -p "$A/Watch/VultiWatch.app/Info.plist" | grep -i -E 'Identifier|Usage'`: the companion is `org.vulti.blood`.
- Sizes of the iPhone program with and without this branch.

Only after the screens: add the watch, unlock, a code, stop. Only on real devices, and after the owner's word on identifiers: the two questions of iOS (Bluetooth, Nearby Interaction), UWB and Bluetooth each, at more than 3 m no answer, and **how long a session's start holds the main thread**: the released app does it on another one, here Blood's keys and handshake run between two frames.

## Merging

`vulti-wip/release` splits `entry.blood`: the line `if kind != END { … watch_out … }` of `phone_event` goes into both `entry_sim.blood` and `entry_device.blood`, right after `event_drawing`. `build.sh`, `workspace.sh` and `ios/lab` need its variables beside the lines here. If `apple-store/ios` (`vulti-wip/review-store`) is there, `build.sh` takes its texts too; its `make.py` says the app has no watch link: the two keys belong in its list then.

## For the owner

1. The iPhone app's id (decision 73); the watch app's follows from it.
2. The watch app needs a provisioning profile of its own, and is signed before the iPhone app is.
