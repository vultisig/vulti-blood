# Apple Watch: where the row stands

2026-12-30, the watch session, on main `b156039d`. By a Linux machine and by reading; what the Mac ran is quoted from its reports. No cryptographer has reviewed the core. The Wear OS half is its own session's.

## In short

- **The watch app wraps the Blood core as the owner asked, but in `watch/drop-in.sh`, not in the last two days' work.** The released app's SwiftUI and engine stay; the core below them is Blood. It is built and drawn by hand steps on a Mac, not by a gate.
- **The bar moved: decision 67 makes 26.9 the bar, and all my earlier proof was of 3f6bfc16.** Four of the watch's nine engine files differ (two vaults on one phone; sessions ended on both sides). **Mended today:** the 26.9 watch app makes the same 23 calls, all there, and its engine runs on Blood (below).
- **What keeps the row from green:** no real watch has run it; the older watches' target does not exist, and the store wants it; the Blood iPhone app has no phone half in it yet (its engine is there and tested, `../watch/phone.md`); the paired run was stopped before the first unlock.

## The new folders, by what they are

| Folder | What | In the app? |
|---|---|---|
| `watch/drop-in.sh`, `project.py`, `internal-wrapper-local.py`, `words-watch-local.py` | makes the real app: released Swift, Blood core | **yes, this is the app** |
| `watch/layout`, `watch/view` | the watch's screens drawn in Blood, from fixed examples | no. The web demo takes its status drawing from here |
| `watch/apple-preview` | the same screens through a SwiftUI Canvas (`Canvas.swift`, 114 lines), four examples | no: no session, no share, no core. Nothing in the drop-in names it |
| `watch/wear-preview` | the same in an Android Activity | no; for the Wear session |

**My advice: leave the previews out of the watch app.** Watch apps cannot draw with Metal, so Blood's screens would come through a Canvas adapter that sends each shape through a list. It would replace 359 working lines of SwiftUI and have to earn VoiceOver, the crown and large text again. The owner allowed SwiftUI to stay (decision 58). They are harmless where they are.

**Which compiler passes them:** the fork's 0.0.25, with the std store built from fork commit `cf3bd4f7`. The READMEs name `f81cf33e` for both; that std lacks `std.crypto.wipe_spare` and every package is refused (found and run by `../review-2026-12-30/apple-docs.md`, finding 6: layout 7 of 7, view 7 of 7, apple-preview 3 of 3; not run again by me). The READMEs now say it. The app itself needs none of this: its core was built with 0.0.22 here and 0.0.23 on the Mac.

## Run today on Linux, against release 26.9

| | Result |
|---|---|
| Calls of the 26.9 watch app that the drop-in has | 23 of 23 |
| The library of today's main against the Rust, two seeds, both back ends | 502,857 cases each, 0 wrong |
| Phone and watch over the C interface | 3,360 checks each, 0 wrong |
| **26.9's own engine files on Blood, phone on 26.9's Rust** (`checks/watch/swift.sh`) | 15 rounds, 645 checks, 0 wrong |
| of it, new: a phone in two vaults | unlocks, codes, pieces and stopping go to the vault they name; one's challenge under the other's mark is refused |
| of it, new: **upgrade and back** | a share stored by the Rust core is read and helps; what Blood writes has every field the released app reads, the share byte for byte, and the Rust core answers with it |
| Broken copies on today's main | 36 of 36 caught (30 December; the library cases see all of them, `talk` 19) |
| `drop-in.sh`'s text steps on a 26.9 checkout (Apple's tools replaced by stand-ins) | pass; 49 texts kept in each language, 32,683 bytes |

`drop-in.sh` now cuts the word lists too, as the owner asked on 27 December.

**Speed through Swift against 26.9's Rust, Linux:** the answer to an unlock 0.36, a session 0.57, a message of 60,000 bytes 0.14. The share's id, epoch and vault key: 0.06, as the watch's copy of the wrapper keeps them after the first reading (`watch/kept-facts.py`; that first reading of all three is 1.4 µs against 0.9). Over 1.00, two of 16: two constants (0.1 µs) and a seed made once in a watch's life (2.4 against 1.1). On the Mac's simulator three more were over under load (`../handoff/ios/watch-2.md`); a quiet run is owed.

**Size, the Mac's figures** (`../handoff/ios/watch-4.md`, on 3f6bfc16): app 2,254,959 bytes, the Rust one 12,693,207 as built.

## The row

