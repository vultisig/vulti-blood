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
| Massive testing | fuzzed, cut, slow, without room, killed, pressed at random: 0 wrong, in programs and in two emulators | "Treated badly" below |
| Real hardware | **none** | `../wear/watch-entry.md` |
| Release build | `sh release/build.sh wear OUT`, followed from the docs on a bare Ubuntu 24.04: the same bytes there and here | "From a bare machine" below |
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

## Build 4438, counted whole (31 December, main 7c86390a, the pin 565f42c7)

The core's sources for the watch are the same in 4440 and in the build below. 64-bit: 504,564 cases 0 wrong, 0 traps; 1,190 recorded calls 0; talk 3,360 checks each way 0; **26.9's engine tests 132 of 132 with both cores asked, 1,509 watch calls, 0 other answers** (`checks/wear/engine.sh`); moves 24 of 24, both ways; memory 15 of 15 programs on x86-64 and on arm64; wipes 2,537 blocks, both broken copies seen; pieces 0; constant time nothing unexplained; 0.467 of the Rust's instructions. 32-bit, by the fork's 756b3179 (no pin): 504,564 cases 0 wrong, talk 0, threads 3 of 3, memory of the watch's three programs clean.

## From a bare machine

1 January. A bare Ubuntu 24.04 (debootstrap, 200 MB) in a folder of its own, entered by `chroot`: no compiler, SDK, NDK, Gradle or cache in it; the same kernel and processor as this machine. Only what the docs name was put in: `git curl sudo python3 unzip ca-certificates`, JDK 17. Then `checks/ci/tools.sh` (`VB_NO_FETCH=1`, so the compiler was built: **the pin's bytes**, 15 minutes), `. /opt/vt-gate/env.sh`, the two names, `sh release/build.sh wear OUT`.

**It failed four times, each now mended:** `release/wear.sh` never fetched the pinned SDK and NDK; `wear/verification-metadata.xml` had been written with a full cache and lacked 166 descriptions (`.module` files and three parents) that an empty one asks for; Gradle strips a library only where an NDK lies in the SDK's own folder, so the package was another there and the script's own check refused it (the library is stripped by the script now, and Gradle touches none); the bundle named the builder's folders and had its entries in the disk's order.

**Now: exit 0, the release check 53 needles, 0 found. Twice there from empty caches, and once on the other system in another folder: the same bytes, all four files.** Commit 564d8542, build 4444: APK 4,134,655 bytes `bee29d7b…c729`, bundle 3,728,589 `450d6310…134f` (SHA-256, unsigned).

Maven Central answered 429 (too many requests) for hours from this network: a build from nothing may have to be started again; what came is kept. The library of the watch in the package is 4438's to the byte (`90fc41fe…`).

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

## What the built app leaves outside its memory (`checks/wear/left.py`)

1 January 2027, 26.46 (4448), the emulator's twin of the package (debuggable, the same core library), on a rooted emulator of Wear OS 4. A test vault is made and helped, opened, its decoy opened, codes given. Needles: the vault's share, its post-quantum part, the part key, the code pieces. The program ends the app by a frozen main thread's trace, a native fault and an exception, and looks for any 8 bytes in a row of a needle, in either byte order, or 16 letters of it in hex, base64 or UTF-16: in every file under `/data` that is new or changed since before the vault was made, in the six log buffers, in the crash reports (tombstones, their memory words put back in order; dropbox; traces) and in what `dumpsys` says of it.

- **127 places, 15.0 MB: 0 found.** With `wear/kept.patch` (below): **142 places, 17.5 MB: 0 found.** A secret put by hand into a log, a file of the app and a dump: all three seen.
- **Correction:** the run on 4438 that stood here (101 places) did not look for the share's raw bytes, only for its text, hex and base64. This one does.
- Its own files: the sealed share, the sealed ML-DSA seed (60 bytes), the phone's name (`phones.xml`), two of Android's profiles. Its own log lines say "watch link: connected" or "ended" and the token's strength, no name and no secret.
- **Not seen:** a fault in the middle of a call; a real watch; the picture that the system keeps of the last screen was not read.

## What the watch keeps, in bytes (`wear/kept.patch`, `checks/wear/kept`)

The build lays a patch over its own copy of two Kotlin files. The share and the part key are read and written as bytes, wiped after use; the part key is read again from the sealed file when it is used; the two opened parts of a join and an answered partial are wiped. What the platform's cipher and the handles leave is collected a second after the last read (`Runtime.gc`): 0.1 to 1 s of a background thread in this slow emulator, the app paused for 0.3 to 9 ms; **not measured on a watch**.

- **The stored bytes are the same:** 10 states of 0 to 40 code pieces, half written by the engine without the patch, half with it: each reads the other's and writes the same bytes, and the part key gives the same agreement. 4,000 damaged copies: read or refused alike. Versions 26.6 to 26.9 begin the state with the same fields (read in their sources).
- 26.9's engine tests, part `cosign`: 132 of 132. `checks/wear/hard` with it: 800 damaged messages, 30 kills, 20 cuts, 0 wrong.
- Two emulators: join, code, vault, decoy; then the app without the patch over it, and the one with it again: 15 of 15.
- The running app's memory (610 MB) after a join, after an unlock and after the exchange of the two apps, searched for the share, its post-quantum part and the part key in text and bytes: **one place**, a number of the share in the core's own live object, which an open session needs.
- **Left:** code pieces are text as before. A heap is as it is between a read and the collection.

## Treated badly (`checks/wear/hard`)

The released watch engine with the Blood library in a process of its own, as the watch app; the released phone with the Rust; the link's messages between them altered. The states are in files, written as `WatchSecrets.kt` does. The same questions to a watch with the Rust.

| | Blood | The Rust |
|---|---|---|
| A whole session, one field of a message wrong (a bit, a length, a type, missing, doubled): 5,000 joins and 5,000 asks | 0 wrong, no end of the app or of a session | the same answer by its kind in 9,991; the 9 others turn on the run's own random keys, both ways |
| One message of a join altered, lost, doubled, or a foreign one before it: 300 vaults | each added in the end and opens | the same |
| The link cut at the 1st to the 60th message | 60 of 60 | 60 of 60 |
| Each message up to 0.12 s late: 20 | 20 of 20 | 20 of 20 |
| No room for the share, or for half of it: 20 of 60 | each refused, the first vault's share untouched, added with room | 4 of 12, the same |
| Killed at any moment of a join | 200: a share there and whole, or none; where the phone was told yes, there; all opened after | 60, the same |
| Killed while it saves again and again: 200 | the old state or the new one, whole, each time (15 times a file half written beside it) | 200, the same |

A store that writes in place is caught (13 of 40). The texts of a refusal differ where a public share is no JSON ("the JSON does not read" for serde's own words): they go to the phone as a reason and are shown to nobody.

**The package's twin, in the two emulators** (`hard/emulators.sh`): no room in the shares' folder as the app sees it: refused with "No space left on device", the phone told no, the share from before untouched, added again with room. Killed 12 times in the second half of a join (a join takes more than a minute there): 3 before its share was saved, 9 after, no share lost or cut short, the app started each time, and a vault was added after. Presses: 1,239 in one run, which the emulator's own system screen ended by crashing; a second run was stopped by hand after an hour, its presses not counted, that screen having crashed 339 times (Google's services are switched off there). Our app: no crash in either. In both the shares were gone afterwards. **That was Stop, shown on 4448's twin with a fresh vault:** touches in groups, each position written down and a picture after each group. In the first group one opens "Stop helping Test Phone?", in the third the 16th touch (259, 249) is on its stop button, and the share is gone; the same in a second run from a fresh vault.

**Not done:** a whole disk with no room (it ends the emulator's Bluetooth before the app saves anything); the power going while it saves; two watches; a real one.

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
