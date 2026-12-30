# ML-DSA rounding on canonical residues

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Six unsigned one-line functions written in `stage.py`. Neither the shipped `power2round` and `decompose` nor libcrux's are the proof's object; both are pinned by SHA-256 (six Blood copies, libcrux `arithmetic.rs`).
- **Shows:** The six arithmetic identities hold for every canonical residue.
- **Assumes:** That the unsigned restatement matches the signed shipped code (shifts as divisions, the bias). The README calls this manual. Inputs below the modulus.
- **Does not show:** The 95,232 branch of `decompose`, non-canonical inputs, or agreement with libcrux by proof. `compare.py` is the evidence for that: all 8,380,417 residues, both functions, against libcrux-ml-dsa 0.0.12, through a copy of the shipped package.
<!-- scope:end -->

The six Blood contracts check a shared arithmetic projection of the portable
libcrux-ml-dsa 0.0.12 and Blood routines for every integer input from 0 through
8,380,416. The separate native test calls both implementations directly.

* `power_high` and `power_low` identify the quotient and remainder of
  `a + 4095` divided by 8192. The low output is biased by 4096, so its encoded
  value is the remainder plus one, in 1 through 8192.
* `rounded` shows that an unsigned restatement of the multiply and shift sequence computes
  `floor((a + 261887) / 523776)`. Two arithmetic lemmas factor this through
  `t = ceil(a / 128)`, bounded by 65472.
* `mask` proves the bitwise mask equals reduction modulo 16. The `high`
  projection uses its piecewise form on the proven quotient range 0 through
  16. The quotient wraps to zero precisely at and above 8,118,529.
* `low` biases the signed output by 261888. Subtracting the modulus if the
  unbiased intermediate exceeds 4190208 gives the ordinary remainder plus
  one below the wrap threshold and the offset from 8,118,529 above it.

The correspondence is manual. On canonical residues, Rust's input
normalization is the identity. Positive right shifts are integer division,
and the arithmetic sign mask for the correction selects either zero or Q.
The unsigned projections use those facts and move the bias before subtraction.
The kernel checks the projected operations and contracts. It does not check
the signed-language translation, compiler lowering, timing, other gamma values,
noncanonical inputs or complete ML-DSA operations.

Run `verification/cic/rounding/run.sh "$producer" . --check` from the project
root with the same toolchain as the ids suite. Rebuilding checks the harness
pin, cached Cargo archive against Cargo.lock, the portable arithmetic source,
parameters, and function hashes in all six Blood copies. Use `--replay` for
stock rechecking of just the saved bundle and `--record` to regenerate it.

Run `python3 verification/cic/rounding/compare.py` with Rust, Cargo's cached
dependencies and Blood for the independent native comparison in `compare.log`.
It reorders the original Rust limbs and compares all four signed limbs and both [UseHint](../hint/) outputs for
each residue against the mldsa package. The other copies are covered by source
hash checks only.

[Signed Power2Round](../signed/README.md) and [signed Decompose](../decompose/) check the original signed implementations against translations of the portable Rust operations. The manual projections in this bundle remain independent checks.
