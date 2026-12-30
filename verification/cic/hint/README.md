# ML-DSA UseHint against portable libcrux 0.0.12

[Staging](stage.py) cuts each implementation immediately after decomposition. It requires the same continuation in six Blood copies and reads the guard and active parameter branch from the [checksum-locked Rust archive](../../reference/mldsa.py). The Rust projection retains the addition and subtraction of the hint. Blood adds or subtracts the literal one.

For **every high limb from 0 through 15, every signed 32-bit low limb and both hint bits**, the [checked comparison](evidence/hint.log) proves that the results differ by zero. Both callees are proved in the same run. With no hint the high limb is unchanged. A set hint increments it modulo 16 for a positive low limb and decrements it modulo 16 otherwise. The contract separates endpoints to expose both wrap cases to proof search.

The [Decompose proofs](../decompose/) establish equal input limbs in this domain for every canonical residue. Connecting these two sets of certificates is a manual composition step. The [native comparison](../rounding/compare.py) additionally calls the original complete functions on all 16,760,834 input pairs, with [results here](../rounding/compare.log). Neither result covers other parameter sets or the signing and verification routines.

The [producer patch](../toolchain/signed-compare.patch) lowers signed comparisons to the existing reflected integer comparators, carries the corresponding arithmetic constraints on each branch, and uses the configured expression budget. Those branch constraints are part of the trusted translation. [Regression tests](../toolchain/test-signed.sh) check a three-way signed comparison and require rejection of a contract that misses one positive value. Replay uses the unmodified checker.
