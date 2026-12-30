# ML-KEM signed coefficient to unsigned representative

For every input from −3,328 through 3,328, the [complete Blood function](../../../blood/mlkem/field.blood#L68) returns a u64 below 3,329. The [comparison](stage.py) inlines the production calculation and a translated libcrux-ml-kem 0.0.12 lane. They yield the same unsigned value. The Rust lane returns the input for nonnegative values and adds 3,329 for negative values. Both conversions must discharge a nonnegative-input obligation. The [proof](canon.proof) establishes that shifting the widened input by 31 gives the same quotient as shifting the original by 15.

The [stager](stage.py) checks six production copies and uses the [wire suite](../kem_port/stage.py) to check the Rust source, shift and modulus. The lane translation, extraction and lowering remain trusted. No conclusion about a caller satisfying the input bounds follows from this proof.

## A signed precondition that lost half its inputs

The old producer accepted a false claim that the identity function on this interval always returns a nonnegative value. It elaborated the lower bound `0 - 3328` using saturating natural subtraction, then converted zero to a signed integer. The kernel checked a narrower statement. The [elaboration patch](../toolchain/elab-signed.patch) interprets untyped sums, differences and products in signed context before subtraction. The [cast patch](../toolchain/lower-signed.patch) binds the unsigned result to the source integer after requiring nonnegativity for signed widening to unsigned.

The [separate theorem](evidence/canon_port.log) checks that all three preconditions include both endpoints and that the production contract includes zero. The [negative controls](../toolchain/test-signed.sh) require rejection of the false nonnegativity claim and of a cast whose input can be negative. They inspect the failing obligation for signed subtraction. The [strict checker](evidence/canon_port.recheck) is built before either producer change. Earlier suites retain their original producers. These witnesses apply only to this bundle.

Rebuild using the final producer from [run.sh](../run.sh). Run `sh verification/cic/canon_port/run.sh "$build" . --replay` to recheck the saved results.
