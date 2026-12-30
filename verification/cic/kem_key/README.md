# ML-KEM-768 key check: two hand-written fold models agree; the length gate and byte reads of `check_ek`

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Two contracts on text cut from `check_ek` in `blood/mlkem/mlkem.blood`: the length gate, and the three byte reads with the index step. And twelve theorems over two folds written for the proof: a "port" fold (reject if a 12-bit value is 3329 or more) and a "rust" fold (reject unless the bytes equal the repacked reduced pair). The Rust side is transcribed by hand; the stager checks that substrings occur in order in the checksum-pinned crate.
- **Shows:** The two folds return the same value for every prefix, so for all 384 coefficient pairs. The gate is `len == 1184`; the reads are in bounds and the index advances by 3.
- **Assumes:** That each fold says what its program does (loop order, Rust's 24-byte chunks, whole-key comparison). `admission` puts the same length test on both sides and compares the suffix with itself; it adds nothing.
- **Does not show:** That `check_ek`'s loop is the port fold or that libcrux's `validate_public_key` is the rust fold. `evidence/compare.log` records a native run of both on 3,162,113 keys; that is a test.
<!-- scope:end -->

Blood pCIC proves the two **admission models** agree for arbitrary input across all 384 coefficient pairs. The [Blood implementation](../../../blood/mlkem/mlkem.blood#L11) scans for a 12-bit value at or above 3,329. The portable Rust implementation subtracts 3,329 once from every such value, serializes the result, appends the original 32-byte seed and compares the entire key. Both models admit exactly the 1,184-byte keys with all 768 coefficients below 3,329; that the two programs are these models is read, not proved. This statement concerns key format only.

## What the kernel checks

[The arithmetic proofs](key.proof) connect the portable Rust bit expressions to an arithmetic description of the wire format. Two coefficients x and y occupy three little-endian bytes. Their combined value is x + 4096 y. A byte triple in range is unique for that value. Separate results establish the decoder, conditional subtraction and encoder bounds.

[The generated statements](generated.proof) and their [generator](generate.py) describe four additional steps.

1. `pair` splits on each of the two conditional subtractions. If either fires, the packed value strictly decreases. Otherwise serialization reproduces it. Both scans preserve any prior rejection.
2. `bytes` proves this decision equivalence for three input bytes. It decomposes the middle byte into its two nibbles.
3. `prefix` lifts that step by induction to every prefix length, reading the three positions starting at 3k. `mlkem768` specializes the theorem to 384 pairs and an arbitrary key accessor. The two folds compare Blood's accumulated validity to agreement of all reserialized triples.
4. `admission` includes the 1,184-byte length gate and equality of the copied suffix, represented by one arbitrary natural. Rust takes an array of the correct length, so the model treats failed array admission as rejection.

The [stager](stage.py) also checks code excerpts from the Blood length gate and the individual reads and counter advance. The [companion proof](../kem_port/) compares the actual per-block coefficient extraction and modulus decision with the portable decoder. The [log](evidence/kem_key.log) and [strict replay](evidence/kem_key.recheck) report the targets in this bundle.

## Source binding and limits

The reference is the [harness](../../../harness/mlkem/Cargo.toml) dependency libcrux-ml-kem 0.0.12 with the mlkem768 feature. The Cargo archive SHA-256 is `2ed5284aca0564023fd37205b1becb103bfcd37ef6f6a220192d1b075a8e19b3`. Staging checks the dependency lock, portable arithmetic, decoding, encoding, validation and unchanged seed copy. The [shared source audit](../kem_port/stage.py) pins the Blood scanner in mlkem, pairing, seal3, sync, vault and vault3.

The translation from the source loops to mathematical folds is trusted. In particular it assumes the indicated contiguous traversal, common byte order and Rust serialization of blocks in their original order. The wire lemmas, source excerpts and fold proof are separately checked. This bundle does not verify extraction from Rust, compiler output, other vector backends or any secret-key operations.

## Native check and reproduction

[The native comparison](compare.rs) calls both full validators. [Results](evidence/compare.log) matched for every 12-bit value at every coefficient position with its neighbor set to 3,328 and the rest of the prefix zero. It also varied every seed byte on accepted and rejected prefixes, checked an all-ones prefix, and tested Blood lengths 0 through 2,368. This finite sweep covers 3,162,113 paired validations plus 2,369 Blood-only length checks.

Use the [parent proof tools](../run.sh) from the checkout. Rebuilding reads the cached Cargo archive. The optional comparison uses offline Cargo and the installed Blood compiler in a temporary workspace.

```sh
verification/cic/kem_key/run.sh "$BLOOD_BUILD_ROOT" .
verification/cic/kem_key/run.sh "$BLOOD_BUILD_ROOT" . --replay
verification/cic/kem_key/compare.sh
```
