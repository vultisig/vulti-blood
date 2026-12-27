# The Apple Watch app on the Blood core: the plan

2026-12-27, for decisions 54 and 58. An experiment: nothing ships, no cryptographer has read the ports. The app is `vultisig/vulti` 3f6bfc16. **The app is built and starts in the Mac's watch simulator, with a speed run (`../handoff/ios/watch-1.md`, the Mac agent's); no joining or unlock there, and no real watch.** On Linux the app's own engine runs on the Blood core: `linux.md`.

**In short:** the watch keeps no vault. It makes 23 different calls into the core, and `mac/blood-ffi` has every one. So the wrapper is the Mac's, `mac/swift/DropIn/vulti_ffi.swift`, unchanged; no Swift screen or engine file changes but for the experiment's own names. The older watches wait for the compiler's `arm64_32`.

## What the app is

One screen (359 lines of SwiftUI and state in `apple/Watch`) over the engine in `apple/Shared/Core/CosignWatch.swift` and `Cosigner.swift`. The watch is a co-signer for its iPhone's vault. It holds one key share (id 6 to 15) that opens nothing alone. It

- joins when the phone offers it and a person says yes;
- helps the phone unlock, and sends its piece of a one-time code, only with the app in front and the phone within 3 m (UWB, else Bluetooth);
- takes new parts after a key change with nothing asked;
- stops when a person says so: the share is deleted and the phone told.

**It talks to its phone alone, over WatchConnectivity** (`sendMessageData`, up to 60,000 bytes a message). Inside runs the ordinary paired session, sealed and pinned. No network of its own, no tailcat, no iroh.

## The calls

`checks/watch/calls.py <vulti> --list` reads them from the 14 Swift files that `project.yml` gives the target.

| Call | Library's functions (`vb_mac_`) | When |
|---|---|---|
| `splitQr`, `readOffer` | `split_qr`, `read_offer` | each offer of the phone |
| `SessionResponder.init` | `session_responder_new_begin`, `_sign`, `_end` | each session; the identity key signs between the steps |
| `SessionResponder.response`, `complete` | the same names | each session |
| `SecureSession.seal`, `open`, `peerIdentity` | the same names | each message |
| `cosignerFirstId`, `cosignerLastId` | the same names | joining |
| `openEnrollPart` | `open_enroll_part_begin`, `_finish` | joining, after a key change; the part key answers between |
| `enrollCosigner` | `enroll_cosigner` | the same |
| `KeyShare.fromBytes`, `toBytes` | `key_share_from_bytes`, `key_share_to_bytes` | each read and write of the keychain |
| `KeyShare.deviceId`, `epoch`, `vaultPublicKey` | `key_share_device_id`, `_epoch`, `_vault_public_key` | the same |
| **`cosignUnlock`** | `cosign_unlock` | **each unlock of the phone** |
| `newPqIdentitySeed` | `new_pq_identity_seed` | the first launch |
| `packSummary`, `packDelta`, `unpackSync` | `pack_summary`, `pack_delta`, `unpack_sync` | in the channel's code; no message to or from a watch has them |
| `ownIdentity` | `own_identity` | compiled in, called by nothing on the watch |

Also `object_end`, which the wrapper calls when an object goes, and `interface_version` once. The Swift names 30 types, 21 of them only to keep them out of logs (`Redacted`). **Missing from the Mac library: nothing.**

## What is stored, and how it is wiped

Keychain, service `org.vulti.app.watch`, only while the watch has a passcode, readable only unlocked, never synced:

| Item | What |
|---|---|
| `identity.enclave` or `identity.software`, `identity.pq` | the watch's own identity: a Secure Enclave key (or a software one) and the 32-byte ML-DSA seed |
| `cosigner.<hash of the vault's key>` | JSON: the share, the part key (P-256), the owners' pins and names, the vault's unlock challenges, the code pieces |
| `cosigner.index` | which vaults |

`UserDefaults` has the phones' names. No password, no whole one-time code, no vault.

- **In the core:** a share and a session are the library's objects. They are wiped when the last reference goes (`object_end`), the output buffer after each call, the stack after a call that had a secret. This was searched for on Linux by the Mac work (`mac/blood-ffi/residue*`), not on a watch.
- **In Swift:** `CosignerState` is read anew from the keychain for each ask and let go after it. Its `Data` and `String` are not overwritten, today or with this change (decision 43, point 3).
- The app has no lock of its own: the wrist and the passcode are the lock. In the background it closes its session.

## What the target links

