# Wear OS: the rows, and a review of the Blood screens

2026-12-30, for `BRIEF.md`. The Apple rows are the Apple Watch session's (`watch-apple.md`). No cryptographer has read any of it. **No real watch has run any of it: everything below is Linux, qemu or Google's emulator.**

**In short:** on Wear OS a person gets the released app 26.9, its Kotlin screens and engine, with the Blood core in the place of the Rust (decisions 58, 65, 71), as an app of its own or, when the owner says so, in the released one's place (`../wear/release.md`). The Blood screens (`watch/wear-preview`) stay a preview and are not packaged. The figures are of the release tree of 31 December (`071fb4fd`; the landed `75a4fb6e` gives the same package to the byte), whose core has the core session's mend of `wire.blood`: **Blood 0.0.27**, `565f42c7`, compiler SHA-256 `f77f9ca7f8b27d60757b2b9268a34e229b819e658cc873dbdb2f5792b49b712b`, Blood's code by libLLVM 20.1, the C and the link by the NDK's own clang (r29, clang-21), core library `25198850…52f1`, unless a line names another. **No row is green.**

## The bar

| Row | State | What it rests on |
|---|---|---|
| Features | **all of 26.9**: its program is untouched | the released app, rebuilt from `fd40ba83`, one library exchanged |
| Core against the Rust | arm64-v8a: nothing differs. armeabi-v7a: nothing differs, but on a compiler that is no pin ("32-bit ARM" below) | "On 0.0.27" below; `../wear/linux.md` |
| Speed | 21 of the watch's 22 calls at or under the Rust, in instructions; all together 0.467. **One exception, accepted by the coordinating session:** `packSummary` when it is a process's first call, 0.4 million instructions once, as the runtime reads its settings; after that 6,588 against 6,911. `deviceId` and `epoch` 100 against 100. **No time from a watch** | below |
| Size | library 1,411,520 bytes against 6,405,728; the app for one arm64 watch 4,155,016 (before the red icon) against 9,135,582, both signed | built here |
| Upgrade and back | 0.0.27, the packages of `wear/release.sh`, on one emulator of Wear OS 4: under the released id over one another, 26.6 Rust, Blood, 26.9 Rust, Blood, 26.9 Rust: the identity's file stayed the same and opened each time (the app opens its Bluetooth service only then). Under its own id beside the released app: an identity of its own, the released one's untouched, each opens its service when in front. **A watch that already helps a vault, too:** joined with the released Rust, Blood over it, the Rust, Blood: the vault opened each time ("In two emulators") | emulator; the recorded calls |
| Pairs and syncs with a released device | the engine's co-signer and watch tests of 26.9 with both cores asked; a released phone whose watch already helps takes the Blood watch app beside it and lets the first go (below); a Rust phone with a Blood watch at the core's interface. **Over Bluetooth between two emulators** ("In two emulators"); never between real devices | below |
| Secrets | nothing found in the core's memory after the watch's calls; nothing unexplained in the instructions they run (both below, arm64, with what they do not see). The layer in C gives back no block and keeps no buffer unwiped (`checks/wear/wiped.sh`: 2,537 blocks over 1,653 calls; both broken copies caught). The Kotlin's own copies are as in the released app | Linux |
| No test door | the library exports the 701 names of the app's Kotlin and nothing else (held against it at each build). The preview is another package | `wear/lib.sh` |
| Look | the released screens in the Blood apps' red: launcher icon and the six colours (`wear/red.py`); a package with the released gold in it stops the build. Seen on the emulator: the icon as it starts, and its screens | [picture](watch-wear-red.png) |
| Massive testing, real hardware | **none on hardware** | `../wear/watch-entry.md` |
| Store rules | the released app's own manifest and texts. Play wants arm64-v8a, there; a 32-bit watch gets nothing until armeabi-v7a is built | |

## On 0.0.27

The engine tests are x86-64, there with clang-18.

| | |
|---|---|
| Cases, arm64 library under Android 13's own C library | 503,836, 0 wrong, 0 traps |
| A phone and a watch across the two cores | 60 rounds, 3,360 checks, 0 wrong, each core as the watch |
| 26.9's own engine tests, part `cosign`, both cores asked | 132 of 132; the watch's 22 calls 1,505 times, 0 other answers |
| The recorded calls of 26.9 played to the arm64 library | 1,190, 0 wrong |

