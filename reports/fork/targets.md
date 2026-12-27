# The targets of the Blood core

2026-12-27, for decision 58. The core is the ports and `mac/blood-ffi`. Nothing ships; no cryptographer has read it. "Fork" is `vulti/all-0.0.25`, not whole yet (`fork-0.0.25.md`).
Speed is the time beside the Rust built for the same target. **"Not run" means that nobody has seen the core run there.**

| Target | Upstream 0.0.25 | Our fork adds | Run where | Speed against the Rust |
|---|---|---|---|---|
| Linux x86-64 | tested by upstream | what all targets get: constant time checked, secrets wiped from the stack, faults | all of it, here | `reports/mac/speed.md` |
| `macos-arm64` | tested by upstream | the same; masks of 32 and 64 lanes on arm64 | the app on the owner's Mac, fork on 0.0.23 | `reports/handoff/mac/` |
| `ios-arm64` | static library, built on a Mac | nothing known to be missing | not run | not measured |
| `ios-sim-arm64` | the same | the same | not run | not measured |
| `android-arm64` | with the NDK, from API 28 | nothing yet. **Wanted:** the layouts of `stat` and `epoll` by the target; std asks the running system, which answers wrong under an x86-64 emulator that translates arm64 | linked with the NDK by the Android session (`reports/android/`) | not measured |
| `android-x64` | not there | **the target**, branch `vulti/android-x64`; at least SSE4.2, no AVX | its code on Linux: all parts of the Mac library's cases, one seed, 0 wrong. Not on Android | not measured |
| `watchos-arm64` (Series 9, Ultra 2, SE 3) | static library, watchOS 26 and later | nothing known to be missing | not run | not measured |
| `watchos-sim-arm64` | the same, watchOS 10.4 and later | the same | not run | not measured |
| `arm64_32` watches (Series 6 to 8, SE 2, first Ultra) | **refused on purpose** | to be written; stays in the fork if upstream declines (decision 55) | the owner has such a watch | |
| `wasm32-unknown`, `wasm32-wasi` | tested by upstream | `@scrub` is refused there, and there are no wipes at a fault | the web demo, on 0.0.23 as released (`reports/web/demo.md`) | not measured |
| Wear OS `armeabi-v7a` | not there | nothing: upstream's own request is followed | | |

**Order, after 0.0.25 is whole:** iOS and its simulator; android-arm64 with the NDK, android-x64; the watch's simulator, then `arm64_32`; wasm32 as the web demo needs it.

What each watch target costs: `../android/blood-targets-cost.md`.
