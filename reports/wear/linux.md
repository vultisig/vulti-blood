# The watch's core calls on arm64-v8a, on Linux

2026-12-27, for decision 65. The library of main 31d57d9, built with the fork `ee537182` (0.0.23), app `3f6bfc16`. An experiment: nothing ships, no cryptographer has read the ports. **Nothing here ran on a watch.** The plan: `plan.md`.

**On arm64-v8a the watch's 22 calls answer as the Rust does, under Android 13's own linker and C library: no difference in any run. They take 0.45 of the Rust's instructions over the app's own co-signer tests. The library is 1.51 MB, the Rust's 7.21. armeabi-v7a is not built: the compiler has no such target yet.**

## What ran

| | Result |
|---|---|
| The released app's own engine tests, part `cosign` (co-signer and watch; phone and watch both in Kotlin through JNA), Linux x86-64 | **151 of 151** on the Rust alone, on Blood alone, and with both asked the same: 2,663 calls, 0 other answers |
| The same calls recorded and played on arm64 | Blood with every call: 2,663 calls, 0 wrong. The watch's own library: 1,107 calls of its 22, 0 wrong; 299 more need objects that only a phone's call makes, and are left out |
| The library's cases for the watch's functions (cosign, pairing, key, log), two seeds, answers from `vulti-ffi`, on arm64 | **502,857 cases, 0 wrong, 0 traps** |
| A phone and a second device on the Rust, the watch on Blood (`checks/watch/talk`: joining, a key change, unlocks, refusals), both cores on arm64 | 60 rounds, 3,360 checks of 30 kinds, 0 wrong; the same with the Rust in the watch's place |
| Broken arm64 cores | 3 of 3 caught: `cosign_unlock` 2,992 cases wrong, `secure_session_open` 399, `key_share_to_bytes` 4,498. All 36 for the watch's functions were caught on x86-64 (`../watch/linux.md`), not repeated here |
| Broken copies of what this work adds (`wear/`) | 2 of 2 caught by the played calls: the last co-signer's id answered with the first, 159 wrong; `epoch` left out of the list, 80 wrong |
| The released `armeabi-v7a` Rust library under Android 13's 32-bit linker and C library | loads; 1,406 recorded calls of the 22, 0 wrong. So the ground for the Blood one is ready |

**So the conversation ran in three mixes:** Rust with Rust, Rust phone with Blood watch, Blood with Blood.

All of it on arm64 ran twice, on the library before 31d57d9 (`vaultPublicKey` without a square root) and on it; the broken cores before it only.

## On Wear OS 4 itself, emulated

Google's x86-64 image of Wear OS 4 translates `arm64-v8a`. It boots here without `/dev/kvm`, far slower than a watch, with Android's own multiplier for slow machines (`ro.hw_timeout_multiplier` 50; without it the watchdog restarts it for ever).

| | Result |
|---|---|
| **The released watch app with the Blood library** (`wear/app.sh`, 4.34 MB) | installs as `arm64-v8a`, starts, makes its identity with a seed from the Blood core and seals it by the Keystore, then says what the released app says there: "No wrist sensor" ([picture](wear-os-4.png)). **No further:** without that sensor a release build helps nobody, and there was no phone |
| The released engine's 151 checks on Android's runtime, through JNA (`ondevice.sh`, `ondevice/`), without Android's screens | **Blood: 147 passed, none failed, then it waited in vain at the 148th ("over the open link").** The Rust stops at the same check with 146 passed and one failed ("back in reach, it helps again"), which Blood passed |

So the last 4 checks ran on neither core there; on Linux all 151 pass on both. Why both stop at that check was not found; I take it for a time limit of the engine that so slow a machine misses, and have not shown it. In that copy of the tests alone, how long they wait for something was made 20 times longer; the engine's own limits are the released ones.

## Work for each call, arm64-v8a

**Instructions, not time.** No arm64 machine is here, and qemu's times say nothing about a watch. The counts are exact (a loop of a million more rounds counts 3,000,000 more), but a watch does not take the same time for each instruction. Thousands of instructions for one call at UniFFI's symbols, where the app's Kotlin enters; the mean over the recorded tests.

