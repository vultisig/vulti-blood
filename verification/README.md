# Vulti Blood verification results

**Partial coverage.** Blood discharged **5,896 verification conditions across 564 contract checks** in 96 proof bundles. The checker also accepted 127 derived theorems. Counts include five standard library checks, projections and a repeated proof of the cosigner predicate required by a caller. The [workflow run](end-to-end.log) passed 21 tests, including 17 finite models with 1,524 transitions in total. These are separate from the [six earlier models](finite.log). No theorem establishes the security of the full application or all inputs to any complete cryptosystem.

[Package fingerprints](regressions.json) and [source hashes](inputs.json) identify the checked inputs. The original suites were developed in the build43 working tree. Historical logs refer to that checkout. Test data comes from public vectors and synthetic fixtures.

## Port equivalence

Start with the [comparison table](../README.md#port-verification) and [package inventory](COVERAGE.md). Contracts include extracted functions, simplified projections, reference targets, models and standard library helpers. Adding these counts does not measure the fraction of a library proved equivalent.

- [Vulti reference extraction](reference/) derives twelve contracts. [ID admission](cic/ids/) covers addressing and modeled membership.
- [TOTP arithmetic](cic/gf256/) compares two production loops with translated Rust loops. [HChaCha20](cic/chacha_port/) compares RustCrypto and Blood at word level. [Truncation](cic/truncation/) and [ML-DSA rounding](cic/rounding/) use projections.
- [Network handshakes](cic/handshake/), [pairing and unlock](cic/pair_port/) and [vault decisions](cic/vaultlife/) document which inputs and primitive results must correspond. The vault notes include known differences from Swift.
- [Signed Power2Round](cic/signed/) and [Decompose](cic/decompose/) check both output components against expressions extracted from Rust. [Packed TOTP](cic/bulk_port/) checks the inner production loop. Separate Lean bit-vector checks use Lean.ofReduceBool and are excluded from the Blood totals.
- [QUIC recovery](cic/quic_port/) checks the sender and decoder interval with a separate [Blood mask proof](cic/quic_align/).
- [Device IDs](cic/threshold_ids/) relates the bitmap scan to Rust for arbitrary lists. [Decoy state](cic/decoy_state/) compares activity and held Get decisions. [Disk workers](cic/worker/) covers timeout ordering and serialized accounting.
- [QUIC wire](cic/quic_wire/) checks cursor movement, reserved bits, decoder range and a scalar varint round trip. [Decoy comparisons](cic/decoy_port/) establish 13 agreements and three exact conditions for disagreement in the modeled decisions.

- [UseHint](cic/hint/) compares the two continuations after decomposition for both bits and all signed low limbs. [Share interpolation](cic/share_port/) compares coefficient schedules and weighted point sums under common primitive operations.
- [TLS framing](cic/tls_wire/) proves exact parsing decisions shared with Blood 0.0.23. [Slot storage](cic/slot_port/) compares save histories with Swift and lists ten conditional differences in projected decisions.

- [Key admission](cic/kem_key/) proves agreement of the two translated folds over the entire ML-KEM key. [Canonical coefficients](cic/canon_port/) covers the final cast and includes explicit precondition witnesses. The producer previously interpreted a literal signed difference as natural subtraction. The [controls](cic/toolchain/signed-controls.log) check rejection of the resulting false claim.
- [TLS protected flight](cic/tls_state/) checks message order and projected state updates. The full comparison runs 84 upstream tests per package.
- [Persistent storage](cic/store_port/) covers retry after interrupted setup, slot lengths and opening checks. [Disk adapters](cic/storage/#disk-adapters) have separate execution tests.
- [Barrett](cic/barrett_port/) and [Montgomery](cic/mont_port/) compare signed results against libcrux. The [producer patch](cic/toolchain/signed-trunc.patch) adds signed casts and narrow wrapping multiplication. The stock checker verifies all eight contracts.
- [ML-KEM](cic/kem_port/) checks coefficient wire expressions, local admission and the signed correction before the final cast.
- [Tailcat](cic/tailcat_port/) checks WireGuard replay decisions and a per-key history model. Generation needs the Tailscale wireguard-go source at a1800e9c5305 in the Go cache or WIREGUARD_GO_SRC. Run `sh verification/cic/tailcat_port/test.sh .` for the original filters.
- [Emergency keys](cic/vault_port/) compares passphrase rules, code requests and selected opening decisions. Run `python3 verification/cic/vault_port/compare.py .` for the Unicode boundary cases.
- [MakeHint](cic/make_hint/) proves equality with the translated libcrux decision on five disjoint regions, including the negative boundary. The [signed mask patch](cic/toolchain/signed-mask.patch) adds OR bounds and checked restrictions for AND and XOR.
- [iroh relay login](cic/iroh_port/) compares decoded actions with iroh-relay 1.7.0. The client previously answered a repeated challenge. It now rejects that message before signing again. The rechecked history theorem permits at most one answer per modeled connection.
- [Emergency keys](cic/key_port/) covers frame admission and recovery decisions. [Backup restore](cic/backup_port/) compares per-record merge and selected file operations, including the difference between checking existence and checking readability.

## Additional proofs and fixes

- [Threshold recovery](cic/threshold/README.md) covers the projected admission gates for arbitrary prefix lengths across the three unlock implementations.
- [Decoy isolation](cic/isolation/README.md) proves preservation across arbitrary histories of seven projected guards. The [contradiction tactic patch](cic/toolchain/contradiction.patch) constructs a reflexivity witness for negated self-equality.
- [P-384 and shares JSON](cic/hexcodec/README.md) cover every 64-bit input to sign_mask and every nibble in both supported hex cases.
- [ML-KEM compression](cic/universal_crypto/README.md) covers every canonical coefficient at widths 1, 4 and 10. [Two more widths](cic/widecodec/codec_spec.blood) extend the scalar results to 5 and 11.
- [Pairing counters](cic/history/README.md) cover arbitrary sequential histories, exact acceptance counts and cross-peer ordering under an explicit authenticated-origin assumption. Sending now rejects exhaustion before encryption.
- [Slot locking](cic/concurrent/README.md) covers an admission predicate and a conditional mutual exclusion invariant. Disk callbacks previously ran after lock failure.
- [Persistence](cic/storage/README.md) covers single-slot decisions, conditional epoch monotonicity and failure propagation through arbitrary sequences of represented writes. A simulated read failure let an older epoch overwrite a newer one. A failed unlink could be reported as successful. Ordinary slot operations now propagate these failures. Multi-file deletion can still partially complete. Decoy bulk removal remains outside this fix.
- [DERP](cic/derp/stage.py) covers both byte classifiers. The [producer patch](cic/toolchain/path-budget.patch) separates block visits from symbolic paths and bounds both. The independent checker builds before the patch is applied.

## End-to-end checks

Each model exercises implementation code over a specified finite domain. Some edges represent complete runs, others represent individual operations from reconstructed state. Transition counts include resets and do not measure the fraction of the application proved.

| Area | Models / edges | Evidence and scope |
| --- | ---: | --- |
| [ML-KEM, ML-DSA and TOTP](algorithms/README.md) | 2 / 834 | 402 applicable NIST known-answer cases and 432 independently computed time-based code cases, each code checked over nine ordered share pairs. Excludes unsupported pre-hash and external-mu operations. |
| [XChaCha20-Poly1305](aead/README.md) | 1 / 280 | 220 valid and 60 invalid Wycheproof cases, with 34,152 short-buffer checks and 30,906 modified inputs inside the transitions. |
| [Authenticated channels](handshake/README.md) | 6 / 238 | Pairing and delivery, TLS trust, iroh QUIC TLS identity, WireGuard and Tailcat through an in-memory relay. Includes a negative control and a separate 36-case purpose matrix. |
| [Threshold recovery](recovery/README.md) | 4 / 60 | Four two-share configurations. All 30 distinct ordered pairs recovered a sealed record through unlock and restore. All 13 duplicate pairs failed both paths. |
| [Vault lifecycle](lifecycle/README.md) | 2 / 80 | Cache reads, eviction, corruption, real and decoy sessions with the same entry ID. Additional cross-session tests cover backup payloads, local data and cosigner proofs. |
| [Mirroring and proposal resolution](mirror/README.md) | 2 / 32 | Change the decoy selection and reload the log. Resolve pending updates under both arrival orders and two clock settings. Replaying a completed proposal cannot resolve it again in these cases. |

The parent vault intentionally opens the decoy and shares selected entries. The isolation checks enforce specific directional rules. They do not prove indistinguishability or exclude all information flows.

## Function proofs

[Blood's experimental proof toolchain](https://github.com/anomalyco/blood/blob/fe71aaefeb53982af2dd4b32ceaf81782250203c/docs/features/proof-spec.md) generated the certificates. The [standalone checker](cic/check.sh) checked each named theorem with the default axiom allowlist. The tables link to the generation logs. Each has a neighboring `.bproof`, `.spec.lock` and `.recheck` beside its log under [cic](cic/).

| Functions | Proved contract | Scope |
| --- | --- | --- |
| [12 TLS DER helpers](cic/evidence/der.log) | Reader initialization, completion, peek, finish, over, enter, item shape and bounds, Boolean and NULL decoding, context tags and universal-tag policy | Vulti's unmodified [der.blood](../blood/net/tls/der.blood) in upstream's TLS package with [upstream contracts](https://github.com/anomalyco/blood/blob/fe71aaefeb53982af2dd4b32ceaf81782250203c/pkg/tls/specs/der_spec.blood). Preconditions include tag number at most 30 and input length fitting u32 for reader creation. Excludes the general reader step and certificate validation. |
| [2 TLS record helpers](cic/evidence/tls.log) | Map content type octets 20–23 and reject other codes. Calculate ciphertext capacity under the [specified input limit](https://github.com/anomalyco/blood/blob/fe71aaefeb53982af2dd4b32ceaf81782250203c/pkg/tls/specs/record_spec.blood). | [Extracted Vulti declarations](cic/tls.py), including the local constants. |
| [4 Vulti and transport helpers](cic/evidence/vulti.log) | Autolock after 900,000 ms or 1,500,000 ms with a prompt, suppressed during a flow. Recovery IDs 4 and 5. Nonnegative elapsed time for WireGuard. QUIC AES schedule length 176 or 240 for keys of 16 or 32 bytes. | [Contracts and extraction](cic/stage.py). The timer proof does not show that callers run the timer. The AES proof covers allocation size only. |
| [2 device helpers](cic/evidence/extra.log) | Cosigner IDs 6–15. Given distinct device IDs from 1–3, select the remaining ID. | [Copied function bodies](cic/extra.py). Does not authenticate devices. |
| [Vault slot sizing](cic/evidence/sealed_len.log) | For plaintext lengths up to u32 maximum, storage is 40 bytes plus the 4,096-byte rounding of payload and four-byte prefix. | Namespace qualifier on the overhead constant removed in the staged copy. Does not prove indistinguishability. |
| [Backup JSON number guard](cic/evidence/no_room.log) | For all u64 accumulators and decimal digits, detect whether appending the digit would exceed u64. | Checks the guard in actlog/sjson. Parser callers must supply digits. |
| [Standard library and clocks](cic/evidence/time.log) | Checked and saturating u64 addition, sync advancement, merge increments and WireGuard deadlines. | [Specs](cic/time/specs/) and [hand proof](cic/time/proofs/arith.proof). All four callee edges proved. The stager requires identical merge helpers in merge, sync and vault. |
| [Crypto and identity](cic/crypto/README.md) | Nine checks including pairing purpose conversion, SSH controls, passkey sizes, TOTP decoding and key migration choice. | Passkey credential ID length uses a projection. |
| [ML-KEM decompression](cic/evidence/decode.log) | Rounding matches integer division for widths 1, 4 and 10 with input below 2 to the power of the width. | [Proof](cic/decode/stage.py) of the wrapping implementation. Excludes other polynomial operations. |
| [Pairing whitespace](cic/evidence/pairtext.log) | Exact accepted code points for every u32, including both rejection paths that needed manual tactics. | [Classifier only](cic/pairtext/stage.py). |
| [XChaCha framing](cic/evidence/framing.log) | Size and capacity checks, error selection and output length for seal and open. | [Preflight prefixes](cic/framing/stage.py) with slice lengths as parameters. Excludes cipher and tag computation. |
| [Transport](cic/network/README.md) | Twenty checks covering QUIC frame admission and ranges, TLS message caps, iroh dispatch, WireGuard and Tailcat. | Tailcat deadline selection assumes bounded timestamps and a projection of five fields. |
| [QUIC packet numbers](cic/packet/README.md) | Encoding width or rejection for every number and optional acknowledgment. | Does not establish decoding or replay safety. |
| [Vault state](cic/state/README.md) | Twelve checks covering backup sizes, device IDs, mark ordering, labels, key error tags, decoy exclusion and live entries. | Four field projections. Includes the repeated cosigner check. |
| [Scan expiry](cic/expiry/README.md) | An existing request is visible until one second before expiration. | Projected request state and arithmetic bounds. |
| [Quick and sync](cic/evidence/access.log) | Quick padding for u32 lengths, TOTP eligibility and packed cursor equality. | [Two-field TOTP projection](cic/access/stage.py). [Direct tests](overlays/quick/verification_tests.blood) exercise 16,448 flag and piece combinations. |
| [Decoy selection](cic/evidence/mirror.log) | Four projected decisions and an agreement theorem linking the UI count, wire count, emitted entries and bridge copy eligibility. | [Projection](cic/mirror/stage.py) assumes membership and file-presence inputs. A [mutation](cic/evidence/mirror.mutation) removing the file restriction blocked certification. |

The proof boundary is Blood intermediate representation under the experimental translation. The kernel replays the generated statements. Source extraction, specification fidelity, compiler translation, native code generation, FFI and platform behavior remain trusted or outside scope. No external Lean check was run. The accepted axioms are propext, Quot.sound and Classical.choice. The checked spec lock fixes the statement independently of the implementation. It is distinct from the checker digest including contracts.

**Negative control.** Changing the autolock comparison from strict to inclusive in a temporary copy left two obligations open under the same spec lock. Blood [withheld the certificate](cic/evidence/autolock.mutation).

**Resolved standard library dependency.** The [original failure](cic/evidence/later.open) was a missing contract for `std.u64.saturating_add`. The verification package now supplies [contracts](cic/time/specs/arith_spec.blood) targeting the pinned standard library implementations, including `checked_add`. The prover discharges them together with the three callers without assumed callees. The installed compiler and standard library remain unchanged. At the u64 maximum, the sync clock saturates and cannot guarantee strict advancement.

## Finite verification and direct tests

| Check | Exhaustive domain | Connection to Vulti |
| --- | --- | --- |
| [Sync](sync/pilot_tests.blood) | 9 states, 72 transitions | Two replicas, one ciphertext ID, absent/live/retired. [Direct replay](overlays/sync/verification_tests.blood) exercises add, signed retirement, missing evidence and merge in both directions from canonical logs. It checks malformed delta rollback and a genuine batch naming the wrong record before and after reload. Two faulty model variants must fail. |
| [XChaCha](crypto/README.md) | 1 state, 2,409 transitions | Actual open function on fixed, zero-filled fixtures across lengths and output capacities. Failure classification and affected buffer content only. |
| [QUIC and WireGuard](network/README.md) | 256 states, 2,560 transitions | Receive and replay helpers over a fixed packet range and reset, using canonical histories. |
| [DERP header bytes](network/derp_tests.blood) | 1 state, 256 transitions | Both extracted predicates against independent ASCII rules. Admitting carriage return must fail. The patched producer also proved both predicates. |
| [Recovery membership](state/README.md) | 8 states, 32 transitions | Export membership for all subsets of three devices plus the recovery recipient. |
| [Backup identity](state/README.md) | 16 states, 64 transitions | Header identity checks across two fixture values for each of four fields after decryption. |

[Field merge](overlays/merge/verification_tests.blood) checked 512 three-writer edit patterns, all six arrival orders, and duplicate replay for notes, label and password at distinct timestamps. This leaves ties, arbitrary histories and crash recovery open. Other direct checks enumerate selected arithmetic domains, key and signature framing, unlock combinations, code eligibility, decoy separation, TLS framing, Tailcat admission and iroh relay behavior. The linked area reports define their bounds. Passing a finite graph covers exactly its modeled states and actions.

**Regression evidence.** 727 ordinary tests passed across 48 [core packages](regressions.json) with Blood 0.0.22. A fresh test-mode Rust seam was built against the pinned local vulti-core revision after an older library failed a cryp test. Another [907 network tests](network/regression.log) passed with Blood 0.0.23, including the QUIC tree. The network workspace excludes three undeclared CLI entry files in bonjour, derp and tcp6. Test counts are separate from proof counts.

## Reproduction

These commands were checked on macOS. The bootstrap accepts Blood 0.0.22 builds #609f4152 and #22a8a91f. The 0.0.23 test scripts accept #219fa5d2 and #304e45c1. The Linux identifiers come from the [independent review](../reports/review-2026-12-30/verification.md). From the repository root, use that compiler and a local Blood Git clone with the pinned upstream revisions. Set `VULTI_ROOT` to select a different port checkout. The stored hash check will report drift.

```sh
export VULTI_RUST="$HOME/Dev/Vulti/vulti"
export PATH="$HOME/.cargo/bin:$PATH"
export BLOOD_SRC="$HOME/Dev/Vulti/blood-fork"
export BLOOD_NET="$HOME/Dev/Vulti/blood-out/upstream-0.0.23/blood"
python3 -B verification/check-evidence.py
./verification/cic/run.sh --replay > replay.log
python3 -B verification/check-evidence.py --replay-log replay.log
./verification/cic/run.sh > rebuild.log
python3 -B verification/check-evidence.py --rebuild-log rebuild.log
./verification/run.sh
./verification/cic/history/test.sh .
./verification/cic/storage/test.sh .
./verification/end-to-end.sh > workflows.log
python3 -B verification/check-evidence.py --workflow-log workflows.log
PATH="$HOME/Dev/Vulti/blood-out/upstream-0.0.23:$PATH" ./verification/network/full.sh
PATH="$HOME/.cargo/bin:$PATH" ./verification/build-seam.sh
```

The [transport audit](reference/transport/) compares certified declarations with upstream. Full generation reads the original TLS Git revision and cached bquic declaration hashes. Set `BQUIC_SRC` to a checkout at fe89e484 for a fresh bquic comparison. Set `UPSTREAM_TREES` to the [five original trees](cic/handshake/README.md#reproduce) to recompute the handshake manifest and supply bquic together. Run `./verification/reference/transport.sh` to repeat just this audit.

Full generation needs the checksum-pinned iroh-relay 1.7.0 Cargo archive in the registry cache or at `IROH_RELAY_CRATE`. Run `sh verification/cic/iroh_port/test.sh .` for the separate relay tests. Full generation requires Python 3.11+, Rust, Vulti Git objects at the harness pin and a populated offline Cargo cache for the locked Rust dependencies. Replay builds the independent checker from the pinned Blood Git revision in `BLOOD_SRC` using the bootstrap compiler, then reads the stored bundles. It does not need the Rust or Swift originals. After rebuilding, run [test-reference.sh](cic/toolchain/test-reference.sh) with the printed build directory. It requires rejection of a widened bitmap offset and a cosigner predicate that incorrectly excludes the upper endpoint from the Rust reference.

[Two negative controls](cic/toolchain/port-drift.log) deliberately restore the repeated login response and remove the retirement guard from the backup apply projection. Both fail under the original contracts. Run `./verification/cic/toolchain/test-port-drift.sh "$build"` to repeat them.

The signed producer regression runs with `./verification/cic/toolchain/test-signed.sh "$build"` after a full build. Additional checks include `python3 -B verification/cic/rounding/compare.py`, `python3 -B verification/cic/share_port/compare.py .`, `sh verification/cic/tls_wire/test.sh .`, `./verification/cic/quic_wire/test.sh .` with Blood 0.0.23 and `./verification/cic/bulk_port/check-lean.sh .` with Lean 4.21.

The [UI suite](cic/concurrent/README.md) documents the exact Blood 0.0.25 compiler and UI standard library revisions for `./verification/ui.sh`. The [tactic regression](cic/toolchain/test-contradiction.sh) takes the full proof build directory as its argument. It checks both the valid decoy theorem and the rejection of an invalid ordinary-session variant.

The workflow command also requires Blood 0.0.23 (#219fa5d2) for the network packages, configurable with `BLOOD_NET`. The XChaCha model reads a digest-pinned RustCrypto test file from Cargo's cache or `XCHACHA_VECTORS`. The ACVP script fetches missing pinned public vectors. Supply a populated `ACVP_DIR` to run offline. The combined runner disables verdict caching and checks each suite's exact pass count.

The hash check detects changed inputs relative to this snapshot. It is not a signature or a proof replay. The replay command builds a fresh checker and reads saved bundles. The full CIC command patches the prover at fe71aaef, rebuilds it, generates fresh bundles against the saved locks and checks them. Its printed temporary directory retains the build and results. The log checks compare all standalone verdicts and, for a rebuild, all verification condition digests against the stored evidence. The model runner stages dependencies and test overlays separately. The seam script uses the repository's offline Cargo dependencies and macOS test linkage. [sweep.py](sweep.py) runs ordinary package tests, defaulting to the 48 core packages. Supply `VULTI_CRYPTO_DIR` with the test-mode library for the five Rust-backed packages or run the seam script for those five separately.

## Remaining security work

The target is agreement between each production Blood port and its pinned reference for every supported input or history, including failures and observable state changes. The [inventory](COVERAGE.md) counts individual contracts. A package with a checked helper can still have most of its behavior outside the proof.

| Area | What remains to prove |
| --- | --- |
| [Cryptographic implementations](crypto/) | Connect the word, lane and coefficient proofs to production loops, SIMD, buffers, serialization and error paths. Compare complete outputs against each pinned library across all supported inputs and copies. Randomness, nonce lifetime, erasure and side channels require separate evidence. |
| [Threshold recovery](cic/threshold_ids/) | Connect the bitmap proof to mutable storage and iteration. Prove share validation, interpolation and reconstructed key equality for arbitrary valid thresholds and subsets, plus agreement on rejected inputs through app recovery. |
| [TLS](cic/tls_state/) and [QUIC](cic/quic_port/) | Compose width selection, mask arithmetic and decoder rollover in one checked round trip. Establish receiver assumptions under reordering. Carry peer identity, transcript validation and key changes through successful handshakes and rejection paths. |
| [iroh and Tailcat](network/) | Prove identity continuity and delivery rules through transport selection, relay fallback, cancellation, reconnect and replay across arbitrary histories. |
| [Vault lifecycle](state/) | Compare create, merge, key and code changes, backup pairing and restoration, revocation and rotation through the actual callers. Include pending edits, evidence validation after cache reload, proposal approval and multi-record convergence. |
| [Workers](cic/worker/) and [storage](cic/store_port/) | Cover jobs queued before a timeout, real scheduling and cross-process writes. Prove durable slot updates and recovery after interruption on device-backed storage. The two-worker invariant assumes serialized updates. |
| [Decoy isolation](cic/decoy_state/) | Resolve whether the deleted-entry and private Recent differences are reachable. Prove authorization and freshness when a callback returns to the same screen and site after a session change. Include storage, errors and timing observations. |
| [Verification boundary](cic/) | Check that source translations, projections and assumptions match deployed callers. Bind proofs to each release’s compiler, standard library, native services and platform adapters. Kernel replay alone checks the encoded statements. |

Keep independent security review. No release-wide equivalence or security claim follows from the current checks.