| What the brief asks | State |
|---|---|
| Features of 26.9 | engine: shown on Linux. The Mac has built 3f6bfc16 only; the screens' Swift is the same in 26.9 |
| Upgrade and back | shown on Linux for the stored state. On a watch it also needs the released app's own id and team: the owner's |
| Secrets | the core's searches are the Mac library's. Not looked for on a watch. Swift's own copies are as in the released app |
| No test door in a build for people | none found: the radios' stand-in is compiled for simulators alone; the owner check of `watch-5.md` was cut in a throwaway copy, simulator only |
| Core against the Rust, on the compiler that builds the app | 0.0.22 here. Owed: 0.0.27 (`../fork/move-0.0.27-BRIEF.md`) |
| Speed, size | above |
| Paired run | joined, "Ready"; lock, unlock, code and stop not reached (`../handoff/ios/watch-5.md`) |
| Real hardware | **none** |
| Store | the released app's privacy manifest and permission texts are in the target. **Apple takes no watch app without `arm64_32` below watchOS 27** (`apple/project.yml` says so; not checked with Apple) |
| The iPhone's side | engine 1,098 checks, 0 wrong, 37 of 37 broken copies caught; not in an app, never on a phone |
| Gate | none: `checks/watch` runs by hand |

## Owed, by whom

1. **Targets session: `arm64_32`.** Without it the owner's watch cannot run this, nor any Series 6 to 8, SE 2 or first Ultra, and an upload is refused unless the floor becomes watchOS 27. This is the largest item.
2. **Mac agent:** entry W below.
3. **Fork session:** 0.0.27; then `checks/watch/run.sh` and `swift.sh` again on it.
4. **Owner:** pair the older watch with Xcode; the identifiers.

5. **The phone's half of the watch is not in the Blood iPhone app:** with it the watch app does nothing. The coordinator divided it on 30 December:
   - its engine, in Blood: **written and tested on Linux** against 26.9's watch Swift, on Rust and on Blood (`../watch/phone.md`), by this session;
   - the Mac's second agent, through the coordinator's queue: WatchConnectivity, Bluetooth, UWB, embedding the watch app. **Not begun**; the eight points are in `../watch/phone.md`;
   - session A: the screens, and the other device's side of adding, which no Blood app has: a Blood Mac cannot help add a watch. It has the list.
   After a key change the released 26.9 app leaves the watch out until it is added again, so there is nothing to port for that.

**Floors:** **watchOS 10.4 is the lowest, where the released app has 10.0: a difference from the release** (the coordinator, 30 December, as decision 30 has the iPhone's at 17.4). Blood waits for a lock with `os_sync_wait_on_address`, which comes with that version; to be confirmed in the SDK's header by the Mac's agent. Watches that stop at watchOS 10 can take 10.4; one still on 10.0 to 10.3 has to update first. The simulator and `arm64_32` 10.4, the arm64 slice 26.0. `project.py` sets 10.4 for the target; for a device build the arm64 slice has to be marked 26.0, to be tried on the Mac.

## Entry W, for `reports/handoff/ios/QUEUE.md`

Not run by anybody in this form. Simulators of your own; test vaults; nothing signed but ad hoc.

```sh
V=../vulti-watch-269; git clone https://github.com/vultisig/vulti $V && git -C $V checkout v26.9      # fd40ba8
(cd $V && scripts/build-ios.sh)                                    # the Rust core, for the iPhone app and speed.sh
export PATH=<the compiler of the day>:$PATH                        # VB_BLOOD=<its version>
python3 checks/watch/calls.py $V                                   # 23 calls, 0 not in the drop-in
watch/drop-in.sh $V watchos-sim-arm64
```

1. Build `VultiWatch`, Release, as in `watch-2.md`. Report the sizes, and `nm`: 27 or so `vb_mac_`, no `uniffi_vulti`.
2. `watch/speed.sh $V <UDID>` three times **on a quiet Mac** (load under 2). Report every row over 1.00.
3. The harness of 26.9 (`CosignerTest.swift` and `CoupleTest.swift` have the cases with marks) on Blood: `--watch` and `--cosigner`, ten times each on a quiet Mac, beside the Rust.
4. The paired run to its end, from `watch-5.md` section 3, steps 10 to 13: lock, unlock by the watch (three times, seconds from tap to open), a code, stop. Then a second vault on the same phone, helped by the same watch.
5. **Upgrade in the simulator:** in one checkout with `project.py --rust` install the Rust watch app and join it; install Blood's over it, same id; unlock. Then the Rust one over that; unlock.
6. The device library: `mac/blood-ffi/build.sh --target watchos-arm64`, trial link, unsigned.

**On a watch, only after the owner's word on identifiers.** Series 9 or later first (`watchos-arm64`), the owner's older one with `arm64_32`: steps 2, 4 and 5; Bluetooth and UWB each; at more than 3 m, wrist down, watch locked, and phone app in the background: no answer; airplane mode on and off in a session; the passcode removed: the share gone; memory and battery over an hour in front.
