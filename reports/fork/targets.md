# The targets of the Blood core

2026-12-27, for decision 58. The core is the ports and `mac/blood-ffi`. Nothing ships; no cryptographer has read it. "Fork" is `vulti/all-0.0.25` at f81cf33e, whole on Linux x86-64 (`fork-0.0.25.md`). **Where it stands and what is next: the last section, 28 December.**
Speed is the time beside the Rust built for the same target. **"Not run" means that nobody has seen the core run there.**

| Target | Upstream 0.0.25 | Our fork adds | Run where | Speed against the Rust |
|---|---|---|---|---|
| Linux x86-64 | tested by upstream | what all targets get: constant time checked, secrets wiped from the stack, faults | all of it, here | `reports/mac/speed.md` |
| `linux-arm64` | cross-built and tried by upstream | the same | ports under emulation, on an earlier compiler (`reports/crypto/linux-arm64.md`); not on 0.0.25 | not measured |
| `macos-arm64` | tested by upstream | the same; masks of 32 and 64 lanes on arm64 | the app on the owner's Mac, fork on 0.0.23 | `reports/handoff/mac/` |
| `ios-arm64` | static library, built on a Mac | folders read by a public function, on `vulti/targets` | not run; the whole core compiles (below) | not measured |
| `ios-sim-arm64` | the same | the same | not run; the whole core compiles (below) | not measured |
| `android-arm64` | with the NDK, from API 28 | the processor known at compile time, on `vulti/targets`; std asked the running system, which answers wrong under an x86-64 emulator that translates arm64 | under emulation with Android 13's libc, by the Wear OS session, 0.0.25: cosign, pairing, key and log, two seeds, 0 wrong (`reports/wear/linux.md`). The other parts: not run | not measured; by instructions 0.45 of the Rust's for the watch's calls |
| `android-x64` | not there | **the target**, branch `vulti/android-x64`; at least SSE4.2, no AVX | its code on Linux: all parts of the Mac library's cases, one seed, 0 wrong. Not on Android | not measured |
| `watchos-arm64` (Series 9, Ultra 2, SE 3) | static library, watchOS 26 and later | nothing known to be missing | not run; the whole core compiles (below) | not measured |
| `watchos-sim-arm64` | the same, watchOS 10.4 and later | the same | not run; the whole core compiles (below) | not measured |
| `arm64_32` watches (Series 6 to 8, SE 2, first Ultra) | **refused on purpose** | to be written; stays in the fork if upstream declines (decision 55) | the owner has such a watch | |
| `wasm32-unknown`, `wasm32-wasi` | tested by upstream | `@scrub` is refused there, and there are no wipes at a fault | the web demo, on 0.0.23 as released (`reports/wasm/demo.md`) | not measured |
| `windows-x64` | experimental, tested by upstream | nothing known to be missing. How `@scrub` and the wipes at a fault do there is not looked at | on 0.0.23: all 24 parts under Wine, 0 wrong (`reports/windows/core.md`). On 0.0.25: built only | on a real Windows, 0.0.23: 83 of 89 rows faster, the middle one 0.48 (`reports/windows/speed.md`) |
| `windows-arm64` | experimental, only cross-built | the same | not run; the same, 18.5 MB | not measured |
| Wear OS `armeabi-v7a` | not there | `android-armv7`, begun, see the last section | not built for yet | |

**"Compiles":** for the four Apple targets the fork's 0.0.25 gives the core's LLVM IR on Linux (194 pieces each, an empty folder as SDK), and clang 18 makes an arm64 object of every piece. No library, no link: that takes Apple's tools on a Mac.

**Order, after 0.0.25 is whole:** iOS and its simulator; android-arm64 with the NDK, android-x64; the watch's simulator, then `arm64_32`; wasm32 as the web demo needs it; Windows when its session asks.

What each watch target costs: `../android/blood-targets-cost.md`.

## Where it stands, 28 December, work resumes on the 30th

**Branches.** In `vultisig/blood`: `vulti/targets` at 2e45687f, over `all-0.0.25` and the AES block. In this repository: `vulti-wip/targets` at 1f9decb7, not for main yet.
`all-0.0.25` and `all-0.0.23` have NOT moved to the AES block: both builds of the compiler for it ran out of disk here, then were stopped. The block's tests pass, and `vulti/targets`, which holds it, builds.

| | Done | Next |
|---|---|---|
| **iOS and simulator** | `vulti/targets`: folders are read with `getattrlistbulk`; the private `__getdirentries64` is gone from the code made for iOS and watchOS. A script that runs the core's 24 parts in the simulator, tried here with a stand-in for Apple's tools | **The Mac:** `reports/fork/ios-core.md` on `vulti-wip/targets`, half an hour. Nothing of the core's cases has run on iOS yet, and `getattrlistbulk` has never listed a folder |
| android-arm64 | the processor known at compile time | the Android session builds with `vulti/targets`; all parts, and the translating emulator |
| android-x64 | merged into `vulti/targets` | a run on Android |
| windows-x64 | nothing new | the Windows session's cases with 0.0.25 |
| watchOS | as iOS | the Mac: the same script with `watchos-sim-arm64`; then `arm64_32` |
| android-armv7 | the owner's patch over `vulti/targets`, its faults 1 to 5 of `armv7.md` mended in the source. The compiler builds with it and makes its std. **No program was made for ARM with it, nothing run.** Kept as `reports/fork/armv7/work-in-progress.patch` | a first program under qemu, then the core's static library to the Wear OS session. Open: arrays of addresses given to C, socket and file times, the crash trace's own memory calls, the float rule named to clang, `@scrub`, the wipe at a trap, tests |
| wasm32 | nothing new | as the web demo needs |

**Tests of `vulti/targets`:** the core on Linux x86-64, 24 parts, one seed, built-in back end: 0 wrong. 25 test files of what changed: 23 pass. In the other two, three tests fail; one of them fails on `all-0.0.25` too, the other two name clang 23, which is not here, and were not run on `all-0.0.25`. The clang back end, a second seed, the whole suite and speed: not run on it.

Also open: whether the fork can clear an enum's unused room; the size patch for programs with Objective-C; tables per function; a smaller arena block for each worker. `proven-wipes` is on hold.
