# Wear OS: the rows, and a review of the Blood screens

2026-12-30, for `BRIEF.md`. The Apple rows are the Apple Watch session's (`watch-apple.md`). No cryptographer has read any of it. **No real watch has run any of it: everything below is Linux, qemu or Google's emulator.**

**In short:** what a person could use on Wear OS today is the released app 26.9 with the Blood core in the place of the Rust (`wear/`). The Blood screens (`watch/wear-preview`) are a picture of five states, with no phone behind them, and lack things the released app has. **No row is green.**

## The bar

| Row | State | What it rests on |
|---|---|---|
| Features | **the app with its own screens: all of 26.9**, since its program is untouched. **Blood screens: no** (below) | the released app, rebuilt from `fd40ba83`, one library exchanged (`wear/app.sh`) |
| Core against the Rust | arm64-v8a: nothing differs. **armeabi-v7a: not built**, the compiler has no such target yet | below; `../wear/linux.md` |
| Speed | 18 of the watch's 22 calls at or under the Rust, in instructions. Over: `deviceId`, `epoch`, `splitQr`, `newPqIdentitySeed`. **No time from a watch** | below |
| Size | library 1,489,160 bytes against 6,405,728; the app for one arm64 watch 4,220,382 against 9,135,582 | built here |
| Upgrade and back | on one emulator, over one another: 26.6 Rust, 26.9 Blood, 26.9 Rust, 26.6 Blood. The identity's file stayed the same and opened each time (the app opens its Bluetooth service only then). A share's bytes, read and written by Blood as by the Rust of the pin and of 26.9. **Not: a watch that already helps a vault, upgraded** (no phone there) | emulator; the recorded calls |
| Pairs and syncs with a released device | the engine's co-signer and watch tests of 26.9 with both cores asked; a Rust phone with a Blood watch at the core's interface (0.0.25, `../wear/linux.md`). **Not over Bluetooth** | |
| Secrets | the layer in C gives back no block and keeps no buffer unwiped (2,373 blocks over 1,653 calls; both broken copies caught). **Not done: the core's memory in the watch's build, constant time in the machine code.** The Kotlin's own copies are as in the released app | Linux |
| No test door | the library exports the 701 names of the app's Kotlin and nothing else (held against it at each build). The preview is another package | `wear/lib.sh` |
| Look | the app: the released one. Blood screens: below | |
| Massive testing, real hardware | **none on hardware** | `../wear/watch-entry.md` |
| Store rules | the released app's own manifest and texts. Play wants arm64-v8a, there; a 32-bit watch gets nothing until armeabi-v7a is built | |

## 26.9, not the pin

All before today was held against 3f6bfc16. Decision 67 asks for 26.9 (`fd40ba83`), whose watch engine is another: vaults have marks, one phone may have two vaults, and the phone hears when a stream ends. All of that is Kotlin.

- **R8 finds the same 22 calls** in 26.9 (`checks/wear/reach.sh`, `REV=`).
- `wear/stubs.py` now compares those calls and their 14 types, checksums included, in both Kotlin files, and stops at a difference (5 of 5 altered files refused). So the layer written for the pin is right for 26.9, which has 701 symbols instead of 773.
- **26.9's own engine tests, part `cosign`: 132 of 132** on the Rust alone, and with both cores asked. In that run the watch's 22 calls were made 1,495 times, **0 other answers**. The phone's half was answered by the Rust; 17 of its calls are not the same in 26.9 and Blood's layer refused them there.
- The same calls played to the arm64 library under Android 13's own C library: 1,190, 0 wrong. `cosignUnlock` 0.35 of the Rust's instructions, `enrollCosigner` 0.38.

Fork 0.0.25 (`f81cf33e`, std store of `cf3bd4f7` for the preview; the core's std store was the older one). 0.0.27: not yet.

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

**My advice:** keep the Kotlin screens for Wear OS, as decisions 58 and 65 allow, and finish the core under them. The Blood view would need all of the table above and then a host with all of `WatchModel`, to save about 1.5 MB of program and gain nothing a person sees. If the screens are wanted for one look, the ✕ comes first.

Small: a title with a line break or another control character shows Ready in the place of the question, without a word. The released app shows such a name as it is.

## Next

1. armeabi-v7a, when the targets session has a first program running.
2. The core's memory search and the reading of the machine code, for the watch's calls on arm64.
3. A real watch: `../wear/watch-entry.md`.
4. 0.0.27, all of the above again.
