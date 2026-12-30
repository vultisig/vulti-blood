# vulti-blood

[![Written in Blood 0.0.22](https://img.shields.io/badge/written%20in-Blood%200.0.22-dc1f3a?style=flat-square)](https://blood-lang.org)
[![License: Apache 2.0](https://img.shields.io/badge/license-Apache%202.0-blue?style=flat-square)](LICENSE)

An experiment: porting [Vulti](https://github.com/vultisig/vulti), a
password manager, to the [Blood](https://github.com/anomalyco/blood)
language. The parity harnesses compare individual ports with their reference implementations. This
repo lives beside the shipping one and never modifies it.

**Nothing here ships. Do not use it to protect real passwords.** The
cryptography is unaudited, in these ports and in Blood itself.

## Status

- **Core:** most modules of the Rust core have a Blood port under
  `blood/`, with a harness that compares the two.
- **First gate:** phases 1 to 4 did not pass on 2026-12-24. The answers
  agreed with Rust, but line counts, speed and some memory wipes fell
  short. See the [gate report](reports/gates-1-4.md).
- **Apps:** the Mac app is furthest along. iOS, Android, Linux, Windows
  and the web demo are at earlier stages. No feature is fully evidenced
  on any platform yet. The [ledger](reports/ledger.md) tracks each one.

[PHASES.md](PHASES.md) has the original plan and the gates, and
[PORTING.md](PORTING.md) says how a module is ported.

## Port verification

**Partial coverage.** We want to know whether each Blood port returns the same results and errors as its original library. The strongest results below cover individual operations. No complete cryptographic library, authenticated handshake or vault lifecycle has an end-to-end equivalence proof.

**[Remaining proof gaps](verification/README.md#remaining-security-work)** include full algorithm outputs and errors, reconstructed keys for arbitrary valid share sets, peer identity across reconnects, and vault behavior across concurrent writes, crashes and session changes. The [package inventory](verification/COVERAGE.md) lists the 64 packages without a direct function or projection check.

| Port and reference | What the Blood checker establishes | Remaining gap |
| --- | --- | --- |
| [TOTP share arithmetic](verification/cic/gf256/) · Vulti Rust | The extracted multiplication and inversion loops agree with translations of the Rust loops for all byte inputs. | Translation to Blood is trusted. [Truncation](verification/cic/truncation/) covers a selected window. [Packed multiplication](verification/cic/bulk_port/) has a Blood loop proof and a separate Lean lane comparison. Buffer traversal and formatting have execution checks. |
| [HChaCha20](verification/cic/chacha_port/) · RustCrypto 0.9.1 | For arbitrary key and nonce words, all 20 rounds and nonce splitting agree in the word model. | Blood cannot lower the production SIMD type here. The proof trusts scalar translation and word layout. AEAD has separate native tests. |
| [ML-KEM](verification/reference/) · libcrux 0.0.12 | Scalar compression and decompression implement the rounding formulas at widths 1, 4, 5, 10 and 11. | All 19,767 scalar inputs also matched compiled Rust. Polynomial multiplication and encapsulation remain open. |
| [ML-KEM wire format](verification/cic/kem_port/) · libcrux 0.0.12 | Every three-byte block yields the same two 12-bit values. Four-bit packing and unpacking agree, as does signed correction for every i16. | [Unsigned conversion](verification/cic/canon_port/) agrees on −3,328 through 3,328. Callers must meet that bound. |
| [ML-KEM key admission](verification/cic/kem_key/) · libcrux 0.0.12 | For all 384 coefficient pairs the modeled Blood scan agrees with the Rust reserialization check. Both compiled validators matched on 3,162,113 keys. | The proof assumes the loops implement the translated folds in the same byte order. It covers key format only. |
| [ML-DSA reduction](verification/cic/barrett_port/) · libcrux 0.0.12 | Barrett outputs agree across Blood’s documented domain. [Montgomery](verification/cic/mont_port/) outputs agree for every input with magnitude below 8,380,417 × 2³¹. | Blood’s old Barrett lower bound missed −6,283,009. Both compiled implementations return it at −2,143,289,344, outside the Rust annotation. The proof uses translated Rust expressions. |
| [ML-DSA](verification/cic/rounding/) · libcrux 0.0.12 | [Power2Round](verification/cic/signed/) and [Decompose](verification/cic/decompose/) agree with the translated Rust expressions on both signed limbs for every canonical input. | [UseHint](verification/cic/hint/) agrees after decomposition for both bits. Compiled UseHint matched on all 16,760,834 pairs. Signing and verification remain open. |
| [Vulti predicates and codecs](verification/reference/) · Rust | Twelve contracts use upstream results or source expressions for pairing, IDs, passkeys, code presence, liveness, backup lengths, TOTP and control characters. | Reduced records omit payloads. The [bitmap proof](verification/cic/threshold_ids/) establishes agreement with Rust’s duplicate and zero checks for arbitrary byte lists. The mapping from mutable storage to the scan remains trusted. |
| [Pairing and unlock](verification/cic/pair_port/) · Vulti Rust | 16 pairs of projections agree, including field positions, key roles, codes, counter histories and first failed partial. | Primitive outcomes are shared. Field positions do not prove byte equality. Blood caps DER output at 256 bytes. |
| [QUIC and TLS helpers](verification/reference/transport/) · bquic and Blood TLS | Of 35 contracts in four audited bundles, 14 QUIC and 14 TLS targets have byte-identical declarations across upstream, port and proof inputs. | The contracts cover specific functions, including frame admission and DER decoding. Matching declarations alone cannot establish caller behavior. |
| [QUIC number recovery](verification/cic/quic_port/) · bquic | Sender width and decoder rollover agree within the receiver interval at all four widths. [Blood proves the mask calculation](verification/cic/quic_align/). | Separate certificates rely on staging and the documented acknowledgment and expected-number bounds. |
| [QUIC wire format](verification/cic/quic_wire/) · bquic | Checked the production cursor update, reserved bits and bounded packet decoding. The scalar varint round trip covers all 62-bit values. | The decoder range contract does not prove nearest-number selection. The varint model assumes correct byte transfers. |
| [ML-DSA MakeHint](verification/cic/make_hint/) · libcrux 0.0.12 | The branchless Blood function agrees with the Rust decision for high limbs 0–15 and low limbs from −2,147,221,759 through 2,147,221,759. | The caller must meet these bounds. The native comparison covers 16,760,880 pairs. |
| [TLS wire parsing](verification/cic/tls_wire/) · Blood 0.0.23 | 13 shared TLS functions have contracts for framing, length limits, alerts and cursor behavior. | The original standard library loads are checked through the byte swap. Native tests also cover all 65,536 byte pairs. Finished authentication remains open. |
| [TLS client handshake](verification/cic/tls_state/) · Blood 0.0.23 | Six upstream function bodies match. In the message model, acceptance requires valid CertificateVerify and Finished in order. Both packages passed 84 upstream tests. | Payloads are simplified. The model takes cryptographic validity as input and assumes the dispatch loop implements its steps. |
| [Tailcat replay filter](verification/cic/tailcat_port/) · Tailscale wireguard-go | Replay decisions agree for matched authentication, age and bit observations. An accepted counter cannot be accepted twice in a modeled key history. | Ring writes still need a proof that they implement the bit model. All 524,288 compiled decisions matched. |
| [iroh relay login](verification/cic/iroh_port/) · iroh-relay 1.7.0 | After a fix, the login actions agree for all decoded tags and both response states. Over arbitrary modeled histories, the client answers at most one challenge and requires confirmation to enter Up. | The previous client could sign a second challenge. These proofs assume decoding and exclude signature and TLS exporter correctness. |
| [Handshake decisions](verification/cic/handshake/) · bquic, Blood TLS, iroh and Tailcat | Shared server dispatch cases and selected Finished, key pin and admission decisions agree under the listed assumptions. | Message payloads, signature verification, transcript construction and full peer authentication remain open. |
| [Emergency keys](verification/cic/key_port/) · Vulti Rust | Checks ID, code, picture and decoded header admission on byte slices, plus four recovery decisions. | Hex decoding, key derivation and decryption are outside the slice proofs. Recovery assumes matching primitive results. |
| [Backup restore](verification/cic/backup_port/) · Vulti Rust and Swift | For each consistent ID, projected merge agrees even when deliveries are reordered or duplicated. Both histories must start equal and contain the same proposal classes. | An unreadable existing blob can prompt a write in Blood that Swift skips. The proof assumes matching validated records and membership facts. |
| [Emergency keys](verification/cic/vault_port/) · Vulti Rust and Swift | The whitespace predicate and scalar count steps match the reference rules. The proofs also cover sealing checks, body layout and selected opening errors. | Trim boundaries and primitive outcomes are assumed. Swift counts grapheme clusters. All 3,336,192 compiled Rust and Blood passphrase cases matched. |
| [Vault lifecycle](verification/cic/vaultlife/) · Vulti Rust and Swift | 40 Rust and 18 Swift decision projections cover creation, merge, records, recovery, backups and key changes. | Shared operation results are assumed. Setup validation and Unicode passphrase length can differ. |
| [Decoy storage](verification/cic/decoy_port/) · Vulti Swift and Rust | 14 projected decisions agree unconditionally. Two more state when the two sides differ. | Differences involve a matching slot appearing during restore and a missing companion record. Reachability is open. |
| [Share interpolation](verification/cic/share_port/) · Vulti Rust | Both coefficient schedules and weighted point sums agree for arbitrary admitted sequences with shared scalar and group operations. | Translation, input ordering and matching primitives are assumed. All 174 native examples matched, including 21 rejections. |
| [Slot setup and format](verification/cic/store_port/) · Vulti Swift and Rust | The retry model recovers at least five fillers. After the fix, all 392 interrupted setup tests met that bound. Slot length and selected opening decisions agree under the documented size limits. | Blood can expose a partial directory before retry. Swift publishes the whole directory at once. The retry model assumes distinct names and accurate listings. |
| [Slot saves](verification/cic/slot_port/) · Vulti Swift | Epochs agree across arbitrary serialized, readable saves for the same vault from equal observations. Four projected decisions agree and ten have conditional differences. | A presealed companion can overwrite a newer epoch in the model. Whether the app permits that schedule is open. |
| [Decoy activity and held Get](verification/cic/decoy_state/) · Vulti Rust and Swift | Four activity decisions agree. Held Get results in the model are independent of ordinary hits and ranking given identical shared inputs. | Deleted entries and private Recent flags have conditional differences. Reachability, timing and session freshness remain open. |
| [Disk workers](verification/cic/worker/) · Vulti Blood | Both timeout orders and the outstanding count across serialized updates of two workers are checked. | Admission uses a snapshot. Work already handed out, OS writes and scheduling are outside the proof. |
| [Recovery](verification/cic/threshold/), [decoys](verification/cic/isolation/), [locking](verification/cic/concurrent/) and [storage](verification/cic/storage/) | Conditional invariants hold over arbitrary histories of modeled steps. | No proof of reconstructed key equality, complete isolation, real thread scheduling or crash durability. |

[Storage regression tests](verification/cic/storage/#disk-adapters) reproduced refused saves in four disk adapters that inherited I/O-error defaults. Android, Mac AutoFill, the web demo and the walk tests now forward checked reads and removals. Tests use a memory disk.

The backup pairing UI introduced in [1dc1bff6](https://github.com/vultisig/vulti-blood/commit/1dc1bff6baf18b52859fe37df9f83c0f2d7160cf) is outside these checks.

**31 of 97 Blood packages** have at least one function or projection check. The 564 contract checks include 119 extracted functions, 245 projections, 93 reference targets, 102 models and 5 standard library checks. These counts include repeated checks. Two DERP byte classifiers alone account for 1,671 of 5,896 verification conditions. Neither count measures the fraction of a library proved equivalent.

The [UI toolchain guide](verification/cic/concurrent/README.md#reproducing-the-ui-regression-suite) lists the separate compiler and standard library pins used for the 0.0.25 tests.

The [package inventory](verification/COVERAGE.md) lists each checked contract and shows packages without coverage. The [verification guide](verification/README.md) separates kernel replay, reference comparisons and ordinary tests. The kernel checks Blood statements. Source extraction, translation from other languages and the correspondence of projections to production code remain trusted.

## Reference revisions

Most Vulti comparisons here use [3f6bfc16](https://github.com/vultisig/vulti/tree/3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8). Individual harnesses can use other revisions, local dependencies or separate libraries. Read the linked harness manifests and lockfiles before comparing results. When changing a pin, regenerate vectors, review changes and rebuild the affected proofs.

## Layout

**Products**: what a person would run.

| Folder | What it holds |
|---|---|
| `blood/` | The Blood code shared by every platform: one folder per ported module of the Rust core, named as in `vulti-core/src` (`blood/vault`, `blood/sync`, …), the network stack (`blood/net`), and the app itself (`blood/ui_app`, `blood/ui_shell`). |
| `mac/` `ios/` `watch/` | The Apple apps: the shells around `blood/ui_app`, the extensions, the Swift bindings. |
| `apple-store/` | What the App Store asks of the Apple bundles, as files (privacy manifests and their check). Prepared; wired into no build. |
| `android/` `wear/` | The Android app (`android/link`: its native libraries linked and measured) and the scripts that put the Blood core into the released Wear OS watch app. |
| `linux/` `windows/` `desktop/` | The two desktop apps and their packaging; `desktop/` is the shell code both share. |
| `wasm/` | The app in a browser page (`wasm/page/demo.wasm`), for showing only. |

**Checks**: what says a product is right.

| Folder | What it holds |
|---|---|
| `harness/` | One Rust crate per ported module, `harness/<module>/`: the Rust reference behind the same C seam, the input generator, the differential tests against the Blood port, the timings. `harness/kit` is what they share; `harness/usage` is the first one (crate `vb-harness`). Some are a Cargo workspace of their own with their own lock file (the list is `exclude` in `Cargo.toml`). |
| `seam/` | The C headers both sides of a harness export: a few bytes-in, bytes-out functions per module. |
| `vectors/` | Golden answers written by the Rust reference; the larger `.bin` files are the picture and list cases. |
| `checks/` | Checks of the apps and the network: fuzzing (`checks/fuzz`), walks through the screens (`checks/walks`), crash reports, each platform's own, the feature ledger's evidence. |
| `verification/` | Proofs about extracted pieces of the ports, and the receipts of their runs. Read `verification/README.md` for what they do and do not show. |

**Tools**

| Folder | What it holds |
|---|---|
| `scripts/` | Builds and measurements across modules: `build-blood.sh`, `loc.sh`, `sizes.sh`, `broken.py`. |
| `crypto-seam/` | The Rust cryptography as a C library, for the Blood packages that still call it. |
| `bindgen/` | A prototype generator of Swift and Kotlin wrappers from one schema per module. |
| `release/` | One command a platform that makes, from a clean checkout, the package the owner signs and uploads. Nothing there signs or publishes. |
| `tools/` | One-off programs kept with their inputs (`tools/site-readers`). |
| `apps/` | Programs of our own beside the product (`apps/vproof`). |

**Words**

| Folder | What it holds |
|---|---|
| `reports/` | Decisions, the production bar and its ledger, reviews, and one folder per area. Start at `reports/README.md`. |
| `PHASES.md`, `PORTING.md` | The original plan and its gates; how a module is ported. |
| `LICENSE`, `NOTICE`, `THIRD-PARTY-NOTICES.md` | The licence, and what comes from other projects. |

## Running it

```bash
cargo test
```

```bash
cargo run --release --bin vectors
```

```bash
cargo run --release --bin baseline
```

```bash
scripts/loc.sh
```

```bash
scripts/sizes.sh
```

`cargo test` checks the Rust reference against the vectors, and the Blood
modules against both. `vectors` regenerates the golden
answers, `baseline` times the reference, `loc.sh` counts lines per module
at the pin and `sizes.sh` reports library sizes.

## Blood itself

This repo does not install Blood. Install it yourself, from its own
instructions. The version is pinned in [BLOOD_VERSION](BLOOD_VERSION):
Blood makes no compatibility promise before 1.0. Some work needs
[our fork of the compiler](https://github.com/vultisig/blood).

## Licence

Apache 2.0, see [LICENSE](LICENSE). Some files come from other projects
under their own licences, listed in [NOTICE](NOTICE).
