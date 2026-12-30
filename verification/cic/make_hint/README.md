# ML-DSA MakeHint: the Blood function and a hand translation of libcrux, on five input regions

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** `make_hint`, cut from `blood/mldsa/field.blood` (six copies must be the same text; no hash pin). And `compute_one_hint`: libcrux-ml-dsa 0.0.12's decision translated by hand into early returns, with gamma2 fixed to 261,888; the stager checks that the Rust body is the expected five lines in a checksum-pinned crate.
- **Shows:** On each of five regions of the low limb, both return the same stated constant, 0 or 1, without signed overflow in the Blood arithmetic.
- **Assumes:** High limb 0 to 15 and the low limb in one of the five regions. That the hand translation says what the Rust does. That the patched lowering of signed OR, AND, XOR, shifts and comparisons (`signed.patch`, `signed-mask.patch`, `signed-compare.patch`) is right: those patches add facts to the statement being proved, and the checker cannot see an error in them.
- **Does not show:** That the signer calls `make_hint` within these bounds; gamma2 = 95,232; anything about signing, timing or compiled code.
<!-- scope:end -->

The six Blood copies, required to be the same text but not pinned by hash, have the same [branchless implementation](../../../blood/mldsa/field.blood#L244). The [stager](stage.py) copies that function and its parameters. It checks the exact portable libcrux-ml-dsa 0.0.12 `compute_one_hint` decision in the [locked Rust source](../../reference/mldsa.py), then translates the short-circuit tests to early returns. Each bundle shows that both functions return the same stated constant on that region.

For every high limb from 0 to 15 the covered low interval is **−2,147,221,759 through 2,147,221,759 inclusive**. These bounds keep the intermediate addition, subtraction and negation in range for γ₂ = 261,888. The propositions use mathematical integers. No theorem here proves that the signer always meets the preconditions.

| Low limb | High limb | Result |
| --- | --- | --- |
| [Below −γ₂](evidence/make_hint_under.log) | Any in range | 1 |
| [Exactly −γ₂](evidence/make_hint_edge_zero.log) | 0 | 0 |
| [Exactly −γ₂](evidence/make_hint_edge_set.log) | 1 through 15 | 1 |
| [Above −γ₂ through γ₂](evidence/make_hint_inside.log) | Any in range | 0 |
| [Above γ₂](evidence/make_hint_over.log) | Any in range | 1 |

## Signed operations

The [producer patch](../toolchain/signed-mask.patch) decomposes signed integers into the sign coefficient (−1 or 0) and the remaining unsigned bits. OR takes the minimum of the two sign coefficients. For payloads a and b, the producer allows every result between max(a,b) and a+b that fits the payload width. This includes the exact OR. The verifier must therefore close the goal even with that uncertainty. The generated proofs derive the particular sign and mask values needed at each stage. Nonliteral AND requires both operands to be 0 or −1. XOR requires an all-ones right operand. These restrictions generate separate obligations.

The unmodified checker replays the resulting pCIC terms. Translation to those terms, including the OR bounds and representation of signed shifts, is trusted. [Regression tests](../toolchain/test-signed.sh) include deliberately invalid contracts for all three operations. The [native comparison](../rounding/compare.py) checks all 16 high values against compiled Rust for every low value from −523,776 to 523,776 and both outer endpoints of the proved interval. The [16,760,880 comparisons](../rounding/compare.log) exercise one Blood package. They do not establish full signing, constant-time behavior or correctness of generated machine code.
