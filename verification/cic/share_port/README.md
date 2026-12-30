# Share interpolation: two fold terms built by the stager

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Two terms over abstract scalar and point operations, both built by one stager function. Only the per-step operands are read from the sources, by regular expression (`group.rs` at 3f6bfc16 and `lagrange_*.blood`). 59 Blood declarations and three Rust files are pinned by SHA-256.
- **Shows:** The two terms are equal for every length: skipping the own ID against filtering it out, with the extracted operands in the extracted order.
- **Assumes:** The same `mul`, `sub`, `inverse`, `add`, `times`, the same IDs, points and iteration order on both sides, and that both loops have the shape the stager wrote. No ID check and no zero denominator fails.
- **Does not show:** That the Blood and Rust field or curve arithmetic agree, that the error paths agree, or anything about `seal/pq_share.blood`.
<!-- scope:end -->

The certificate shows that two fold terms written by the stager, whose per-step operands are read from the Rust and Blood sources by regular expression, are equal for every length when all scalar and point operations are the same abstract functions on both sides. On admitted inputs with shared scalar and point operations, they produce the same coefficient, recover the same weighted point in unlock, and evaluate the same verification share at a new device ID. [The proof log](evidence/share_port.log) records 11 discharged goals across two total contracts and eight additional theorems.

## Corpus

[Staging](stage.py) checks both harness pins and reads these three originals directly from the Git object at commit `3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8`.

* [group.rs](https://github.com/vultisig/vulti/blob/3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8/crates/vulti-core/src/group.rs#L42-L85) supplies the two coefficient formulas.
* [unlock.rs](https://github.com/vultisig/vulti/blob/3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8/crates/vulti-core/src/unlock.rs#L121-L149) combines the accepted partial points.
* [sharing.rs](https://github.com/vultisig/vulti/blob/3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8/crates/vulti-core/src/sharing.rs#L104-L124) evaluates a verification share.

The [Blood declaration hashes](declarations.sha256) pin 27 coefficient source blocks, 27 verification-share functions and five combine functions. After normalizing curve and package names, staging also requires identical logic within each family. Representative sources are [lagrange_p384.blood](../../../blood/shares/lagrange_p384.blood), [sharing_p384.blood](../../../blood/shares/sharing_p384.blood#L172) and [unlock_p384.blood](../../../blood/unlock/unlock_p384.blood#L72).

## Claims and limits

The [projected functions](projections.blood) and [Rust-derived postconditions](specs/share_spec.blood) compare both factors for all byte IDs, including self-skip. A bias of 256 represents signed differences without underflow. A skipped factor is represented by one plus that bias. This integer encoding only checks which operands are selected and their order.

For the full arithmetic model, staging extracts each factor from the original Rust and Blood expressions. The generated pCIC statements quantify over common, arbitrary implementations of the operations. Natural numbers serve as opaque labels for values. No field identities are assumed. A [fold induction](proofs/fold.proof) lifts the per-step equality to any length. The generated proof, pinned by its [digest](interpolation.sha256), covers the following results.

* `zero_num`, `zero_den`, `at_num` and `at_den` identify the four accumulated products. Rust filtering and Blood's guarded update skip exactly the participant being weighted.
* `zero_coefficient` and `at_coefficient` compare the entire multiplication by the inverse of the denominator.
* `combine` and `verification_share_at` substitute those proven coefficients into the two ordered point sums, including the common final conversion.

In a disposable copy, reversing the subtraction in the zero-point denominator left `zero_den`, `zero_coefficient` and `combine` open. No certificate was emitted.

These are equalities between two terms built by the stager; that the terms follow the sources rests on the regular expressions, the hash pins and reading. The source translation is trusted. The operations for scalar conversion, subtraction, multiplication, inversion, point scaling, addition and public conversion must agree between implementations. The accepted prefix, ID order and associated points must be the same. Successful input validation, proof admission, nonzero denominators, map ordering and indexing are outside these claims. See [ID admission](../ids/README.md) and [unlock control](../pair_port/README.md) for separate models. There is no claim here about the independent batch inversion in `seal/pq_share.blood`, compiler behavior, timing or secret erasure.

## Reproduction

From the Blood checkout, use the [proof toolchain](../run.sh). Set `VULTI_RUST` to the upstream clone.

```sh
verification/cic/share_port/run.sh "$BLOOD_BUILD_ROOT" .
verification/cic/share_port/run.sh "$BLOOD_BUILD_ROOT" . --replay
python3 verification/cic/share_port/compare.py
```

The first command audits source and rebuilds against the locked specification. The second checks the saved certificate alone. Both require all ten named claims to pass [strict replay](evidence/share_port.recheck).

The optional [native comparison](compare.py) compiles the pinned Rust group module unchanged with a minimal local error enum and the harness's cached curve dependencies. It calls the real Blood coefficient helpers through their package adapters. [All 174 results matched](evidence/compare.log), including 21 BadDeviceId errors. The cases cover Ed25519, P-256 and P-384, singleton and 255-member sets, unsorted IDs, word boundaries, repeated IDs, absent IDs and zero IDs. This finite check compares scalar bytes and errors, independently of the symbolic model.
