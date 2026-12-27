# More targets for Blood: two for the watches, one for the phone

2026-12-27, for decision 54 (the watches shall call a Blood core). By reading: upstream 0.0.25 (427981f4), its dev branch (fa9bf527), our `vulti/all-0.0.25`, `scripts/build-ios.sh` and `android/watch/build.gradle.kts` of the app at 3f6bfc16. **No target was built, no compiler changed.**
What clang 18 makes of a few operations on each processor was tried, and is marked so. Times are guesses. This replaces the page's first version, which mixed the two watches and advised against 32-bit ARM.

| | 1. `android-x64` | 2. Apple Watch `arm64_32` | 3. Wear OS `armeabi-v7a` |
|---|---|---|---|
| Who needs it | emulators, the phone app's second build | Series 6 to 8, SE 2, the first Ultra | watches that run 32-bit apps only |
| Processor | 64-bit Intel | **64-bit ARM, 32-bit pointers** | 32-bit ARM |
| Upstream | not there, no plan found | **refused on purpose:** "Apple app slices are arm64 LP64 only" | not there, no plan found |
| The ports' arithmetic | as on Linux | **as on arm64:** the same instructions (tried) | 64-bit limbs taken apart, no library calls (tried) |
| New in the compiler | a row that joins two known ones | 32-bit pointers beside a real operating system | that too, and a processor with its calls, atomics, system calls and register wipes |
| My guess | 2 to 4 hours | 1 to 3 days | 3 to 7 days after 2, as it uses 2's work |
| Tested by | the Android session, natively | **only a real older watch runs it.** No emulator does; Apple's simulator is arm64 | emulation (qemu-user), then a watch |
| Carried at each upstream move | small | medium: about 14 places, the runtime among them | the largest thing in the fork |

**The newer Apple Watches (Series 9, Ultra 2, SE 3) and 64-bit Wear OS need nothing.** `watchos-arm64` and `android-arm64` are upstream's own targets. xchacha was built for the first (`../fork/arm64-32.md`), the whole core for the second (`size-arm64.md`). I have not seen a run on either watch.

**Order:** 1, 2, 3, after 0.0.25 is whole. 2 and 3 share their hardest part, a runtime with 32-bit pointers on a real system, so 2 pays for some of 3.

## 2. Apple Watch, arm64_32

`../fork/arm64-32.md` has the list from an earlier look, 14 places; it still holds on 0.0.25 as far as I read. In short:

- **Nothing changes in the ports.** Lengths in Blood are 64-bit in the language on every target, WebAssembly's 32 bits included. The same operations compiled for arm64 and arm64_32 gave the same number of instructions, wide products, carries and choices without a branch (tried).
- **The compiler's back end** is LLVM's arm64 one; the triple is `arm64_32-apple-watchos`. 32-bit pointers are known from WebAssembly.
- **What is new:** the runtime that asks Apple's C library for memory, threads and time, with that library's 32-bit `size_t` and `long`; the layout of its structures; the calling rules for records with pointers in them; the crash trace; and a CPU floor without dot product and SHA-3.
- The runtime for tasks was not read. If the watch's core calls no task, it can wait.
- **Our own wipes** (`@scrub`, trap wipes) are written for arm64 registers and should carry over; to be shown.
- **It cannot be tested without such a watch.** Does the owner have a Series 6 to 8, an SE 2 or a first Ultra? Without one, the most I can show is that the machine code is arm64's but for pointers, by comparing the two builds. I would not call that tested.
- Building the library needs a Mac, for Apple's `libtool` and SDK.

## 3. Wear OS, armeabi-v7a

- **Wide products are no library call.** `u64 x u64 -> u128` becomes 14 instructions with `umull` and `umlal`, in line; with an addition, 18. arm64 has 4 and 5 (tried, for a Cortex-A7). Carries, 64-bit and 128-bit shifts by any amount, and the choice between two values have no branch and no call.
- **Division is a call.** Every 64-bit division, by a constant too, becomes `__aeabi_uldivmod`, whose time depends on the numbers. By a text search, mlkem, mldsa, p256, p384, frost, keys and xchacha divide only lengths, counters and constants. The one division of something secret is a one-time code's last step in totp, on 32 bits; it has to be looked at.
- **That `umull` takes the same time for all numbers has to be shown for the processors in question.** ARM's smallest ones, not those of watches, are known for the opposite. I have found no word of ARM's on it here, and did not look further.
- **Speed:** three to four times the instructions for each product, and half as many registers to keep the numbers in, so P-256, P-384 and Ed25519 will be several times slower than on arm64. That is so for the Rust as well: **the bar is the Rust built for the same target**, where most of its curves use 32-bit limbs made for this. I expect
  Blood to be over 1.00 there with 64-bit limbs. How far is a measurement, for the owner to judge.
- ML-KEM, ML-DSA, SHA-2 and ChaCha work on 32-bit numbers or bytes and should fare better. SHA-512 does not.
- **New in the compiler:** the processor itself (about 50 places in 13 files choose by it), the soft-float calling rules of `armeabi-v7a`, 64-bit atomics, the system calls and their other numbers (166 lines of `std`), signal frames, and the register wipes for `@scrub`.
- **Tests:** the ports' whole comparison and the memory search under qemu-user, which has to be downloaded for ARM (`qemu-arm`; to be asked for). The constant-time check runs under valgrind, which works for 32-bit ARM only on such a machine; under emulation it would need another way.

## 1. android-x64

- The target row: x86-64 as on Linux, Bionic as on arm64 Android; its layout, errno, thread-local storage and signal frame. About 40 places in 20 source files name arm64 Android; tests in up to 19.
- **The oldest processor has to be stated.** Blood's default for x86-64 is `x86-64-v3` (AVX2); Android's x86-64 promises SSE4.2 and POPCNT only. With the default the library would crash on some devices.
- The search for the NDK looks for the arm64 start files alone. The hardware-crypto probes name "arm64 Linux or Android" in six files; x86-64 must take the way of Linux there.
- Tested here: the target table, the IR and the archive. Linking and running, then the ports' comparison: the Android session.

## Upstream

An issue asking for each is allowed. For `arm64_32` upstream has said no in its own error message, so an issue should say why it matters: most Apple Watches sold before late 2023 run nothing else. None is written yet.

## For the owner

1. An older Apple Watch to test on, or the word that a comparison of machine code is enough for a first step.
2. Whether being slower than the Rust on 32-bit Wear OS is acceptable, once there is a figure.