**Correction.** Until today this page said four calls cost more than the Rust. `packSummary` was a fifth, on 0.0.25 too: 213,700 instructions a call against 18,400, and I had passed over it. The first call of a process that allocates in a certain way reads the environment for the runtime's settings, once, 0.4 million instructions; here that fell on `packSummary`. Its second call: 6,588 against 6,911.

## Memory (`checks/wear/residue.sh`)

The Mac's search (`mac/blood-ffi/residue_*.c`) for the parts the watch calls: key shares, pairing and sessions, co-signing. **As it was, it could miss what a call leaves on the stack:** it opens a file on that same stack before it looks. It said "nothing" of a core that leaves a share there. `checks/wear/apart.py` runs each call on a stack of its own and keeps the registers as the call left them; the programs and the core are unchanged.

| 0.0.27 | On the stack after any call | Anywhere once all has ended |
|---|---|---|
| x86-64: key, pairing, co-signing | nothing | nothing |
| arm64: key, pairing, co-signing | nothing | nothing |
| a core without the wipe in `of_key`, both machines | the share's x and k: caught | |
| a core whose `cover_stack` does nothing, arm64 | | a share's root: caught |

**Registers.** On `907a2307` pieces of 8 bytes of a secret stayed in some after a call. The compiler now clears them when an exported function returns: on `0dda65b3` the search finds none, on either machine.

**The whole core:** all 15 programs of the search, both machines: nothing left behind. `calls` once found seven arguments of six calls left behind, none of them of a call the watch makes; the core session read each and accepted them as no secret (`mac/blood-ffi/residue_calls_allowed.h`). With them allowed it finds nothing on either machine.

**Pieces of 8 bytes in freed blocks** (`mac/blood-ffi/freed/pieces.sh`, x86-64): 0 places. A copy whose entries are not wiped: 5 places. The core before the mend gives 0 as well, as its fault showed in unoptimised builds only.

The search does not see Java's copies.

## Constant time (`checks/wear/ct/run.sh`)

A qemu plugin counts how often each instruction of the arm64 library runs and notes the stack and image addresses it uses; calls that differ only in their secrets must agree. **Nothing unexplained on 0.0.27** (the planted leaks were tried on `907a2307`)**:**

- `cosignUnlock`: one challenge, 33 shares: **no difference at all**. `openEnrollPart`, begin: none in 34 calls.
- `openEnrollPart`, end: two courses, as in the Rust: the device's key gives x alone, so the even point is tried and then the odd one. One bit, known.
- The rest differ only where `accepted.txt` says, a reason by each: the allocator, checks of public keys and signatures, ML-DSA's rejected tries. Accepted by my reading of the code, not by a cryptographer.
- Two leaks put into the scalar multiplication, a table entry taken by its index and a scan that stops at the digit: both caught.

It does not see: heap addresses, time itself, code that these cases do not reach. `enrollCosigner` (36 calls of 25 public shapes) and `deviceId`/`epoch` have few calls to hold against each other.

## A watch that already helps a vault (`checks/wear/moves/run.sh`)

Decision 73's move, for a watch: the released engine as the phone, on the Rust; two watch apps as programs of their own, each with its library; between them only the messages of the released link, over pipes; the app in front is the one the phone reaches. 24 checks: the first watch app helps as 6; the second starts empty and is added beside it as 7; both open the vault and the decoy and give the code's piece; 6 is let go and opens nothing, 7 still does; after a key change 7 is useless until added again; it stops by its own choice and the phone hears; the same with a second phone over the open link.

| Phone | First watch app | Second | |
|---|---|---|---|
| 26.9 | 26.9, Rust | 26.9, Rust (the control) | 24 of 24 |
| 26.9 | 26.9, Rust | **Blood** | 24 of 24 |
| 26.9 | **Blood** | 26.9, Rust | 24 of 24 |
| `3f6bfc16` | 26.9, Rust | **Blood** | 24 of 24 |
| 26.9 | 26.9, Rust | Blood, answering for another challenge | 4 failed: caught |

**So the way for a person is:** add the Blood watch app while the released one still helps, see it unlock once, then remove the old one on the phone. The phone's half on Blood is the Android session's. The tag v26.6 is not in the checkout I may read, so the older phone is the pin.

## 26.9, not the pin

