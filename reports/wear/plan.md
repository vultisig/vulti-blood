# The Wear OS app on the Blood core: the plan

2026-12-27, for decisions 54, 58 and 65. An experiment: nothing ships, no cryptographer has read the ports. App: `vultisig/vulti` 3f6bfc16, `android/watch`. **No watch has run any of it.** Results: `linux.md`. For a real watch: `watch-entry.md`.

**In short:** the watch keeps no vault. Its Kotlin, screens included, stays byte for byte. Only `libvulti_ffi.so` is exchanged, for one with UniFFI's 773 symbols over the Blood core (`android/bindings`, made for the phone). arm64-v8a needs nothing new in the compiler. **armeabi-v7a waits for a target in our fork** (`vulti/android-armv7`, begun after 0.0.25 is whole; `../fork/armv7.md`).

## What the app is

One screen (`WatchActivity`, `WatchModel`) over the phone app's own engine files (`CosignWatch`, `Cosigner`, `WatchLink`, `Link`, `Wire`), compiled in place. The Apple Watch's twin (`../watch/plan.md`): it holds one key share, id 6 to 15, that opens nothing alone. It

- joins when the phone offers it and a person says yes;
- helps the phone unlock, and sends its piece of a one-time code. Only in front, on the wrist (the off-body sensor), unlocked, with a screen lock set, and near;
- takes new parts after a key change with nothing asked;
- stops when a person says so: the share is deleted and the phone told.

## How it talks to its phone

**Not the Wearable Data Layer: no Google Play services at all.** A Bluetooth RFCOMM socket to the paired phone (`BluetoothLink`), the watch listening while its app is in front. `WatchLink` makes byte streams of its messages, and in them runs the ordinary paired session, sealed and pinned. Nearness is Bluetooth LE: the phone advertises a one-time token, the watch measures its strength. No network: the build leaves out tailcat and iroh.

## What it stores

| Where | What | Sealed by |
|---|---|---|
| `noBackupFilesDir/cosigner/cosigner.<hash>` | JSON: the share, the part key (P-256), the owners' pins and names, the unlock challenges, the code pieces | an AES-256-GCM key of the Keystore that works only while the watch is unlocked, bound to the file's name |
| Keystore `vulti-identity` | the P-256 identity key | StrongBox, else the TEE |
| `noBackupFilesDir/vulti/identity-pq.bin` | the 32-byte ML-DSA seed | an AES-256-GCM key of the Keystore |
| `SharedPreferences` `phones` | the phones' names | nothing |

All of that is Kotlin and Android. **The core sees bytes and gives bytes, so nothing stored changes**; the share's bytes are checked to be the Rust's.

## The calls

The app's own Kotlin compiles the whole phone engine in; R8 then throws out what the watch cannot reach. `checks/wear/reach.sh` builds the app with the one rule changed that keeps all the bindings, and reads what R8 left: **22 calls of 337** (`wear/calls.txt`).

