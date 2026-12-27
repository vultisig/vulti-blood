# Two more Android targets for Blood: what they cost

2026-12-27, by reading only: upstream 0.0.25 (427981f4), its dev branch (fa9bf527) and our `vulti/all-0.0.25`. Nothing was built or run, no compiler was changed. Times are my estimates, not measurements.

| | `android-x64` | 32-bit ARM (`android-armv7`) |
|---|---|---|
| Who needs it | the phone app's second build, every ordinary emulator | the watch app: the core alone, no tailcat |
| **What upstream has** | nothing, release or dev: "unrecognized target". No commit since 0.0.23 goes toward it | nothing, and no plan found in its docs or commits. It refuses the like, 32-bit Apple watches: "arm64 LP64 only" |
| Kind of work | one more row for two things that are there: x86-64 Linux and Android | a new processor architecture |
| **What the fork would carry** | about 40 places in 20 source files (each place that names arm64 Android), and tests in up to 19 | the 50 lines in 13 files that choose by architecture, the calling rules, the system calls (166 lines of `std`), atomics, and tests; then all of it again at each move to a new upstream |
| My time | 2 to 4 hours, with the compiler built and its tests run | days, not hours; I cannot say how many before a trial of the calling rules |
| Risk for what we have | small: new cases beside old ones | real: shared code for 64-bit targets has to change |

**Advice: do `android-x64` after 0.0.25 is whole. Do not start 32-bit ARM; keep the Rust core for the watch.**

## android-x64

- The target row: x86-64 as on Linux, Bionic as on arm64 Android; its layout, errno, thread-local storage and signal frame.
- **The oldest processor has to be stated.** Blood's default for x86-64 is `x86-64-v3` (AVX2). Android's x86-64 promises SSE4.2 and POPCNT only: with the default, the library would crash on some devices.
- Finding the NDK: it looks for the arm64 start files alone.
- The hardware-crypto probes ask for an "arm64 Linux or Android" in six files; x86-64 takes another way there, which must be the Linux one.
- **How it is tested:** the target table, the IR and the archive here. Linking and running by the Android session, which has the NDK and a system image; x86-64 should run there without emulation. Then the ports' whole comparison with the Rust.
- An issue for upstream could go with it, since any Android app needs it. Whether to write one is the owner's.

## 32-bit ARM

What helps: the compiler knows 32-bit pointers already, for WebAssembly, and `reports/fork/arm64-32.md` has a list of what assumes 64 bits.

What does not:

- **The ports' arithmetic is written for 64-bit limbs.** `std.u64.mul_wide` is used about 950 times and `std.u64.carrying_add` about 2,700, in p256, p384, frost, ed25519 and all that stands on them. Each such product is four 32-bit ones there. No source has to change for that if the compiler takes it apart correctly, but the speed would be several times worse, and
  constant time would have to be shown anew for code that nobody has looked at. C compilers have no 128-bit integers on 32-bit ARM, so what LLVM makes of ours is not a well-trodden path.
- `std.simd` is used in xchacha, keys, shares and quick; 32-bit NEON has half as many wide registers and lacks some of the operations.
- Handles and counters are 64-bit atomics; 32-bit ARM has them, by other instructions.
- `blood/` itself has no `usize` of 32 bits to fear: lengths are `u64` in the language. Their frames to C are; each `len` of the C interface changes its width.
- **How it would be tested:** under emulation, every comparison with the Rust, the constant-time check and the memory search again. valgrind on 32-bit ARM is another tool than the one we rely on.

The gain is one small library on the watch. The watch's arm64 build already works with what we have; only its 32-bit half would stay on Rust.
