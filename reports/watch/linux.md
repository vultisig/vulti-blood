# The watch's core calls and its own Swift, on Linux

2026-12-27, Linux x86-64, Blood 0.0.22, the library of main 927c6ef. An experiment: nothing ships, no cryptographer has read the ports. **Nothing here ran on a watch, a simulator or a Mac.** The plan: `plan.md`.

**The watch app's nine engine files, unchanged, run on the Blood core and help a phone on the Rust core: 20 rounds, 860 checks, 0 wrong.** Through the app's own Swift, all 16 timed rows are faster than on the Rust; the answer to an unlock takes 0.36 of its time.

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

**Since 31 December, main of build 4440 (`73545c3d3` merged into `vulti-wip/watch-phone`), Blood 0.0.27, the watch's compiler `826127a6`, clang's back end:
0 of the 16 calls are over the Rust.** Microseconds, one cloud machine (x86-64, 4 processors) with nothing else running, the median of three runs' medians.
`watch/Speed.swift`: the same file over UniFFI's Swift (`v26.9`) and over the drop-in. Not run on a Mac or a watch.

| Call | Rust, µs | Blood, µs | Blood / Rust |
|---|--:|--:|--:|
| cosignerFirstId and cosignerLastId | 0.004 | 0.000 | 0.00 |
| splitQr, with a vault's name | 1.586 | 0.179 | 0.11 |
| readOffer | 35.848 | 22.033 | 0.61 |
| SessionResponder.init, pinned, and response | 1322.579 | 559.272 | 0.42 |
| a whole session, both ends | 3243.667 | 1831.468 | 0.56 |
| openEnrollPart | 102.154 | 82.053 | 0.80 |
| enrollCosigner | 1587.188 | 630.838 | 0.40 |
| KeyShare.fromBytes | 7.911 | 6.571 | 0.83 |
| KeyShare.toBytes | 7.318 | 3.470 | 0.47 |
| KeyShare.deviceId, epoch, vaultPublicKey | 0.762 | 0.051 | 0.07 |
| cosignUnlock | 1426.864 | 518.757 | 0.36 |
| SecureSession.seal, 300 bytes | 3.117 | 2.301 | 0.74 |
| SecureSession.open, 300 bytes, with the phone's seal | 6.250 | 4.625 | 0.74 |
| SecureSession.seal, 60000 bytes | 236.265 | 29.987 | 0.13 |
| SecureSession.open, 60000 bytes, with the phone's seal | 463.797 | 61.193 | 0.13 |
| newPqIdentitySeed | 0.825 | 0.327 | 0.40 |

The three that were over on 0.0.22, and what brought them under:

- **The share's id, epoch and vault key** (21 µs, then 1.4): the watch's copy of the wrapper keeps them after the first reading (`watch/kept-facts.py`; all are
  public and fixed once a share is made; from the Wear OS session's finding). With one epoch kept for all shares, every round of the engine fails. One
  difference: a share lost to a trap still tells a fact read before, as the released app's does.
- **The two constants** (0.09 against 0.02): kept once for the program, by the same script. Below 0.001 µs is what this measures no finer.
- **`newPqIdentitySeed`** (2.04 against 1.29): main wipes 1 KiB of stack after it and not 96 (`mac/blood-ffi/pairing_calls.blood`, `1284ba30f`, that library's session,
  which holds the count of what is left behind). Nothing of the watch's.

The engine over the wrapper so changed, on the same library: 20 rounds, 860 checks, 0 wrong (`STEP=talk checks/watch/swift.sh`).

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
