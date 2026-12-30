# Packed TOTP multiply: the inner loop equals its eight rounds written out

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** `packed`: the eight-round inner loop cut from `gf_mul_all` in `blood/totp/totp.blood` (vault and sync copies the same text). Its postcondition is the eight rounds written out by hand. The Rust enters only in `Bulk.lean`, as a hand-typed unrolling of `gf_mul`.
- **Shows:** The loop returns the written-out expression for every word and byte. Separately, and not in any Blood certificate, Lean shows that a hand-typed `packed` equals eight hand-typed scalar lanes.
- **Assumes:** That the Lean `packed` is the Blood postcondition and the Lean `rust` is the Rust `gf_mul`: by reading only, checked by no tool. The Lean checks use `Lean.ofReduceBool`, so they trust Lean's compiled evaluator as well as its kernel.
- **Does not show:** That `gf_mul_all` equals bytewise `gf_mul`: the outer loop, loads, stores and the partial tail are outside.
<!-- scope:end -->

The [production implementation](../../../blood/totp/totp.blood#L296) multiplies up to eight bytes by a single multiplier at once. Two proof systems check two separate statements; the step that joins them (the Lean `packed` is the Blood postcondition, the Lean `rust` is the Rust `gf_mul`) is by reading.

## Blood pCIC

[Staging](stage.py) copies the actual accumulator initialization and eight-round loop into a scalar function on an arbitrary u64 word and u8 multiplier, retaining the two masks and wrapping mode. It checks identical definitions in the vault and sync copies. Blood cannot lower the nested loops of the entire slice function. The projection omits the outer block loop, loads and writes.

* [Loop correctness](proofs/packed.proof) establishes the [unrolled postcondition](specs/bulk_spec.blood) for every input. The invariant covers the remaining rounds from each intermediate accumulator, word and bit index. All six goals closed, including termination and arithmetic safety.
* [Extraction](proofs/lanes.proof) proves that shifting by k and masking with 255 is division by 2^k followed by remainder modulo 256.
* The lane theorem recovers any byte packed between arbitrary lower and upper fields. For every offset k and low field less than 2^k, OR of that low field with `(byte + 256 × high) × 2^k`, shifted back and masked, yields `byte`. This includes k = 0, 8, …, 56.

See the [proof log](evidence/bulk_port.log) and [strict replay](evidence/bulk_port.recheck). The Blood certificate contains one total contract and two named theorems.

## Separate bit-vector correspondence

The Blood tactic parser in this build has no bit-vector decision tactic. [Bulk.lean](Bulk.lean) uses Lean 4.21.0's `bv_decide` separately. For all 2^64 possible packed words and 256 multipliers, `allLanes` proves the packed recurrence equals the little-endian packing of eight independent scalar results. The `packing` theorem proves that extracting each of the eight positions after packing arbitrary bytes returns its corresponding input. These proofs account for carries across byte boundaries and truncation to fixed widths. The [Lean receipt](evidence/lean.log) reports the axioms, including `Lean.ofReduceBool` for native reduction. The Blood certificate does not contain these two Lean proofs. As a negative control, replacing the reduction constant 27 with 26 in a temporary packed model caused the lane correspondence theorem to fail.

The scalar model unrolls [Rust gf_mul](https://github.com/vultisig/vulti/blob/3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8/crates/vulti-core/src/totp.rs#L337-L346) at the TOTP harness pin. The packed model mirrors the Blood postcondition. Both omit updates after the final accumulator assignment that cannot affect the returned value. The manual translation and its correspondence to source semantics remain trusted. Staging checks hashes of the original functions, postcondition and Lean file against the reviewed tuple. The [scalar Blood suite](../gf256/README.md) provides independent proofs and compiled Rust comparisons.

These results leave the outer slice traversal, arbitrary buffer lengths, partial-tail memory operations, compiler behavior, secret erasure and timing outside the proofs.

## Run

Use the [parent proof tools](../run.sh) with the mask-bound producer and unmodified checker. The pinned Git object must exist under `VULTI_RUST` for rebuild and the separate Lean check.

```sh
verification/cic/bulk_port/run.sh "$BLOOD_BUILD_ROOT" .
verification/cic/bulk_port/run.sh "$BLOOD_BUILD_ROOT" . --replay
verification/cic/bulk_port/check-lean.sh .
```

Standalone replay needs only the checker and saved bundle. The final command uses the Elan toolchain `leanprover/lean4:v4.21.0`.
