# The watch's core calls and its own Swift, on Linux

2026-12-27, Linux x86-64, Blood 0.0.22, the library of main 927c6ef. An experiment: nothing ships, no cryptographer has read the ports. **Nothing here ran on a watch, a simulator or a Mac.** The plan: `plan.md`.

**The watch app's nine engine files, unchanged, run on the Blood core and help a phone on the Rust core: 20 rounds, 540 checks, 0 wrong.** Through the app's own Swift, 13 of 16 timed rows are faster than on the Rust; the answer to an unlock takes 0.29 of its time.

## What ran

| | Result |
|---|---|
| `calls.py`: each call the watch's Swift makes is in the drop-in | 23 calls in 34 places, 30 types, 0 missing; 3 of 3 broken drop-ins caught |
| The library's cases for the watch's functions (parts cosign, pairing, key, log), two seeds, answers from `vulti-ffi` | 502,857 cases on each of two back ends, **0 wrong, 0 traps**; the watch's functions by name are in the output |
| `talk`: joining, a key change, unlocks and refusals over the C interface, phone and second device on `vulti-ffi` | 60 rounds, 3,360 checks of 30 kinds, 0 wrong, on both back ends; the same with the Rust in the watch's place |
| `swift.sh`: the app's Swift over the drop-in, phone on UniFFI's Swift and the Rust library | 540 checks, 0 wrong |
| Broken copies of the watch's functions | **36 of 36 caught** by the cases; `talk` alone sees 19 of them |
| Broken cores under the Swift | 3 of 3 caught, two rounds each: `session_responder_response` 2 of 6 checks wrong, `secure_session_peer_identity` 4 of 22, `key_share_to_bytes` 4 of 22 (a round stops early) |

What the Swift run goes through: the identity made and read again; the offer, the question, the parts opened, the share kept; a stranger's offer unanswered; an unlock that opens the Rust's vault; refusals (another vault's challenge, another epoch, too far, not in front); a code's piece; new parts after a key change; a repeated epoch refused; stopping. Both forms of the channel's frames were used.

Stand-ins, not the app's: `os`, `Security` (no keychain: the app's own memory store), `Network` (never used), the radios, the link, and swift-crypto for CryptoKit, with no Secure Enclave. Not run at all: SwiftUI, `WatchModel`, `SystemLink`, `DeviceRadio`.

## Speed

Microseconds, one cloud machine with nothing else running, own back end, the median of three runs' medians. `watch/Speed.swift`: the same file over UniFFI's Swift and over the drop-in.

| Call | Rust, µs | Blood, µs | Blood / Rust |
|---|--:|--:|--:|
| cosignerFirstId and cosignerLastId | 0.02 | 0.09 | 4.50 |
| splitQr, with a vault's name | 2.59 | 0.60 | 0.23 |
| readOffer | 56.80 | 26.86 | 0.47 |
| SessionResponder.init, pinned, and response | 2149.71 | 732.95 | 0.34 |
| a whole session, both ends | 5149.58 | 2409.63 | 0.47 |
| openEnrollPart | 146.53 | 106.41 | 0.73 |
| enrollCosigner | 2751.50 | 852.14 | 0.31 |
| KeyShare.fromBytes | 11.89 | 7.81 | 0.66 |
| KeyShare.toBytes | 10.70 | 4.24 | 0.40 |
| KeyShare.deviceId, epoch, vaultPublicKey | 1.29 | 21.31 | 16.52 |
| cosignUnlock | 2425.21 | 700.41 | 0.29 |
| SecureSession.seal, 300 bytes | 4.37 | 2.74 | 0.63 |
| SecureSession.open, 300 bytes, with the phone's seal | 9.02 | 5.52 | 0.61 |
| SecureSession.seal, 60000 bytes | 297.78 | 38.07 | 0.13 |
| SecureSession.open, 60000 bytes, with the phone's seal | 581.50 | 77.00 | 0.13 |
| newPqIdentitySeed | 1.29 | 2.04 | 1.58 |

**Over 1.00, three rows:**