| Call | Calls | Rust | Blood | Blood / Rust | Rust, armeabi-v7a |
|---|--:|--:|--:|--:|--:|
| `sessionresponder_new` | 27 | 19,556.3 | 8,380.8 | 0.43 | 62,660 |
| `keyshare_from_bytes` | 145 | 1,702.1 | 1,083.6 | 0.64 | 5,440 |
| `cosign_unlock` | 8 | 20,100.7 | 7,155.9 | 0.36 | 68,150 |
| `enroll_cosigner` | 7 | 22,070.9 | 8,460.8 | 0.38 | 74,630 |
| `sessionresponder_complete` | 25 | 3,708.1 | 2,404.8 | 0.65 | 16,740 |
| `read_offer` | 82 | 453.0 | 169.7 | 0.37 | 1,540 |
| `securesession_open` | 225 | 135.6 | 26.2 | 0.19 | 180 |
| `securesession_seal` | 227 | 134.0 | 25.9 | 0.19 | 170 |
| `pack_delta` | 7 | 1,017.1 | 144.8 | 0.14 | 1,180 |
| `open_enroll_part` | 15 | 413.8 | 203.3 | 0.49 | 1,560 |
| `unpack_sync` | 9 | 672.9 | 25.7 | 0.04 | 760 |
| `keyshare_to_bytes` | 21 | 184.4 | 85.1 | 0.46 | 370 |
| `sessionresponder_response` | 27 | 81.8 | 9.2 | 0.11 | 110 |
| `securesession_peer_identity` | 45 | 28.1 | 7.6 | 0.27 | 40 |
| `keyshare_vault_public_key` | 31 | 5.5 | 5.6 | 1.02 | 10 |
| `split_qr` | 24 | 4.4 | 5.9 | **1.34** | under 10 |
| `pack_summary` | 2 | 17.6 | 8.4 | 0.48 | 20 |
| `new_pq_identity_seed` | 12 | 2.9 | 3.9 | **1.34** | under 10 |
| `cosigner_first_id` | 159 | 0.1 | 0.1 | 1.00 | under 10 |
| `cosigner_last_id` | 159 | 0.1 | 0.1 | 1.00 | under 10 |
| `keyshare_epoch` | 93 | 0.1 | 4.1 | **41.00** | under 10 |
| `keyshare_device_id` | 56 | 0.1 | 4.1 | **41.00** | under 10 |
| **all of them, as often as the tests make them** | | | | **0.45** | |

**Over 1.00:**

