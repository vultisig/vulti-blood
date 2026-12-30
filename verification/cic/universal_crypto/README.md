# ML-KEM-768 coefficient compression

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** `compress`, cut from `blood/mlkem/poly.blood`; the five other copies must be the same text.
- **Shows:** For every canonical coefficient and widths 1, 4 and 10, the multiply-and-shift equals rounding by integer division.
- **Assumes:** `x < 3329` and one of the three widths.
- **Does not show:** Other polynomial operations, or that inputs are canonical. Widths 5 and 11 are in `../widecodec`.
<!-- scope:end -->

Blood proved the [compression contract](specs/compress_spec.blood) for the actual scalar function in [mlkem/poly.blood](../../../blood/mlkem/poly.blood#L356). The proof quantifies over every canonical coefficient `0 ≤ x < 3329` and the three widths `d ∈ {1,4,10}` used for the message and ML-KEM-768 ciphertext encodings. For these inputs, the result equals

```text
floor((x × 2^d + 1664) / 3329) mod 2^d
```

The [staging code](stage.py) preserves the arithmetic expression and wrapping mode. It also requires byte-identical function definitions in the copies under vault, vault3, seal3, pairing and sync. One function theorem covers the extracted definition. It does not establish that the callers supply canonical coefficients, or that the rest of these packages implements ML-KEM correctly.

## Proof

The [handwritten proof](proofs/compress.proof) branches on the width and leaves the coefficient symbolic. It proves that the shift counts are in range and that every intermediate product and sum fits in 64 bits, then uses the kernel's arithmetic lemmas to remove the wrapping operations. A shared lemma proves the reciprocal multiplication and shift give the exact floor quotient for every numerator through 3,409,536, the maximum reached by the 10-bit path. A mask lemma turns the last bitwise operation into a remainder.

The initial proof repeated the quotient argument for each width and exceeded the kernel's 4,000,000-expression budget. Factoring the argument into a reusable lemma succeeded with the standard budget. Explicit disequality proofs close the width-1 branch. An experimental edit to the multiplier in a temporary copy caused all three rewrites to fail and no certificate was emitted. This shows the script is sensitive to implementation changes. It does not by itself demonstrate a behavioral difference.

## Replay

Use the experimental Blood build from [the parent runner](../run.sh) with the Vulti checkout. Both the clean proof build with the pinned contract and the standalone named replay passed.

```sh
verification/cic/universal_crypto/run.sh "$BLOOD_BUILD_ROOT" .
verification/cic/universal_crypto/run.sh "$BLOOD_BUILD_ROOT" . --replay
```

[Proof log](universal_crypto.log) · [Contract lock](universal_crypto.spec.lock) · [Bundle](universal_crypto.bproof) · [Strict replay](universal_crypto.recheck)

The standalone replay checks the stored proof independently of the source. The fresh build reconnects it to the current extracted function. Both rely on Blood's interim BIR translation and kernel. Neither certifies machine code, constant-time behavior or cryptographic strength. No verifier changes, added axioms or assumed callees were needed.

[Additional contracts](../widecodec/codec_spec.blood) extend both scalar directions to widths 5 and 11. [Reference comparison](../../reference/README.md) records the separate exhaustive execution against libcrux.
