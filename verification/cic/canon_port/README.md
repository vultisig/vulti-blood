# ML-KEM `canon` on -3,328..3,328: the Blood function and a one-line formula for one libcrux lane

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** `canon`, cut whole from `blood/mlkem/field.blood` (six copies the same text, pinned by SHA-256). And one line written by the stager, `a + ((a >> 15) & 3329)`, for one scalar lane of libcrux-ml-kem 0.0.12's `to_unsigned_representative`; only the shift count and the modulus are read from the Rust.
- **Shows:** For -3328 <= a <= 3328 `canon` returns a value below 3329 without casting a negative, and equals the formula.
- **Assumes:** The range, which is also libcrux's own stated requirement. That the one-line formula is what the libcrux lane does. The rules of `elab-signed.patch` and `lower-signed.patch` and the earlier signed patches. A witness theorem shows the precondition holds at -3328, 0 and 3328, so it is not empty and its lower bound is not read as 0.
- **Does not show:** That callers pass values in the range (`poly.blood` calls it on coefficients); the libcrux vector code; compiled code or timing.
<!-- scope:end -->

For every input from −3,328 through 3,328, the [complete Blood function](../../../blood/mlkem/field.blood#L68) returns a u64 below 3,329. The [comparison](stage.py) inlines the production calculation and a one-line formula for one libcrux-ml-kem 0.0.12 lane, written by the stager (only the shift count and the modulus are read from the Rust). They yield the same unsigned value. The Rust lane returns the input for nonnegative values and adds 3,329 for negative values. Both conversions must discharge a nonnegative-input obligation. The [proof](canon.proof) establishes that shifting the widened input by 31 gives the same quotient as shifting the original by 15.

The [stager](stage.py) checks six production copies and uses the [wire suite](../kem_port/stage.py) to check the Rust source, shift and modulus. The lane translation, extraction and lowering remain trusted. No conclusion about a caller satisfying the input bounds follows from this proof.

## A signed precondition that lost half its inputs

Under the old producer the precondition `a >= 0 - 3328` was read as `a >= 0`, so a claim that the identity function on this interval is nonnegative would have been provable. No log of that run is kept; the control log shows the patched producer leaving it open. It elaborated the lower bound `0 - 3328` using saturating natural subtraction, then converted zero to a signed integer. The kernel checked a narrower statement. The [elaboration patch](../toolchain/elab-signed.patch) interprets untyped sums, differences and products in signed context before subtraction. The [cast patch](../toolchain/lower-signed.patch) binds the unsigned result to the source integer after requiring nonnegativity for signed widening to unsigned.

The [separate theorem](evidence/canon_port.log) checks that all three preconditions include both endpoints and that the production contract includes zero. The [negative controls](../toolchain/test-signed.sh) require rejection of the false nonnegativity claim and of a cast whose input can be negative. They inspect the failing obligation for signed subtraction. The [strict checker](evidence/canon_port.recheck) is built before either producer change. Earlier suites retain their original producers. These witnesses apply only to this bundle.

Rebuild using the final producer from [run.sh](../run.sh). Run `sh verification/cic/canon_port/run.sh "$build" . --replay` to recheck the saved results.
