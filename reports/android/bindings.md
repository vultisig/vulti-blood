# The Blood core behind the Android app's own Kotlin: where it stopped

2026-12-27. **Stopped by the owner in favour of Blood's screens on Blood's core, without a Kotlin layer.** It works as far as it was run and is not finished. An experiment: nothing ships, no cryptographer has read the ports, nothing ran on a phone.

`android/bindings` makes a `libvulti_ffi.so` with UniFFI's 773 symbols over the Blood core; the app's `vulti_ffi.kt` stays as it is. The plan: `bindings-plan.md`. App: vultisig/vulti `3f6bfc16`.

## What ran

| | Result |
|---|---|
| Smoke test, x86-64 | 59 of 59, on Rust and on Blood |
| Engine suite, each core alone, x86-64 | 1494 of 1494 on both; 733 s Rust, 829 s Blood |
| Generated cases through the Kotlin, both cores asked the same, x86-64 | 1,791,660 calls, 316 of 333 functions, 0 wrong. Many of the 316 were only ever refused |
| Generated cases recorded and played to the arm64 library, Android 12's linker and C library under qemu | 544,168 calls, 0 wrong |
| Parts of the engine suite recorded and played on arm64 the same way (smoke, codes, health, add, pq, cosign, prev) | 23,658 calls, 0 wrong |
| The part `share`, the same way | 14 of 156,696 differ, also on x86-64. The recorder left out calls that the app makes while its key is asked, so a session's counter was behind; the two cores agreed while it was recorded. The recorder is mended, **the part was not run again** |
| Blocks that the layer in C gives back, looked at one by one, x86-64 | 375,362 of 375,362 all zeros |

The suite is 13 % slower on Blood; what was looked at is `HiddenPicture.hide`, known from `reports/mac/speed.md`. Two parts each failed one check that has a time limit, on the library that asks both cores and with the machine busy (`cosign`, `prev`). `cosign` then passed three times; `prev` was not run again alone, but passes within the full suite on each core.

**Mistakes put in on purpose** (`checks/broken.sh`, 16 against the generated cases): 8 caught, 6 not caught, 2 did not build. Not caught: the order of the fields a session ends with, an owner code in health, the words of one refusal, and an identity let go too early, which the generated cases do not reach; and two looser checks of malformed bytes, which the Kotlin never sends. Two more, for the wipes, are written and were not run.

## Not done

The other parts of the suite on arm64; Android's and the desktop's unit tests; loading by Android's own runtime; the table of call times through Kotlin (tiny calls such as `KeyShare.epoch` were slower, 2.7 against 0.3 µs, so the rule "no slower than the Rust" is not met); the size of the AAB; Blood's tailcat behind the Kotlin interface.

## Size, arm64

`libvulti_ffi.so`: 4,956,280 bytes stripped, 2,614,520 compressed; the Rust one 7,211,384 and 3,096,847.