- **The share's id, epoch and vault key: 21 µs, the app asks at each reading of the keychain.** The library makes the short form of the vault's key and reads that again, which costs a square root. `long-point.patch` writes the long form from the coordinates it has: **1.8 µs, 1.4 of the Rust's**. It also leaves out the stack's wipe after this one call, which handles a public key only, as the calls for the id and the epoch do. Cases of cosign and key, two seeds, own back end: 335,066, 0 wrong. **It touches `mac/blood-ffi`: for that library's session.**
  **Since 30 December** the watch's copy of the wrapper keeps the three after the first reading (`watch/kept-facts.py`, from the Wear OS session's
  finding; all are public and fixed once a share is made): 0.06 µs against the Rust's 0.93 and 1.38 without it, medians of seven runs by turns. The first reading
  costs what it did; `fromBytes` is 7.93 against 7.84, within the runs' spread. The engine over it: 20 rounds, 860 checks, 0 wrong; with one epoch kept for
  all shares, every round fails. One difference: a share lost to a trap still tells a fact read before, as the released app's does. Not run on a Mac or a watch.
- `newPqIdentitySeed`, once in a watch's life: 0.8 µs more, less than the wipe of 96 KiB of stack after it.
- The two constants: 0.07 µs.

`talk speed` times the C interface alone. There a message of 300 bytes is 1.15 to 1.27 of the Rust's time, for the same wipe (about 2 µs); through Swift the Rust's way costs more, and Blood is at 0.6.

## After the Mac's lists (`../handoff/ios/watch-2.md`, `watch-3.md`)

- **`from_bytes` says -3: a limit, no leak.** The library holds 65,535 objects at once (`mac/blood-ffi/held.blood`, whose comment says 65,536). `watch-talk held 200000`, both back ends: 200,000 shares made and ended and 200,000 refused lose no place; the 65,536th held at once is told -3, the others still answer, one ended lets one in. A watch holds one share for each vault. The wrapper calls -3 "malformed": a wrong word, not a wrong answer.
- **The wrapper without `public`** is in `watch/drop-in.sh` now. The engine over it on Linux: 540 checks, 0 wrong. The script itself was not run again on a Mac.
- **The three speed rows** (`fromBytes`, the 300-byte `seal` and `open`) are under 1.00 here and were over it on a busy Mac: open, for a quiet Mac.

## Tools fetched (decision 59)

| | Source | SHA-256 or commit |
|---|---|---|
| Swift 6.4.2 for Ubuntu 24.04 (the Mac's version) | `download.swift.org/swift-6.4.2-release/ubuntu2404/swift-6.4.2-RELEASE/swift-6.4.2-RELEASE-ubuntu24.04.tar.gz` | `2e9ebec040ad459dd89a6d093a02d8314939135104850fae4d5c0f174fb3ba8c`; signature good, Swift 6.x Release Signing Key 52BB 7E3D E28A 71BE 22EC 05FF EF80 A866 B47A 981F |
| swift-crypto 5.4.0 | `github.com/apple/swift-crypto` | `df01f95c89b1e93435419ed15ffd51c9d98293db` |
| swift-asn1 1.8.1, which it needs | `github.com/apple/swift-asn1` | `298eca20ac3bff311aea140d21ee221f1cc04460` |
| The crates of `mac/differential/Cargo.lock` and of the app's `Cargo.lock` | crates.io | locked there |

None of it goes into the app. `checks/watch/talk/Cargo.lock` is the first list without what `talk` does not use.

## Again

```sh
(cd mac/differential && CARGO_TARGET_DIR=$PWD/../../target/mac-cases cargo build --release --locked)
(cd <vulti> && CARGO_TARGET_DIR=<repo>/target/rust-ffi cargo build --release --locked -p vulti-ffi --lib)
checks/watch/run.sh <vulti>                                                      # about 40 minutes; STEP=calls|good|broken
checks/watch/swift.sh <vulti> target/watch-check/own target/rust-ffi/release/libvulti_ffi.a     # Swift in PATH
```