All before today was held against 3f6bfc16. Decision 67 asks for 26.9 (`fd40ba83`), whose watch engine is another: vaults have marks, one phone may have two vaults, and the phone hears when a stream ends. All of that is Kotlin.

- **R8 finds the same 22 calls** in 26.9 (`checks/wear/reach.sh`, `REV=`).
- `wear/stubs.py` now compares those calls and their 14 types, checksums included, in both Kotlin files, and stops at a difference (5 of 5 altered files refused). So the layer written for the pin is right for 26.9, which has 701 symbols instead of 773.
- **26.9's own engine tests, part `cosign`: 132 of 132** on the Rust alone, and with both cores asked. In that run the watch's 22 calls were made 1,495 times, **0 other answers**. The phone's half was answered by the Rust; 17 of its calls are not the same in 26.9 and Blood's layer refused them there.
- The same calls played to the arm64 library under Android 13's own C library: 1,190, 0 wrong. `cosignUnlock` 0.35 of the Rust's instructions, `enrollCosigner` 0.38.

This part was run on 0.0.25 (`f81cf33e`).

## In two emulators (`checks/wear/pair.sh`)

30 December, packages of `wear/release.sh`, core on Blood 0.0.27 (`abfcd1d6`, libLLVM 20.1; the upgrade was repeated on `0dda65b3`): a clean image of Wear OS 4 as the watch, a second one as the phone, joined by the emulator's own virtual Bluetooth.

![The package for people; the question; the vault opened; after the upgrade from the Rust; stopping](watch-wear-walk.png)

- **The package for people** installs, starts, and says "No wrist sensor": the released app helps no vault without that sensor, and an emulator has none. What follows is its twin, `WEAR_FOR_EMULATOR=yes` (debuggable: the released app then takes the watch as worn).
- **First walk, 6 of 6:** joined after Yes on the watch, a one-time code with the watch's half, the vault opened (2.96 s) and the decoy (1.45 s), the nearby check passing over Bluetooth LE within its released 2.2 s.
- **Upgrade of a watch that helps, 15 of 15 and then 16 of 16:** joined with the released Rust library in the same app; Blood installed over it; the Rust; Blood. Each time a session, the vault at the first try, a code. No crash.
- **The same upgrade on `0dda65b3`, 16 of 16 twice**, with the core's C by clang-18 and then, 26.46 (4421), by the NDK's clang: the join with the Rust, then Blood, the Rust, Blood, and the stop. The package for people installs and starts. For these runs the images' Bluetooth profiles for sound, calls and messages were switched off, and four of Google's own apps: with them Bluetooth missed Android's 4 s limit and did not come on.
- **The release build, red, 26.46 (4422), 31 December: 16 of 16**, the core library that of the package for people (`a143f0aa…`): the join with the released Rust, Blood over it, the Rust, Blood, each time a session, the vault at the first try and a code; then the stop, heard. No crash. The package for people itself installs and starts ([picture](watch-wear-red.png): it, a code sent, after the stop).
- **Stopping from the watch:** heard by the phone each time it was pressed: twice after a restart of the watch app (Blood, the Rust), once after a fresh join, three times after the upgrades. In two of the runs the phone first heard nothing. The second time pictures showed why: a dialog of the emulator's own, "Wear OS keeps stopping", lay over the app and took the test's press; pressed again, the phone heard it within 2 s. The first was not looked into so; its repeat was right.
- **Idle**, in front and connected: 2 wakings of the app's threads in 20 s or a little more, both Java's cleaners.

**What it is not:** no phone app. The phone is a test app: the released 26.9 engine, the Rust, the released Bluetooth code, no screens. It waits longer than the released one, as the emulators have no hardware help: with the released 15 s for the watch's first word the join failed 4 of 4 times, since the emulated watch needs about 16. The watch app has every released limit. Android's pairing dialog did not come up; a helper said yes in its place. The images' setup wizard was switched off.

## The Blood screens (`watch/view`, `watch/layout`, `watch/wear-preview`)

**Its own checks, run again here:** 27 lifecycle, 14 fixture, 7 rotary, all pass; library 1,331,984 and package 1,397,803 bytes, to the byte as its README says. Seven mistakes put into the Activity and its manifest: 7 caught. Its longest title, 256 bytes, holds every language with a name of 64 characters (234 at most).

