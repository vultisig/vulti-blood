# Android bindings for the Blood core: the plan

2026-12-27, decision 53. A PLAN: nothing below is built unless it says so. An experiment; nothing ships, no cryptographer has read the ports. App: vultisig/vulti `3f6bfc16`, which is not changed.

**The app's own generated file, `vulti_ffi.kt`, stays byte for byte.** What changes is the library it loads: a `libvulti_ffi.so` with UniFFI's 773 symbols, their calling convention and their byte format, answered by the Blood core. Swap the file, and the app's Kotlin, its tests and the desktop's run on Blood without being told.

## Why so, and not new Kotlin

| | The same Kotlin, UniFFI's symbols in C (**this**) | New Kotlin over JNI |
|---|---|---|
| "Name for name, type for type" | by construction: it is the same file | 24,536 lines to write again and to prove equal |
| The app's suites against both cores | one file swapped | two builds |
| Cost of a call | JNA's, the same as today; then one conversion in C, instead of UniFFI's in Rust | less for small calls |
| Wipes | the C side wipes every buffer it is handed; the Kotlin is UniFFI's, which wipes nothing | ours to write, but `String` and `ByteArray` stay the JVM's either way |

JNA stays because the app uses it today; it is 0.17 MB. If a call turns out slower than the Rust's because of JNA, the Rust pays the same. A JNI way under the same Kotlin is kept as a second step if the measurements ask for it, not before.

## The interface (counted from `vulti_ffi.kt`)

| | |
|---|---:|
| Calls: functions 190, constructors 28, methods 119 | 337 |
| Objects, of which 2 are made by the app and called back | 22 |
| Callbacks: `ecdh`; `publicKey`, `sign`, `pqSeed` | 4 |
| Records 73, plain enums 6, enums with fields 6, errors 2 | 87 types |
| Other symbols: checksums 337, copy and free 44, callback tables 2, runtime 53 (48 of them for `async`, which the app has none of) | 436 |

## What will be generated, and what by hand

`android/bindings/generate.py` reads `vulti_ffi.kt` and `mac/blood-ffi/schema/*.toml`, and stops at any difference in a name, an order or a type that is not on its short list:

1. a table for each type: its fields in UniFFI's order and in Blood's;
2. one C function for each call: what comes in is written over from UniFFI's bytes (big-endian) to Blood's (little-endian), the call made, the answer written back;
3. the 337 checksums and the contract's number, taken from the Kotlin itself. They then say only "the same file", so the generator's own comparison is what guards the types.

By hand, in C: the converter that walks the tables; buffers; objects (a count, a lock, Blood's number); calling the two Kotlin objects; and about 25 calls that are not one to one, the ones `mac/swift/App/Core.swift` has by hand for the Mac (the device's key asked between `begin` and `finish`; health sent without notes).

A trap in Blood becomes what a Rust panic is today: `InternalException`. Objects lent to the call are lost then.

## The calls the core lacks

**Corrected:** the size report said 10, counted by name. Looked at one by one, the app itself calls **7**; `QuickStore.count` and `QuickStore.put` are called by nobody, `Vault.create` only by test programs. But JNA looks up every symbol when the library loads, and the suites call more of them, so all **24** that are not there will be written.

| | Calls | The logic |
|---|---|---|
| the app | `code_from_link`, `passkey_client_data_json`, `quick_find_in_entries`, `site_from_text`, `site_query`, `site_typed_host` | ported, an export is missing |
| the app | `QuickKeyMemo.copy` | a copy of the object |
| desktop app or suites | `Vault.create`, `UnlockedVault.open_entry`, `SecureSession.confirmation_code`, `password_bits`, `edit_fields`, `activity_box_cells`, `health_old_after_days` | mostly ported or a constant |
| desktop app or suites | `open_login_grant` | to be ported: opening a sealed grant and its limits. Its pieces are there |
| nobody found | `QuickStore.count`, `.put`, `.add_decoys`, `SecureSession.purpose`, `base64url`, `default_vault_name`, `passkey_aaguid`, `unrecorded_devices` | small |
| nobody found | `roster_fingerprint` | to be ported. Has a hash in it: exactly the Rust's, with the hash that is there |

They are written in `android/core/` and built in with `build.sh --with`, so `mac/blood-ffi` is not touched; the patch for it goes to its session and D's gate.

## Proof

| | |
|---|---|
| 1. Suites on Linux x86-64, by swapping the library (Rust, then Blood): the engine test, Android's unit tests, the desktop's, the smoke test | counts side by side |
| 2. Generated cases through `vulti_ffi.kt` for every call, against the Rust, with the same random bytes | 0 wrong wanted |
| 3. What the Rust answered, recorded at the C boundary, played to the arm64 library on Android 12's own linker and libc under qemu | the same bytes wanted |
| 4. Loading through JNA inside Android's own runtime (ART from the same image, arm64, under qemu) | **may not work**; will be said |
| 5. Broken copies of the converter and of the hand-written calls | each must be caught |
| 6. `freed.c`, the probe that looks into every freed block, on the C layer | 0 wanted |
| 7. The system calls the library makes, against the filter Android 12 puts on apps | read from the image |

Then size again with the layer in, times of the 20 most used calls through Kotlin, and Blood's tailcat, which already has all 17 functions `Tailcat.kt` binds.

## What cannot be proven without a phone

Speed on arm64 (qemu's times say nothing; x86-64 will be measured); the phone's keystore and its prompts (stood in for by software keys, as the suites do); the app's screens; changing networks; memory pressure. The JVM keeps every `String` and `ByteArray` it was given until it collects them, and may have moved copies: with today's Rust core and with this one.

## The compiler

By the owner's word today the fork session was told what Blood lacks for Android: **x86_64** (the phone app's second slice, and every ordinary emulator) and **32-bit ARM** (the watch; a new architecture for Blood, so its cost first). arm64 lacks nothing found so far. Nothing here waits for them: the proof on x86-64 runs on Linux.
