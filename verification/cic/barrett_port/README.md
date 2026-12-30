# Barrett reduction: the Blood formula and libcrux's, which are the same formula

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** `reduce32`, `caddq`, `freeze`, cut from `blood/mldsa/field.blood` (six copies the same text). The Rust side is the two right-hand sides of `barrett_reduce_element`, read by regular expression from the checksum-pinned libcrux-ml-dsa 0.0.12 and compiled as Blood.
- **Shows:** For `a <= 2143289343` both give the same value in [-6283009, 6283008]; `caddq` and `freeze` land in [0, q) on that domain.
- **Assumes:** `a <= 2143289343`: where neither overflows. The two sides are one expression under different names. The signed rules of the prover patches.
- **Does not show:** That the result is congruent to the input modulo q, inputs above the bound, callers, or compiled code.
<!-- scope:end -->

For every signed 32-bit input at most 2,143,289,343, the [certificate](evidence/barrett_port.log) establishes the following results.

* The extracted Blood `reduce32` and the pinned portable libcrux-ml-dsa 0.0.12 expression each return a value in [−6,283,009, 6,283,008]. The Blood body and the libcrux body are the same two-line formula; a function holding both copies returns equal values on this domain.
* For −8,380,417 < x < 8,380,417, `caddq` returns a value in [0, 8,380,417). The [proof](barrett.proof) splits on the arithmetic sign shift. The extracted `freeze` satisfies that same output bound by composition.

The previous lower bound missed −2,143,289,344. At that input the quotient is −255 and the output is −6,283,009. The next input gives −6,283,008. This is outside the symmetric bound of 2,143,289,343 on the input in the upstream hax annotation. We extend the Rust expression to Blood's stated domain. The largest input attains the upper bound. The [native comparison](../rounding/compare.py) executes both originals at both ends of all 512 quotient intervals.

[Staging](stage.py) checks six copies and takes the two right-hand sides from the pinned Rust source. The domain split uses mathematical integer arithmetic in specifications. Translation, inlining and compiler lowering are trusted. The canonical range check alone does not prove modular congruence of `freeze` or any caller property. Rebuild with the signed-mask producer from [run.sh](../run.sh) and replay with the stock checker.
