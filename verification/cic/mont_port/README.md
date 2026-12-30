# ML-DSA Montgomery reduction

Blood shifts a difference. Portable libcrux-ml-dsa 0.0.12 subtracts two high words. The [three contracts](evidence/mont_port.log) prove equal signed results for every integer input with absolute value below 17,996,808,470,921,216.

[Staging](stage.py) checks six Blood copies, exposes the existing signed multiplier as a second result, and widens both outputs to i64. The reference translation masks the low 32 bits of a signed input in place of casting to u64 before masking. Its nonnegative product fits in i64. Staging checks the original expressions and constants in the locked Rust crate.

Each side satisfies `a = result × 2^32 + multiplier × 8380417`, with absolute result below 8,380,417 and a signed 32-bit multiplier. The [comparison proof](mont.proof) uses `58728449 × 8380417 − 114592 × 2^32 = 1` to show that the multipliers differ by a multiple of 2^32. Their bounds force equality, so the outputs coincide too.

The [producer extension](../toolchain/signed-trunc.patch) represents signed narrowing and wrapping signed multiplication up to 32 bits with a bounded signed residue and an integer carry. Widening preserves the signed value. The [independent checker](evidence/mont_port.recheck) is unchanged. The producer, translation and relation of the extra output to the production code remain trusted. The [compiled comparison](../rounding/compare.py) separately covers 4,190,217 sampled inputs. This proves no property of the entire transform or signature operation.
