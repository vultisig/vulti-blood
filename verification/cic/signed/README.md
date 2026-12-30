# Power2Round on canonical inputs: the Blood function and expressions read from libcrux

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** `power2round`, cut from `blood/mldsa/field.blood` (pinned by SHA-256 in six copies). And `rust_power`, assembled from three right-hand sides read by regular expression from libcrux 0.0.12 (file pinned).
- **Shows:** For 0 <= a < 8,380,417 both return the same high and low parts, with a = high*8192 + low.
- **Assumes:** `a >= 0 && a < 8380417`. For a negative input the Rust first adds the modulus and the Blood function does not, so they differ there; the precondition leaves those inputs out. The signed rules of `signed.patch`.
- **Does not show:** That callers pass canonical coefficients; key generation; compiled code or timing.
<!-- scope:end -->

For each canonical coefficient from 0 through 8,380,416, [the extracted Blood implementation](../../../blood/mldsa/field.blood#L209) and a translation of the portable libcrux-ml-dsa 0.0.12 routine return the same high and low integers for 0 <= a < q (for a negative input the Rust normalizes first and Blood does not; the precondition leaves that case out) after accounting for opposite tuple orders. The [three total contracts](signed_spec.blood) have [41 proof obligations](evidence/signed.log) including 36 arithmetic safety conditions and both call preconditions. [Strict replay](evidence/signed.recheck) uses the original Blood checker.

* The production function retains its signed types, shifts, tuple, evaluation order and wrapping annotation. Its high output is between 0 and 1,023. Its low output is strictly above −4,096 and at most 4,096. The high output times 8,192 plus the low output recovers the input.
* The [reference target](stage.py) keeps Rust's initial modular normalization, subtract-before-add order and low-first tuple. It satisfies the same decomposition property. All intermediate signed results fit, including when the input is zero.
* The comparison calls both functions with the same input and proves that subtracting the corresponding components returns two zeros. Both callees have proofs in this bundle.

The [rounding stager](../rounding/stage.py) checks the original Cargo archive, arithmetic file digest, parameters, formula excerpts and six copies of the port. The Rust translation remains a human-reviewed step. A separate [native comparison](../rounding/compare.log) enumerates both output limbs of both rounding functions. The [signed Decompose comparison](../decompose/) uses the same producer and [Rust expression extractor](../../reference/mldsa.py).

## Producer and trust boundary

[The patch](../toolchain/signed.patch) extends the experimental BIR producer. It emits signed lower and upper bounds for arithmetic, including wrapping operations, and refuses to discharge the contract if a bound fails. Thus results apply where no wrap occurs. It handles in-range constant shifts. Arithmetic right shift by k introduces a universally quantified integer q constrained by q·2ᵏ ≤ x < (q+1)·2ᵏ. The same quotient relation gives the remainder for contiguous low-bit masks. For other positive masks it requires a separate proof that the left operand is −1 or 0. The producer also supports nonnegative division by positive divisors with explicit domain checks, and only prunes a reflexive true branch after emitting its condition as a proof obligation. Signed tuple projections are reduced before arithmetic reflection.

This extends the trusted BIR translation. The kernel verifies the generated statements, including the safety obligations. It does not verify the translation itself or machine code. The prover does not support unrestricted signed bitwise operations, variable shifts or general modular overflow.

Run `verification/cic/signed/run.sh "$build" .` using the final build printed by [the parent runner](../run.sh). The [regression script](../toolchain/test-signed.sh) takes the same build directory. It checks valid contracts and requires false shift, sign-mask, residue and overflowing increment claims to leave open goals without producing a certificate.