- `deviceId`, `epoch`: 4,100 instructions against 100. Nearly all of it is the wipe of the stack after a call that touches a key share. Leaving it out is a question of secrets, so for the library's session and the owner, not done here.
- `packSummary`, left out of this list until 30 December: 242,700 against 17,600, nearly all of it once in a process (`../production/watch-wear.md`). No message to or from a watch has it.
- `splitQr` and `newPqIdentitySeed` (once in a watch's life): about 1,500 and 1,000 more, the way through the layer in C and its wipes.
- `vaultPublicKey` is even (1.02).
- `cosignerFirstId`, `cosignerLastId` are at 16 in the library with every call: the watch's now remembers the two constants (`wear/same.c`) and is even.
- By decision 54 those four rows are **not done**. Beside one unlock (7.2 million) they are not to be seen.

The first call in a thread costs about 0.5 million once, for Blood's runtime.

## Size

| | Rust | Blood |
|---|--:|--:|
| `libvulti_ffi.so`, arm64-v8a, stripped | 7,211,384 | **1,513,200** |
| the same, deflated | 3,096,847 | **770,126** |
| the app for one arm64 watch, signed APK | 10,040,798 | **4,343,262** |
| its parts, deflated | 4,495,068 | **2,168,351** |

The Rust library is the released one with all 337 calls; Blood with all of them is 4,959,728. The app: `wear/app.sh` puts the library into the released APK, nothing else in it changes.

## Again on the fork's 0.0.25 (2026-12-28)

The fork at `f81cf33e`, its compiler `901550667b71c4a2` as on `../fork/fork-0.0.25.md`, through clang as before; the library of main 5597cc9. **Its first run on arm64, all under qemu as above. Nothing differs from the Rust, and no call got slower than on 0.0.23.**

| | Result |
|---|---|
| The library's cases, two seeds, made anew | 503,836, 0 wrong, 0 traps |
| Rust phone, Blood watch | 60 rounds, 3,360 checks, 0 wrong |
| The recorded calls | with every call 2,663, 0 wrong; the watch's library 1,107 of its 22, 0 wrong |
| Instructions over the app's tests, beside the Rust | 0.45, as before; `cosignUnlock` 0.35 |
| Over 1.00 still | `deviceId`, `epoch` (3,600 against 100), `splitQr` 1.25, `newPqIdentitySeed` 1.31; `vaultPublicKey` now 0.95 |
| Size, stripped | the watch's library 1,501,976, with every call 4,899,256 |

Compiler and library changed together, so what is smaller or faster is not laid to either. The broken cores and Wear OS 4 were not run again. The numbers in the rest of this page are 0.0.23's.

## Not run, not checked

- **Any watch.** So no time, no battery, no Bluetooth, no StrongBox, no wrist sensor; no joining and no unlock in the app itself.
- armeabi-v7a on Blood, at all. No machine code was read for constant time, on either ABI, in this work.
- The search for secrets left in memory, for the arm64 build or for this layer in C as the watch has it.
- The fork's own end-to-end tests: stopped here after 42 minutes at 10 GB of memory. The compiler was built by its script; its hash is not compared with another machine's.

## Tools fetched (decision 59)

| | Source | SHA-256 |
|---|---|---|
| Blood 0.0.23, the seed | upstream's release on GitHub | `22bc7b4896607dfc0d69dab91db54416b94367b81646e77d12054f682866ec9a`, as in its SHA256SUMS |
| NDK 29.0.14206865, emulator 37.3.10, and Google's Wear OS images (Android 13, revision 4) | Google's SDK manager | `system.img` arm64-v8a `58ecdcd5c8e22a1bf16264142b4c1b3f5cd6262bb65a96693eb59d0231e3b4c5`, x86_64 `cd6a71913a1419f42b3c0c1c96ae551dea172bcb212d78ec36c69d721fd5e878`. Tried and of no use: Wear OS 3 arm64-v8a (64 bits only) and x86 (its 32-bit ARM linker is made for a translator) |
| Android 13's generic system image, arm64 with 32-bit ARM | `dl.google.com/developers/android/tm/images/gsi/aosp_arm64-exp-TQ3A.230805.001.A3-10454027-66e107ed.zip` | `66e107edaf84b74ba1572be9a4216bf7ae45b3b7f0b516ba2b7aa365ba763905`, as on Google's page |
| qemu-user 8.2.2 | Ubuntu's package `1:8.2.2+ds-0ubuntu1.20` | by apt |
| the same with plugins, built here | Ubuntu's source of that package (qemu.org is refused here) | `5e692dd20950a819ff6550cd3974e00319a93f47c0a15f808c58df1a9e4d2478`, as in its .dsc |
| `qemu-plugin.h` of v8.2.2 | QEMU's repository on GitHub | `c53a2af163e80e3f4bc6c60dbdfc84003db329d757e37cd8a16a77e1d82606ff` |
| meson 1.2.3, for that build | PyPI | `17d9124ffad38f5bbb6b198a8de5ecc55ebcd164d35a1d9dae06b8de0605a252` |
| cargo-ndk 4.1.2; Gradle 9.9.2 and what the app's build files name | crates.io; gradle.org, Google's and Maven's repositories | locked or pinned there |

None of it goes into the app.

## Again

`$W` a work folder, `$V` the app at 3f6bfc16 with `scripts/build-android.sh` run and `cargo build --release -p vulti-ffi`, the fork's `env.sh` and `ANDROID_NDK_HOME` set, `R64` a folder with Android's `system/bin/linker64` and `system/lib64` out of the image (`android-blood/super.py`, `debugfs`).

```sh
mac/blood-ffi/build.sh --with android/core --target android-arm64 -o $W/core; mac/blood-ffi/build.sh --with android/core -o $W/core-host
wear/lib.sh $V $W/core $W/watch.so arm64-v8a wear/calls.txt; wear/lib.sh $V $W/core $W/full.so arm64-v8a; wear/lib.sh $V $W/core-host $W/host.so host
checks/wear/reach.sh $V $W/reach                                                     # the 22 calls
checks/wear/arm.sh arm64-v8a $W/core $W/a64
qemu-aarch64 -L $R64 $W/a64/test < CASES; qemu-aarch64 -E LD_LIBRARY_PATH=$W/a64 -L $R64 $W/a64/watch-talk talk 60 kinds
checks/wear/engine.sh $V $W/engine $W/host.so                                       # 151 checks
android/checks/build-twin.sh $V $W/twin
LD_PRELOAD=$W/twin/random.so TWIN_RUST=$V/target/release/libvulti_ffi.so TWIN_BLOOD=$W/host.so TWIN_OUT=$W/twin.txt TWIN_RECORD=$W/cosign.rec \
    checks/wear/engine.sh $V $W/engine $W/twin/libvulti_ffi.so
checks/wear/play.sh build arm64-v8a $W/play $V
QEMU="qemu-aarch64 -plugin $W/count.so -L $R64" COUNT=$W/clock64.so COUNT_FILE=$W/n ONLY=wear/calls.txt checks/wear/play.sh run arm64-v8a $W/play $W/full.so $W/cosign.rec
QEMU="qemu-aarch64 -L $R64" checks/wear/broken.sh arm64-v8a android-arm64 $W/broken CASES_FOLDER
```
