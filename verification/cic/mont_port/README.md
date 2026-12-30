# Montgomery reduction: a staged variant of the Blood function and a hand transcription of libcrux

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** `mont_reduce`, cut from `blood/mldsa/field.blood` and then changed by the stager to return a second value and wider types, so the proved text is not the shipped text. And `rust_reduce`, libcrux's `montgomery_reduce_element` transcribed by hand; eight Rust lines and one constant must occur in the checksum-pinned crate.
- **Shows:** For inputs below 8,380,417 times 2^31 in size, both return r with a = r*2^32 + k*8,380,417 and |r| < 8,380,417, and the two r are equal.
- **Assumes:** The input range. That widening and exposing `t` do not change the function, and that the transcription matches the Rust. The signed narrowing and wrapping-multiply rules of `signed-trunc.patch`.
- **Does not show:** Anything outside the range, that callers stay in it, the NTT, or compiled code.
<!-- scope:end -->

Blood shifts a difference. Portable libcrux-ml-dsa 0.0.12 subtracts two high words. The [three contracts](evidence/mont_port.log) show that a staged variant of the Blood function (one more output, wider types) and a hand transcription of the libcrux routine return equal signed results for every integer input with absolute value below 17,996,808,470,921,216.

[Staging](stage.py) checks six Blood copies, exposes the existing signed multiplier as a second result, and widens both outputs to i64. The reference translation masks the low 32 bits of a signed input in place of casting to u64 before masking. Its nonnegative product fits in i64. Staging checks that eight Rust lines and the constant occur in the checksum-pinned crate; the reference in Blood syntax is written by hand.

Each side satisfies `a = result × 2^32 + multiplier × 8380417`, with absolute result below 8,380,417 and a signed 32-bit multiplier. The [comparison proof](mont.proof) uses `58728449 × 8380417 − 114592 × 2^32 = 1` to show that the multipliers differ by a multiple of 2^32. Their bounds force equality, so the outputs coincide too.

The [producer extension](../toolchain/signed-trunc.patch) represents signed narrowing and wrapping signed multiplication up to 32 bits with a bounded signed residue and an integer carry. Widening preserves the signed value. The [independent checker](evidence/mont_port.recheck) is unchanged. The producer, translation and relation of the extra output to the production code remain trusted. The [compiled comparison](../rounding/compare.py) separately covers 4,190,217 sampled inputs. This proves no property of the entire transform or signature operation.