| Links | |
|---|---|
| `libvulti_blood.a` for the watch, in an xcframework with `vb_mac.h` as the module `vulti_ffiFFI` | in the place of `VultiFFI.xcframework` |
| `vulti_ffi.swift`, the drop-in | in the place of UniFFI's |
| the system's: SwiftUI, WatchKit, WatchConnectivity, NearbyInteraction, CoreBluetooth, CryptoKit, Security, LocalAuthentication, Network | as today |

**Not needed:** the Rust library, tailcat, `CVultiNet` (iroh), `SystemConfiguration`, Blood's toolkit, Metal. `Connection.swift` names `Network` for a TCP stream that the watch never opens.

## Size

- **Copied whole into today's app:** the words of ten languages 1,277,839 bytes, `core.json` 3,319, the icon's picture 135,665 before Xcode makes its sizes.
- **The program, simulator, the Mac agent's figures:** Blood 9,921,760 bytes, 7,384,704 stripped; the Rust 11,255,488 and 8,640,544. All 331 functions stay in, because Swift keeps each `public` declaration of the wrapper. A trial without the word `public`: 3,124,432 and 2,147,280, built and not run. The Mac agent is on it.
- **Blood's part, on Linux x86-64**, a shared library, stripped, own back end of 0.0.22: with the watch's calls 3,431,080 bytes; with all 331 functions 5,794,344; with one call that does nothing **3,210,728**. So the linker keeps too much. The jump tables of all functions lie in one `.rodata` section, and that section holds each function it names. By following the references without it, the watch's calls reach about 2.2 MB of the library before stripping, 0.6 MB of that a table for crash reports. On the Mac this is not the cause (above). On Android it is ELF, as here.

## The two kinds of watch

| | arm64 (Series 9, Ultra 2, SE 3 on) and the simulator | **arm64_32 (Series 6 to 8, SE 2, first Ultra: the owner's)** |
|---|---|---|
| Compiler | upstream has both; simulator from watchOS 10.4, watch from 26.0, where [Apple's arm64 watches begin](https://developer.apple.com/videos/play/wwdc2025/334/). The simulator's was built and run with the fork's 0.0.23; the device's was compiled to objects with 0.0.25 (the fork session's word), not linked, not run | **refused; the fork has to add it** |
| Header | reads without a warning (clang 18) | the same, `size_t` 32 bits |
| Wrapper | as on the Mac | Swift's `Int` has 32 bits: two points below |

For arm64_32:

1. **A length arrives in half a register.** The header says `size_t`, 32 bits there. The caller leaves the other half as it was (seen in clang's code for a call of `split_qr`: no zeroes are written). An export that reads 64 bits would be wrong only now and then. The fork session has this, with a test to go with it.
2. `Int(try u32())` in the wrapper's reader stops the app for a length over 2,147,483,647. The library never writes one. `Int(exactly:)` is the clean form: for the owner of `bindgen/`, not urgent.

The buffers fit: the largest is 2^30.

The released app runs from watchOS 10.0. The simulator's build needs 10.4; the older watches' slice can keep 10.0.

## What is written

| | |
|---|---|
| `watch/drop-in.sh`, `watch/project.py` | on a Mac: the library for the watch, its xcframework, and a checkout whose WATCH target alone has them, under `org.vulti.blood*`. **The iPhone app beside it keeps the Rust core**, so a run is also a test of one core against the other |
| `watch/Speed.swift`, `watch/speed.sh`, `watch/speed-table.py` | each call timed by the app's own names, on both cores, in the simulator |
| `checks/watch/calls.py` | the list above, and that the drop-in has all of it |
| `checks/watch/talk` | on Linux: phone and second device on `vulti-ffi`, the watch on Blood: joining, a key change, unlocks, and what must be refused |
| `checks/watch/swift.sh`, `linux/` | on Linux: the app's nine engine files as they are, over the drop-in, with a phone on UniFFI's Swift and the Rust; and `Speed.swift` on both cores |
| `checks/watch/run.sh` | the calls, the cases, `talk` and the broken copies. Results of all: `linux.md` |

## The order

1. Linux: the checks. **Done** (`linux.md`).
2. **Entry A**, the simulator: build, size and speed done; the engine, the pictures and a paired iPhone simulator are open.
3. The fork's `arm64_32`; then **entry B**, the owner's watch. It is not paired with that Mac's Xcode yet (`../handoff/ios/setup.md`).
4. **Wear OS** later: its screens are Kotlin and its library is `armeabi-v7a`. The parked layer (`../android/bindings.md`) has the names it needs. Nothing is built.

The entries' text: `mac-entries.md`.

## For the owner

- Pair the older watch with Xcode on the Mac: iPhone connected and trusted, the watch near and unlocked, Developer Mode on in the watch's Settings.
