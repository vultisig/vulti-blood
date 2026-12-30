# TOTP share arithmetic: the scalar multiply and inverse

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** `gf_mul` and `gf_inv`, cut from `blood/totp/totp.blood` (the vault and sync copies must be the same text). And `rust_mul`, `rust_inv`: the Rust functions of `totp.rs` at 3f6bfc16 (file pinned by SHA-256) put into Blood by eleven fixed text substitutions. The result is the Blood function with its variables renamed.
- **Shows:** All four meet one arithmetic specification of multiplication and inversion in GF(2^8), for all byte inputs.
- **Assumes:** That the text substitution preserves the meaning of the Rust. The `agrees` theorems say that two functions meeting the same specification give the same result; they add nothing to the four contracts.
- **Does not show:** Anything about `gf_mul_all`, the loop that is applied to the bytes of a share. It is outside the proof and outside the stager. `compare.py` tests it against the compiled Rust for 256 full buffers and 1,048,576 patterned short ones.
<!-- scope:end -->

The [Blood proof](gf256.log) covers both scalar loops in [totp.blood](../../../blood/totp/totp.blood#L276) for **all byte inputs**, including zero. Their source declarations must also match the copies in [vault](../../../blood/vault/totp_totp.blood) and [sync](../../../blood/sync/v_totp_totp.blood). Four total contracts discharged 38 verification conditions, including 12 arithmetic safety checks. Two [agreement theorems](proofs/agreement.proof) establish that any pair of outputs satisfying the corresponding contracts are equal. Both caller-to-callee proof obligations closed within the same run.

| Operation | Production and translated targets | Proof for each |
| --- | --- | --- |
| Multiply two bytes | `gf_mul`, `rust_mul` | 8 goals covering all 65,536 pairs |
| Exponentiate a byte using exponent 254 | `gf_inv`, `rust_inv` | 11 goals covering all 256 bytes |

## Reference and trust boundary

[Staging](stage.py) reads [crates/vulti-core/src/totp.rs, lines 337–361](https://github.com/vultisig/vulti/blob/3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8/crates/vulti-core/src/totp.rs#L337-L361) from Git at the [TOTP harness pin](../../../harness-totp/Cargo.toml), commit `3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8`. The required SHA-256 of the entire upstream file is `f6dc8461f14cf4b3f7a19bf1d08bf66627345a89419a2a7670928bbac8ed99c0`.

The translation is trusted and specific to those two functions. It renames the functions and calls, introduces mutable local copies of Rust's two mutable parameters, spells out byte widths and compound assignment, and removes semicolons. Loop bounds, operand order, byte shifts, wrapping subtraction, constants and branch conditions come directly from Rust. Both the translation and actual Blood bodies are checked separately at L2-BIR. The proof kernel does not parse Rust or verify either compiler.

The [multiplication proof](proofs/gf.proof) uses an arithmetic [specification](specs/gf_spec.blood) with division, remainder and multiplication. It proves the conditional mask is equivalent to multiplying by a bit. The loop invariant relates each intermediate state to the result of the remaining rounds. The [exponentiation proof](proofs/inv.proof) relates the remaining exponent to a bounded number of iterations and proves the output equals a fixed chain of squarings and products. Both loops have decreasing measures. The exponentiation theorem establishes agreement with the reference computation. It does not independently prove the abstract field inverse law.

## Rebuild and replay

Run from the Vulti Blood checkout. Set `VULTI_RUST` to the upstream Git clone. Use the built Blood proof tools from the [parent runner](../run.sh).

```sh
verification/cic/gf256/run.sh "$BLOOD_BUILD_ROOT" .
verification/cic/gf256/run.sh "$BLOOD_BUILD_ROOT" . --replay
python3 verification/cic/gf256/compare.py
```

The first command checks current source and the [spec lock](gf256.spec.lock), builds a proof and checks all six named claims. The second checks the saved [certificate](gf256.bproof) alone with the stock checker. See the [strict replay receipt](gf256.recheck).

The third command independently compiles the two original Rust functions with rustc and runs a native release test in a copy of the Blood TOTP package. It compares the production scalars and translated scalars against every Rust output. It also checks `gf_mul_all` against those outputs for 256 full buffers containing bytes 0 through 255 and 1,048,576 short buffers covering lengths 0–15, all starting bytes in a cyclic incrementing pattern and every multiplier. The [comparison receipt](gf256.compare) records the tool versions and output digest.

The optimized bulk implementation used by the callers remains outside the certificate. The producer rejected its nested natural loops at bb1 and bb12, even for an output-length contract. The native checks exercise all tail lengths but leave arbitrary buffer contents and lengths open. These results do not cover whole share creation or joining, timing, secret erasure or machine code semantics.

As a negative control, flipping one bit in the first expected Rust output in a temporary test caused the native release assertion to fail.