Five more in its Blood part (a press during a resize, old input, a wrong length, a forgotten resize, an answer given twice): 5 caught. `turn`, which ties the parts together, has no test; the fixtures lift functions out of `entry.blood` by `sed`, as the other review says of the iPhone's.

**Mended:** `lifecycle.sh` did not compile on JDK 17 outside a UTF-8 locale (`-encoding`).

**It runs on Android, seen for the first time:** on Google's emulator of Wear OS 4 the five screens draw ([picture](watch-wear.png)), and a tap on the check puts the question away. Built for `android-x64` with the fork's `vulti/targets` (`2e45687f`) and the wiping helpers of `cf3bd4f7` laid over its std, which that branch lacks: also that target's first run on Android that I know of. The arm64 build cannot be tried there: Google's translator stops at a half-float instruction that the emulated processor lacks (`kHasF16C`). Not tried: Back, the crown, TalkBack, large text, a round chin.

**What the released app has and these screens do not** (`docs/APP-UI.md`, "A watch's screen"; `WatchActivity.kt`):

| | Released | Blood |
|---|---|---|
| The question | **✕ Cancel and ✓ side by side** | ✓ alone; no is only Android's Back. No decision on record says so |
| After yes | a spinner, "Added", or a red cross and why | nothing |
| Stopping | ⋯, "Stop helping …?", ✕ and a red stop | nothing |
| Status | also "Add on your phone", "Open Vulti on …", "Too far from …", "Add again on …", "Watch locked", "Set a screen lock", "Put it on your wrist", "Allow Bluetooth" with its button | five states: the question, Ready, Unlocked, Code sent, No wrist sensor |
| Scrolling | "Nothing scrolls"; a long name is cut after three lines | long text scrolls |
| Signs | gold tick, grey shield | a green, mint, blue or amber sign for each state |
| Feel, screen kept on | a buzz at ask, yes and no; on while the phone is there | nothing |
| Phone, identity, Keystore, wrist, Bluetooth | yes | none, and it says so |

**Decided 2026-12-30:** the Kotlin screens stay; these are a preview. If they are wanted later, the ✕ comes first.

Small: a title with a line break or another control character shows Ready in the place of the question, without a word. The released app shows such a name as it is.

## Next

1. armeabi-v7a: the whole set again on the commit the targets session keeps, then into a pin.
2. A real watch: `../wear/watch-entry.md`.
3. Nothing of speed is left. `deviceId` and `epoch` took 2,800 instructions. The wipe was 185 of them, not the cause, as this page used to say: the core lends the share whole. Both are public and fixed, so `wear/same.c` asks for them once, when a share is made (`fromBytes`, `enrollCosigner`; both stay under the Rust with it: 0.639, 0.381). Two broken copies of that caught: 84 and 123 wrong of 1,190.
   `vaultPublicKey` likewise since 31 Dec, in the object's `kept` (`android/bindings/vu.h`): 4,200 to 400 instructions, the Rust 5,400; `fromBytes` 0.642. A copy that keeps a wrong byte: 14 wrong, all 14 of its calls. valgrind (x86-64): no bad read or free, and the kept bytes go with their object.

## 32-bit ARM (`armeabi-v7a`): the core alone, on a compiler that is not the pin (`vulti/targets-armv7`)

Nothing of it ships but a test package that says so. Under qemu-arm with Android 13's own 32-bit linker and C library, on `fbe51aef`:

| What | Count |
|---|---|
| the library's cases | 503,836, 0 wrong, 0 traps |
| recorded calls | 1,190, 0 wrong |
| the phone on the Rust, the watch on Blood | 3,360 checks, 0 wrong |
| `threads.c`, three modes of 40 rounds | right |
| memory after the watch's three parts (`residue.sh armeabi-v7a`) | nothing left |
| instructions, all calls | 0.581 of the released 32-bit Rust |

**Speed, on `756b3179`** (its recorded calls 0 wrong; the rest of the set not yet run there): every call at or under the Rust but `packSummary`'s first of a process, 557,000 once, accepted for 32-bit too. `splitQr` 3,263 against 6,616, without a dot 2,442 against 2,887; `packSummary` 13,399 against 31,290, one that cannot be packed 6,415 against 6,951; `vaultPublicKey` some 500 against 7,130. It took one block for the runtime's thread-locals, the core session's `splitQr`, and the kept key.
**Not run:** constant time, the other memory programs, a package, an emulator, a watch.
