# Vulti Blood verification results

**Partial coverage, of small things.** The proofs here are of single functions or fragments of functions, many one line long, and of models written for the purpose. The largest are field reductions and rounding steps of ML-DSA and ML-KEM on stated ranges of input. None is of a whole algorithm, a key derivation, a MAC or an AEAD computation, and none shows that the port behaves as the Rust or Swift original does. The [workflow run](end-to-end.log) passed 23 tests, including 17 finite models with 1,524 transitions in total and the 210 Wycheproof verification cases of ML-DSA-65. These are separate from the [six earlier models](finite.log). No theorem establishes the security of the full application or all inputs to any complete cryptosystem.

<!-- makeup:begin (written by makeup.py) -->
**What the counts are.** 5,907 path obligations in 567 contract checks and 96 bundles, and 127 derived theorems. An obligation is one branch path of one function; the count grows with the number of branches, not with what is shown. The four largest contracts, `token_byte` (1,443), `host_byte` (228), `decode_packet_number` (165), `is_white_space` (78), are 1,914 of them (32%).

| The contract is about | Contracts | Obligations |
| --- | ---: | ---: |
| functions cut from the shipped source at staging time | 119 | 2,948 |
| projections (a copy that keeps selected inputs or branches, written or assembled for the proof) | 246 | 1,667 |
| reference targets (the original's behaviour, transcribed) | 94 | 684 |
| models | 103 | 585 |
| standard library functions | 5 | 23 |

A contract is as strong as its precondition and postcondition: the prover does not check that a precondition can hold. Each bundle's README says what it assumes.
<!-- makeup:end -->

[What each bundle is a proof of](cic/README.md): one row for each, with what it assumes.

[Package fingerprints](regressions.json) and [source hashes](inputs.json) identify the checked inputs. The original suites were developed in the build43 working tree. Historical logs refer to that checkout. Test data comes from public vectors and synthetic fixtures.

## Comparisons with the originals

Start with the [comparison table](../README.md#port-verification) and [package inventory](COVERAGE.md). Contracts include extracted functions, simplified projections, reference targets, models and standard library helpers. No bundle here proves that a shipped Blood function is equal to its Rust or Swift original. Where both sides of a comparison were written for the proof, the bundle shows that the two writings agree, and its README says so. The tests of the port against the Rust are the `harness-*` crates, not these.

- [Vulti reference extraction](reference/) regenerates twelve postcondition strings from the Rust at 3f6bfc16. [ID admission](cic/ids/) covers addressing and modeled membership.
- [TOTP arithmetic](cic/gf256/) shows that the scalar multiply and inverse, and the Rust text respelled as Blood, meet one arithmetic specification; the loop applied to share bytes is tested, not proved. [HChaCha20](cic/chacha_port/) shows that two generated word-level models agree; that the SIMD code computes its model is assumed and sampled. [Truncation](cic/truncation/) is of the shipped function; [ML-DSA rounding](cic/rounding/) is of an unsigned restatement, with an exhaustive run against libcrux beside it.
- [Network handshakes](cic/handshake/), [pairing and unlock](cic/pair_port/) and [vault decisions](cic/vaultlife/) compare hand-written summaries of the port with hand-written summaries of the originals, with every cryptographic check as an input shared by both. They record which inputs and primitive results must correspond; they do not show that they do. The vault notes include known differences from Swift.
- [Power2Round](cic/signed/) and [Decompose](cic/decompose/) show the Blood function equal to expressions read from libcrux for inputs in [0, q); for a negative input the two differ, and the precondition leaves those out. [Packed TOTP](cic/bulk_port/) shows the inner loop equal to its eight rounds written out. Separate Lean checks for it depend on Lean.ofReduceBool, that is on Lean's compiled evaluator, and are in no Blood certificate.
- [QUIC wire](cic/quic_wire/) proves contracts for three helper functions and a one-word model of the varint mask; the encoder and decoder themselves are not targets. [Decoy comparisons](cic/decoy_port/) show 14 pairs of hand-written projections equal and three pairs unequal on stated inputs.

- [UseHint](cic/hint/) compares the step after decomposition for a hint of 0 or 1 and all low limbs. [Share interpolation](cic/share_port/) shows two fold terms built by the stager equal when every scalar and point operation is the same abstract function on both sides.
- [TLS framing](cic/tls_wire/) proves contracts written here for 13 helper functions whose text is that of Blood 0.0.23. [Slot storage](cic/slot_port/) compares hand projections of save decisions with Swift and lists ten differences between the projections.

- [Barrett](cic/barrett_port/) shows the Blood formula and the libcrux one, which are the same expression, equal where neither overflows. [Montgomery](cic/mont_port/) compares a staged variant of the Blood function with a hand transcription of libcrux. The [producer patch](cic/toolchain/signed-trunc.patch) adds signed casts and narrow wrapping multiplication. The unpatched checker accepts all eight contracts.
- [ML-KEM](cic/kem_port/) compares five expression fragments (coefficient unpacking, the range test, 4-bit packing, the sign correction before the last cast) with right-hand sides read from libcrux.
- [Tailcat](cic/tailcat_port/) checks WireGuard replay decisions and a per-key history model. Generation needs the Tailscale wireguard-go source at a1800e9c5305 in the Go cache or WIREGUARD_GO_SRC. Run `sh verification/cic/tailcat_port/test.sh .` for the original filters.
- [Emergency key rules](cic/vault_port/) proves the whitespace table and the byte-count step, and hand projections of the code-request and opening decisions. Run `python3 verification/cic/vault_port/compare.py .` for the Unicode boundary cases.
- [MakeHint](cic/make_hint/) shows that the Blood function and a hand translation of the libcrux decision return the same constant on each of five regions of the low limb. The [signed mask patch](cic/toolchain/signed-mask.patch) adds OR bounds and checked restrictions for AND and XOR.
- [iroh relay login](cic/iroh_port/) compares two generated decision tables with iroh-relay 1.7.0. The client answered a repeated challenge; it now refuses that message before signing again, as upstream does. A theorem about a hand-written step model allows an answer only as the first step; that the client follows the model is tested, not proved.
- [Emergency keys](cic/key_port/) covers four frame guards cut from the source and four hand-written models of recovery decisions. [Backup restore](cic/backup_port/) compares hand projections of per-record merge and selected file operations, including the difference between checking existence and checking readability.

- [QUIC recovery](cic/quic_port/) shows that the decoder's adjustment branches, on an arithmetic candidate, return the number within the receiver's window, and that the sender's chosen width lies in that window under stated bounds; these are separate certificates, and `decode_packet_number` as a whole is not a target. A separate [mask proof](cic/quic_align/) covers the candidate at four fixed widths.
- [Device IDs](cic/threshold_ids/) proves that a bitmap model and a written statement of Rust's rule accept the same lists; neither is the shipped code. [Decoy state](cic/decoy_state/) compares hand projections of activity and held Get decisions. [Disk workers](cic/worker/) proves six state updates cut from the source and a counter model that assumes each update follows the counting rule.
- [Key admission](cic/kem_key/) proves that two hand-written fold models agree over 384 coefficient pairs. [Canonical coefficients](cic/canon_port/) covers the final cast on -3,328..3,328 and has a witness that its precondition can hold. The contract reader took a difference of two untyped literals in a signed comparison (`0 - 3328`) as natural subtraction, so the bound became 0 and the precondition was narrower than written; `elab-signed.patch` changes that. No other bundle's contract has such a difference, and none was regenerated.
- [TLS protected flight](cic/tls_state/) checks six helper functions and message order in a step model in which validity is an input.
- [Persistent storage](cic/store_port/) covers slot lengths and opening checks as projections, and retry after an interrupted setup in a model and on a synthetic disk. [Disk adapters](cic/storage/#disk-adapters) have separate execution tests of the two forwarded methods over a memory disk.

## Further proofs, and the changes to the code that came with them

- [Threshold recovery](cic/threshold/README.md) is a three-function model of the early exits of `combine`; the stager checks that eight guard lines occur in order in the three unlock files.
- [Decoy guards](cic/isolation/README.md): nine functions begin with an early return in a decoy session. The theorem over histories is about a model in which a decoy step is defined to change nothing. The [contradiction tactic patch](cic/toolchain/contradiction.patch) constructs a reflexivity witness for negated self-equality.
- [P-384 and shares JSON](cic/hexcodec/README.md) cover every 64-bit input to sign_mask and every nibble in both supported hex cases.
- [ML-KEM compression](cic/universal_crypto/README.md) covers every canonical coefficient at widths 1, 4 and 10. [Two more widths](cic/widecodec/codec_spec.blood) extend the scalar results to 5 and 11.
- [Pairing counters](cic/history/README.md): a projection of the counter updates in `seal` and `open`, pinned to both methods by digest, and arithmetic over any sequence of such steps. The two cross-peer results assume that each accepted message was sent. `seal` was changed for a day to refuse an exhausted counter before the AEAD call; it is back in the Rust's order (the AEAD call, then the refusal), and the certificate was regenerated against that file.
- [Slot locking](cic/concurrent/README.md): the one-line gate `may_run` is proved. That two writers are kept apart is assumed in the model, not shown. A slot save is now refused when the lock cannot be taken; before, it went on without, as the Swift app does.
- [Persistence](cic/storage/README.md): five extracted Boolean expressions and a hand-written epoch model whose monotonicity is assumed for a save that finds its own mark. A read failure let an older epoch overwrite a newer one. A failed unlink could be reported as successful. Ordinary slot operations now pass these failures on; [three of the six tests](red-before.sh) fail on the source before the change. Multi-file deletion can still partially complete. Delete vault in the decoy removes every slot under the same lock since 6272c856.
- [DERP](cic/derp/stage.py) proves two byte classifiers, 1,671 of the obligations. The [producer patch](cic/toolchain/path-budget.patch) separates block visits from symbolic paths and bounds both. The checker is built before any patch is applied. The patched tool produces the statement that is checked; see [the patches](#the-prover-patches).

## The prover patches

The certificates were made by upstream's prover at fe71aaef with ten patches of ours applied in turn ([cic/toolchain](cic/toolchain/), order in [cic/run.sh](cic/run.sh)). The checker is built from the same revision before any patch. It checks that a proof proves the statement in the certificate. It does not check that the statement is what the function does: that translation is `compiler/proof/cic/lower.blood`, and seven patches change it; an eighth, `elab-signed`, changes how a contract's own text is read.

| Patch | Changes | Statement or search |
| --- | --- | --- |
| path-budget | separate bounds for block visits and symbolic paths | statement: when lowering gives up; no path is dropped |
| contradiction | a reflexivity witness for a negated self-equality | search only |
| mask-bound | an upper bound for AND with a literal, from a prelude lemma; rewords the prover's refutation message | search only |
| signed | signed arithmetic, shifts and masks as integers with no-overflow obligations | statement, and one step of search |
| signed-trunc | signed narrowing and narrow wrapping multiplication, as hypotheses | statement |
| signed-compare | signed comparisons, with facts added to each branch | statement |
| signed-mask | bounds assumed for signed OR, AND, XOR | statement |
| swap | the 16-bit byte swap | statement |
| lower-signed | a widening signed-to-unsigned cast, with an obligation that the value is not negative | statement |
| elab-signed | sums, differences and products of untyped literals in a signed comparison are integers | statement, on the contract's side |

A mistake in a patch that changes the statement could make a false claim about the code provable, and the checker would still accept it. Read by hand, the rules are right; they have not been reviewed by the authors of the prover.

## End-to-end checks

Each model exercises implementation code over a specified finite domain. Some edges represent complete runs, others represent individual operations from reconstructed state. Transition counts include resets and do not measure the fraction of the application proved.

| Area | Models / edges | Evidence and scope |
| --- | ---: | --- |
| [ML-KEM, ML-DSA and TOTP](algorithms/README.md) | 2 / 834 | 402 applicable NIST known-answer cases and 432 independently computed time-based code cases, each code checked over nine ordered share pairs. Excludes unsupported pre-hash and external-mu operations. A further test runs the 210 Wycheproof verification cases of ML-DSA-65, which include 52 signatures whose z is too large; the NIST cases have none. |
| [XChaCha20-Poly1305](aead/README.md) | 1 / 280 | 220 valid and 60 invalid Wycheproof cases, with 34,152 short-buffer checks and 30,906 modified inputs inside the transitions. |
| [Authenticated channels](handshake/README.md) | 6 / 238 | Pairing and delivery, TLS trust, iroh QUIC TLS identity, WireGuard and Tailcat through an in-memory relay. Includes a negative control and a separate 36-case purpose matrix. |
| [Threshold recovery](recovery/README.md) | 4 / 60 | Four two-share configurations. All 30 distinct ordered pairs recovered a sealed record through unlock and restore. All 13 duplicate pairs failed both paths. |
| [Vault lifecycle](lifecycle/README.md) | 2 / 80 | Cache reads, eviction, corruption, real and decoy sessions with the same entry ID. Additional cross-session tests cover backup payloads, local data and cosigner proofs. |
| [Mirroring and proposal resolution](mirror/README.md) | 2 / 32 | Change the decoy selection and reload the log. Resolve pending updates under both arrival orders and two clock settings. Replaying a completed proposal cannot resolve it again in these cases. |

The parent vault intentionally opens the decoy and shares selected entries. The decoy checks enforce specific directional rules. They do not prove indistinguishability or exclude all information flows.

## Function proofs

[Blood's experimental proof toolchain](https://github.com/anomalyco/blood/blob/fe71aaefeb53982af2dd4b32ceaf81782250203c/docs/features/proof-spec.md) generated the certificates. The [standalone checker](cic/check.sh) checked each named theorem with the default axiom allowlist. The tables link to the generation logs. Each has a neighboring `.bproof`, `.spec.lock` and `.recheck` beside its log under [cic](cic/).

| Functions | Proved contract | Scope |
| --- | --- | --- |
| [12 TLS DER helpers](cic/evidence/der.log) | Reader initialization, completion, peek, finish, over, enter, item shape and bounds, Boolean and NULL decoding, context tags and universal-tag policy | Upstream Blood's [der.blood], vendored unchanged,(../blood/net/tls/der.blood) in upstream's TLS package with [upstream contracts](https://github.com/anomalyco/blood/blob/fe71aaefeb53982af2dd4b32ceaf81782250203c/pkg/tls/specs/der_spec.blood). Preconditions include tag number at most 30 and input length fitting u32 for reader creation. Excludes the general reader step and certificate validation. |
| [2 TLS record helpers](cic/evidence/tls.log) | Map content type octets 20–23 and reject other codes. Calculate ciphertext capacity under the [specified input limit](https://github.com/anomalyco/blood/blob/fe71aaefeb53982af2dd4b32ceaf81782250203c/pkg/tls/specs/record_spec.blood). | [Extracted Vulti declarations](cic/tls.py), including the local constants. |
| [4 Vulti and transport helpers](cic/evidence/vulti.log) | Autolock after 900,000 ms or 1,500,000 ms with a prompt, suppressed during a flow. Recovery IDs 4 and 5. Nonnegative elapsed time for WireGuard. QUIC AES schedule length 176 or 240 for keys of 16 or 32 bytes. | [Contracts and extraction](cic/stage.py). The timer proof does not show that callers run the timer. The AES proof covers allocation size only. |
| [2 device helpers](cic/evidence/extra.log) | Cosigner IDs 6–15. Given distinct device IDs from 1–3, select the remaining ID. | [Copied function bodies](cic/extra.py). Does not authenticate devices. |
| [Vault slot sizing](cic/evidence/sealed_len.log) | For plaintext lengths up to u32 maximum, storage is 40 bytes plus the 4,096-byte rounding of payload and four-byte prefix. | Namespace qualifier on the overhead constant removed in the staged copy. Does not prove indistinguishability. |
| [Backup JSON number guard](cic/evidence/no_room.log) | For all u64 accumulators and decimal digits, detect whether appending the digit would exceed u64. | Checks the guard in actlog/sjson. Parser callers must supply digits. |
| [Standard library and clocks](cic/evidence/time.log) | Checked and saturating u64 addition, sync advancement, merge increments and WireGuard deadlines. | [Specs](cic/time/specs/) and [hand proof](cic/time/proofs/arith.proof). All four callee edges proved, against the standard library of the proof branch, not that of the compiler that builds the product. The stager requires identical merge helpers in merge, sync and vault. |
| [Crypto and identity](cic/crypto/README.md) | Nine checks including pairing purpose conversion, SSH controls, passkey sizes, TOTP decoding and key migration choice. | Passkey credential ID length uses a projection. |
| [ML-KEM decompression](cic/evidence/decode.log) | Rounding matches integer division for widths 1, 4 and 10 with input below 2 to the power of the width. | [Proof](cic/decode/stage.py) of the wrapping implementation. Excludes other polynomial operations. |
| [Pairing whitespace](cic/evidence/pairtext.log) | Exact accepted code points for every u32, including both rejection paths that needed manual tactics. | [Classifier only](cic/pairtext/stage.py). |
| [XChaCha framing](cic/evidence/framing.log) | The size and capacity checks before key derivation, and the error they select. | [Preflight prefixes](cic/framing/stage.py) with slice lengths as parameters. Nothing after those checks is covered: not the returned length, the cipher, the tag or the wipe. |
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

The scripts take the compiler and every path from the environment ([env.sh](env.sh)); none looks in a home folder or compares a build hash, which differs by platform. They were run on Linux x86-64 and written for macOS as well. From the repository root:

```sh
# blood on PATH: the version in ../BLOOD_VERSION (VB_BLOOD=<version> to try another)
export BLOOD_NET=/path/to/blood-0.0.23/blood        # the network packages' compiler (VB_BLOOD_NET to try another)
export BLOOD_SRC=/path/to/clone/of/anomalyco/blood  # holds 0d07ddcf, f3fc22cb and fe71aaef (feat/formal-verify)
export VULTI_RUST=/path/to/clone/of/vultisig/vulti  # holds 3f6bfc16; regeneration only
python3 -B verification/evidence.py fetch            # the certificates, from the branch vulti-evidence
python3 -B verification/check-evidence.py
python3 -B verification/stagers.py                  # every proof's stager against this tree; no prover; seconds
./verification/cic/run.sh --replay > replay.log
python3 -B verification/check-evidence.py --replay-log replay.log
./verification/cic/run.sh > rebuild.log
python3 -B verification/check-evidence.py --rebuild-log rebuild.log
./verification/run.sh
./verification/cic/history/test.sh .
./verification/cic/storage/test.sh .
./verification/end-to-end.sh > workflows.log
python3 -B verification/check-evidence.py --workflow-log workflows.log
./verification/red-before.sh
PATH="$(dirname "$BLOOD_NET"):$PATH" ./verification/network/full.sh
./verification/build-seam.sh   # macOS linkage
```

The [transport audit](reference/transport/) compares certified declarations with upstream. Full generation reads the original TLS Git revision and cached bquic declaration hashes. Set `BQUIC_SRC` to a checkout at fe89e484 for a fresh bquic comparison. Set `UPSTREAM_TREES` to the [five original trees](cic/handshake/README.md#reproduce) to recompute the handshake manifest and supply bquic together. Run `./verification/reference/transport.sh` to repeat just this audit.

Full generation needs the checksum-pinned iroh-relay 1.7.0 Cargo archive in the registry cache or at `IROH_RELAY_CRATE`. Run `sh verification/cic/iroh_port/test.sh .` for the separate relay tests. Full generation requires Python 3.11+, Rust, Vulti Git objects at the harness pin and a populated offline Cargo cache for the locked Rust dependencies. Replay builds the independent checker from the pinned Blood Git revision in `BLOOD_SRC` using the bootstrap compiler, then reads the stored bundles. It does not need the Rust or Swift originals. After rebuilding, run [test-reference.sh](cic/toolchain/test-reference.sh) with the printed build directory. It requires rejection of a widened bitmap offset and a cosigner predicate that incorrectly excludes the upper endpoint from the Rust reference.

[Two negative controls](cic/toolchain/port-drift.log) deliberately restore the repeated login response and remove the retirement guard from the backup apply projection. Both fail under the original contracts. Run `./verification/cic/toolchain/test-port-drift.sh "$build"` to repeat them.

The signed producer regression runs with `./verification/cic/toolchain/test-signed.sh "$build"` after a full build. Additional checks include `python3 -B verification/cic/rounding/compare.py`, `python3 -B verification/cic/share_port/compare.py .`, `sh verification/cic/tls_wire/test.sh .`, `./verification/cic/quic_wire/test.sh .` with Blood 0.0.23 and `./verification/cic/bulk_port/check-lean.sh .` with Lean 4.21.

The [UI suite](cic/concurrent/README.md) documents the exact Blood 0.0.25 compiler and UI standard library revisions for `./verification/ui.sh`. The [tactic regression](cic/toolchain/test-contradiction.sh) takes the full proof build directory as its argument. It checks both the valid decoy theorem and the rejection of an invalid ordinary-session variant.

The workflow command also needs Blood 0.0.23 in `BLOOD_NET` for the network packages. The XChaCha model reads a digest-pinned RustCrypto test file from Cargo's cache or `XCHACHA_VECTORS`. The ACVP and Wycheproof scripts fetch missing pinned public vectors. Supply populated `ACVP_DIR` and `WYCHEPROOF_DIR` to run offline. The combined runner disables verdict caching and checks each suite's exact pass count.

The certificates (`.bproof`, 96 files, 125 MB) are not in this tree. They are one archive of 3.6 MB on the branch `vulti-evidence`; [evidence.py](evidence.py) fetches it, refuses an archive whose SHA-256 is not the one in [evidence.sha256](evidence.sha256), and writes each certificate beside its log only if it is the one [inputs.json](inputs.json) names. After a regeneration, `evidence.py pack` makes the archive anew.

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
