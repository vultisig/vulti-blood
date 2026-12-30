# ML-KEM: five expression fragments against libcrux right-hand sides

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Fragments cut from `blood/mlkem` with slice reads replaced by byte parameters: the 12-bit unpack and the range test of `check_ek`, the 4-bit pack and unpack, and the sign correction of `canon` before its last cast. The Rust expressions are read by regular expression from the checksum-pinned libcrux-ml-kem 0.0.12, with their casts deleted; the sign-correction formula is written by the stager.
- **Shows:** Each fragment equals the Rust right-hand side, for all bytes (4-bit pack: for nibbles).
- **Assumes:** `pack4`: both nibbles below 16. That deleting the Rust casts changes nothing. The narrowing rules of `signed-trunc.patch`.
- **Does not show:** `check_ek` as a whole, or that it accepts the keys Rust's `validate_public_key` accepts (Rust compares a reserialized key); the loops of the codecs; `canon` after its cast.
<!-- scope:end -->

[Five total Blood contracts](evidence/kem_port.log) compare five expression fragments of the ML-KEM-768 port with right-hand sides read from the portable implementation in libcrux-ml-kem 0.0.12. The proof covers 34 goals, including 23 arithmetic safety checks. [Strict replay](evidence/kem_port.recheck) checks each named contract.

## What the certificate establishes

* `unpack` checks the [encapsulation-key scan](../../../blood/mlkem/mlkem.blood#L11) on any three bytes. Both 12-bit coefficients match portable Rust's `deserialize_12_int`, including inputs above the modulus. The projection replaces three loads by independent bytes and returns both values. The proof handles the reversed OR operands, Rust's extra masks, and the width of each shifted result.
* `valid` calls that proven block decoder and checks the actual rejection condition. Starting with a true flag, the block passes exactly when both Rust-decoded coefficients are below 3,329. This is a local modulus test. Rust's `ind_cca::validate_public_key` instead compares an entire reserialized key. The equivalence to that full operation, the loop, key length check and seed bytes are outside this contract.
* `pack4` and `unpack4` check the [four-bit ciphertext packing and unpacking expressions](../../../blood/mlkem/poly.blood#L398) against a pair from Rust's `serialize_4_int` and `deserialize_4_int`. The encoder covers every ordered pair of nibbles and the decoder covers every byte. These operations sit between [compression](../universal_crypto/) and [decompression](../decode/). The two arithmetic stages are checked separately.
* `representative_delta` subtracts one portable Rust lane from the signed intermediate of [canon](../../../blood/mlkem/field.blood#L68). Blood widens to i32 before shifting by 31. Rust shifts the i16 lane by 15. Both then mask with 3,329 and add to the coefficient. The difference is zero for every signed 16-bit input. The precondition splits the domain by sign and excludes nothing. This comparison stops before Blood converts to u64. A canonical unsigned representative requires the caller's range of −3,328 through 3,328.

[The hand proofs](unpack.proof) use two kernel-checked finite lemmas about OR on byte and nibble fields. Each exhausts 4,096 pairs. The main three-byte contract applies these lemmas to symbolic inputs across all 16,777,216 possible triples.

## Source binding and trust

[Staging](stage.py) checks [Cargo.toml](../../../harness-mlkem/Cargo.toml), [Cargo.lock](../../../harness-mlkem/Cargo.lock), the cached crate checksum and four Rust file digests. It reads the Rust wire expressions, field modulus and sign shift from that archive. It checks declaration hashes in `mlkem`, `seal3`, `vault`, `vault3`, `sync` and `pairing`. One copy supplies the staged expressions.

The projection and Rust translation remain trusted. In particular, the Rust wire operations are translated to unsigned expressions over nonnegative values. The removed Rust i16 conversions apply to bytes and 12-bit results, which fit. The nibble pack omits two Rust u8 input conversions under its explicit bounds. The sign correction uses one lane of the vector operations. Blood's kernel checks the resulting statements at the BIR boundary. This leaves allocation, full buffers, other backends, compiled code, timing and complete KEM operations unverified here.

## Reproduction

Use the [parent runner's](../run.sh) signed-widening producer and stock checker. Rebuilding requires Python with `tomllib` and the cached Cargo archive. Replay only needs the checker and saved evidence.

```sh
verification/cic/kem_port/run.sh "$BLOOD_BUILD_ROOT" .
verification/cic/kem_port/run.sh "$BLOOD_BUILD_ROOT" . --replay
```
