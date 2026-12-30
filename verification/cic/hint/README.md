# ML-DSA UseHint: the step after Decompose, hint 0 or 1

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** The body of `use_hint` after its call of `decompose`, cut from `blood/mldsa/field.blood`, and the matching arm of libcrux `use_one_hint`, read from the checksum-pinned crate. Both take the two limbs as free parameters.
- **Shows:** For a high limb 0 to 15, any low limb and hint 0 or 1, both return the same value in 0 to 15.
- **Assumes:** `hint` is 0 or 1. For another value they differ (Rust adds the hint, Blood adds 1); the precondition leaves those out. That both receive the same limbs is taken from the decompose bundle by hand.
- **Does not show:** `use_hint` as a whole, that callers pass only 0 or 1, gamma2 = 95,232.
<!-- scope:end -->

[Staging](stage.py) cuts each implementation immediately after decomposition. It requires the same continuation in six Blood copies and reads the guard and active parameter branch from the [checksum-locked Rust archive](../../reference/mldsa.py). The Rust projection retains the addition and subtraction of the hint. Blood adds or subtracts the literal one.

For **every high limb from 0 through 15, every signed 32-bit low limb and both hint bits**, the [checked comparison](evidence/hint.log) proves that the results differ by zero. Both callees are proved in the same run. With no hint the high limb is unchanged. A set hint increments it modulo 16 for a positive low limb and decrements it modulo 16 otherwise. The contract separates endpoints to expose both wrap cases to proof search.

The [Decompose proofs](../decompose/) establish equal input limbs in this domain for every canonical residue. Connecting these two sets of certificates is a manual composition step. The [native comparison](../rounding/compare.py) additionally calls the original complete functions on all 16,760,834 input pairs, with [results here](../rounding/compare.log). Neither result covers other parameter sets or the signing and verification routines.

The [producer patch](../toolchain/signed-compare.patch) lowers signed comparisons to the existing reflected integer comparators, carries the corresponding arithmetic constraints on each branch, and uses the configured expression budget. Those branch constraints are part of the trusted translation. [Regression tests](../toolchain/test-signed.sh) check a three-way signed comparison and require rejection of a contract that misses one positive value. Replay uses the unmodified checker.