| Call | When |
|---|---|
| `splitQr`, `readOffer` | each offer of the phone |
| `SessionResponder()`, `.response`, `.complete` | each session; the app's identity key (`publicKey`, `sign`, `pqSeed`) is called back |
| `SecureSession.seal`, `.open`, `.peerIdentity` | each message |
| `cosignerFirstId`, `cosignerLastId` | joining |
| `openEnrollPart` (the part key's `ecdh` is called back), `enrollCosigner` | joining, after a key change |
| `KeyShare.fromBytes`, `.toBytes`, `.deviceId`, `.epoch`, `.vaultPublicKey` | each read and write of what is stored |
| **`cosignUnlock`** | **each unlock of the phone** |
| `newPqIdentitySeed` | the first launch |
| `packSummary`, `packDelta`, `unpackSync` | in the channel's code; no message to or from a watch has them |

The Apple Watch's 23 without `ownIdentity`, which R8 leaves out here. The Blood core has all 22.

JNA looks up all 773 symbols when the app starts, so all stay exported. `wear/lib.sh` puts the 22 over Blood and gives the other 315 calls an answer of a line each: an `InternalException` that names the call. The linker then leaves out what only they need.

## The two ABIs

`build.gradle.kts` has `arm64-v8a` and `armeabi-v7a`, minSdk 33 (Wear OS 4), and says "Many watches run 32-bit apps only". The build stops when either library is missing.

- **What decides is the watch's Android, not its processor:** a watch with a 64-bit processor and a 32-bit Wear OS takes `armeabi-v7a` alone. Google says that "many" watches are such.
- Since 15 September 2026 Google Play wants a 64-bit library beside the 32-bit one in every new upload, and still delivers to 32-bit watches ([Android's blog](https://android-developers.googleblog.com/2026/04/get-your-wear-os-apps-ready-for-64-bit-requirement.html)). So both are needed.
- **I found no maker's or Google's list of which model is which**, and give none. On a watch: `adb shell getprop ro.product.cpu.abilist`.
- Google's arm64 emulator images of Wear OS 3 and 4 are 64-bit only (`ro.product.cpu.abilist32` is empty; read).

## Size today

The released app, built here with its own Gradle files, unsigned: APK 15,436,495 bytes, bundle 15,911,143. By part (`checks/wear/parts.py`; "deflated" is near what a download costs, and a watch gets one ABI):

| Part | In the APK | Deflated |
|---|--:|--:|
| **`arm64-v8a/libvulti_ffi.so`, the Rust core** | **7,211,384** | **3,096,847** |
| **`armeabi-v7a/libvulti_ffi.so`, the Rust core** | **5,249,064** | **2,891,699** |
| the program (dex) | 2,106,216 | 921,414 |
| words of the languages | 353,646 | 352,719 |
| JNA, arm64-v8a / armeabi-v7a | 165,992 / 116,344 | 40,044 / 42,002 |
| resources, profiles, a graphics library, other | 155,650 | 78,483 |

**With Blood, arm64-v8a: 1,513,200 bytes, deflated 770,126** (79 % and 75 % less than the Rust). With all 337 calls it is 4,959,728 bytes. Not quite like for like: the Rust library is the one released, with every call in it.

## What is run, and where

| | arm64-v8a | armeabi-v7a |
|---|---|---|
| Android's own linker and C library | Android 13, out of Google's Wear OS 4 image | Android 13, out of Google's generic system image, which has both widths |
| run by | qemu-user | qemu-user, processor `max` for that C library, which is built for ARMv8; `cortex-a7` for a static program, so that no newer instruction hides. Once with `uname` saying `armv7l`, once `aarch64`, as the fork session asks |
| the Rust library, loaded so | loads, one call answers | loads, one call answers |
| the Blood core | **passes** (`linux.md`) | after the fork |

Tools and their hashes: `linux.md`.

## The order

**1 to 3 are done for arm64-v8a**, 5 as far as it goes without a watch.

1. The released app, built and measured; the calls it reaches, by R8's own account.
2. arm64-v8a: the library; the released engine's co-signer and watch tests on it (Linux); the watch's calls against the Rust, both on arm64 under qemu; broken copies; a watch and a phone across the two cores.
3. The app itself with the Blood library, on Google's emulator of Wear OS 4.
4. armeabi-v7a, when the fork has the target: the same, and then
   - **lengths at the C boundary**: `size_t` is 32 bits there. The Apple Watch's fault (a length in half of a 64-bit register) cannot come in that form, since ARMv7 has no such register; what can is an export that expects 64 bits and takes the next argument for its upper half, which goes wrong at every call and not now and then;
   - **constant time**: the machine code read again for the watch's secret paths. 64-bit arithmetic is made of pairs of 32 there, 64-bit division is a library call whose time depends on its numbers.
5. Speed and size for each ABI against the Rust for the same ABI, and an entry for the owner with what a real watch has to run.

**Speed cannot be measured here.** Times under qemu say nothing about a watch. Instructions counted there are a hint, and will be called that.

## Where it stands, 28 December

**arm64-v8a:** whole as far as it goes without a watch, on the fork's 0.0.25 (`linux.md`). **armeabi-v7a:** nothing of Blood is built.

To go on:

1. **armeabi-v7a**, when the fork session names a commit of `vulti/android-armv7` (after iOS, android-arm64, Windows and the watch simulator). `wear/lib.sh`, `checks/wear/arm.sh`, `play.sh` and `broken.sh` take that ABI already; with Blood they were never run for it. The Rust's figures for it are in `linux.md`.
2. **Four calls over the Rust:** `deviceId` and `epoch` (may they go without the stack's wipe? asked of the coordinating session), `splitQr`, `newPqIdentitySeed`.
3. **A real watch:** `watch-entry.md`.
4. **Not begun:** the machine code read for constant time, and the search for secrets left in memory, for the watch's library on either ABI.
5. The last 4 of the engine's 151 checks on the emulated Wear OS 4, where both cores stop at the same check, cause not found.

The work folder (`/opt/wear`: images, recorded calls, builds) is on this session's machine alone and may be gone; `linux.md` has the sources, hashes and most of the commands to make it again.

## Standalone Blood presentation on patched 0.0.25

The paired experiment and the [Blood Wear preview](../../watch/wear-preview/README.md)
are separate programs. The steps in `wear/app.sh` replace native libraries in
an existing package, leaving the Activity, Kotlin screens and resources
in that package. The port tree has the library scripts and checks. It
does not include source for the paired `WatchActivity` or `WatchModel`.
None of the library scripts installs the standalone Blood renderer.

At `d5683803` the unexported preview Activity accepts a bounded record
of public title, secondary text, screen and presentation revision. The
[shared Blood view](../../watch/view/README.md) draws all five screens.
The Activity retires its view when focus is lost or it pauses. A missing
or oversized replacement clears the question and shows Ready. The
standalone renderer consumes and discards each synthetic choice.
It returns no decision to a phone.

On Linux with Android toolkit `8b779f47`, the 11 headless Blood fixtures
and 27 JVM lifecycle checks passed. The Blood entry, event, reader and
frame routes passed type checking. SDK 36 produced 102,648 bytes of
unsigned DEX and 931 bytes of linked manifest and resources. These
component checks exclude the native library and did not exercise a
paired watch.

A paired build still needs a host integration point that supplies only
the localized display state, retires the view when it becomes stale and
keeps decisions with the existing host. The standalone Activity does
not replace that host. Physical watches still need visual, accessibility,
lifecycle and input checks. The ABI and performance work described above
is separate from the rendering tests.

**30 December:** measured against the released 26.9 and with the Blood screens reviewed: `../production/watch-wear.md`. `wear/lib.sh` takes `APP=<checkout of v26.9>`.
