# Signed ML-DSA Decompose equivalence

The [production function](../../../blood/mldsa/field.blood#L225) and the staged portable libcrux-ml-dsa 0.0.12 reference agree on both signed output components for every canonical residue with γ₂ = 261,888. The comparison accounts for Rust returning the low part first. This result is limited to the parameter value selected by the port.

The [stager](stage.py) keeps the original Blood function body, tuple, signed arithmetic and wrapping annotation. It takes the original Rust right-hand sides from the [locked Cargo archive](../../reference/mldsa.py), selects the corresponding parameter branch, and expands the compound subtraction. The reference's input normalization becomes a separate checked function. Each bundle proves that normalization preserves the input, checks both decompositions, and calls all three operations to show that the two component differences are zero.

| Input domain, inclusive | Contract on high h and low l | Evidence |
| --- | --- | --- |
| 0 | h = l = 0 follows from the ordinary decomposition bounds | [proof](zero.proof) · [receipt](evidence/decompose_zero.log) |
| 1 through 8,118,528 | 0 ≤ h < 16, −261,888 < l ≤ 261,888 and a = 523,776h + l | [proof](middle.proof) · [receipt](evidence/decompose_middle.log) |
| 8,118,529 through 8,380,416 | h = 0 and l = a − 8,380,417 | [proof](wrap.proof) · [receipt](evidence/decompose_wrap.log) |

The intervals are disjoint and cover 0 through q − 1. Zero has its own proof because the middle interval uses strict positivity of the first rounded quotient. At the upper transition the unmasked quotient becomes 16 and the low part needs the signed correction. Each interval checks 92 conditions, including 84 arithmetic safety checks, three call preconditions, a constant branch and four function postconditions. This gives 276 conditions across three bundles.

The [signed producer](../signed/README.md) and language adapter remain trusted. The original Rust expressions pass through a translation to Blood before checking. This does not verify either compiler, constant-time execution, other parameters, noncanonical inputs, the signature algorithm or its callers. [Exhaustive execution](../rounding/compare.log) separately compares the compiled implementations. The [earlier unsigned proof](../rounding/) checks a normalized arithmetic projection.

## Reproduction

From the repository root, use the build directory printed by the [parent runner](../run.sh) as `$build`. Generation checks source pins, six copies of the implementation and the local Cargo cache. Replay needs only the stock checker and saved evidence.

```sh
verification/cic/decompose/run.sh "$build" .
verification/cic/decompose/run.sh "$build" . --replay
```
