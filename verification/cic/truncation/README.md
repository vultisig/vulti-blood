# TOTP dynamic truncation

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** `truncate`, cut from `blood/totp/totp.blood` with the formatting tail removed. Its postcondition is the Rust `truncate` at 3f6bfc16 (pinned by SHA-256) after seven fixed text substitutions.
- **Shows:** The number the shipped function computes equals that expression, for MACs of 20 to 64 bytes and 6, 7 or 8 digits.
- **Assumes:** That the substitution preserves the Rust's meaning; `10u32.pow(digits)` is replaced by three literals.
- **Does not show:** The zero-padded text. `compare.py` compares the full strings with the compiled Rust on 8,640 sampled cases.
<!-- scope:end -->

[Blood discharged 19 goals](truncation.log) for the numeric part of [truncate](../../../blood/totp/totp.blood#L334), including 15 safety checks. For **every MAC of 20 through 64 bytes and widths 6, 7 or 8**, the projected port computes the numeric value passed to Rust's decimal formatter. This includes every byte pattern at the three digest lengths used by `Totp.code_at`.

## Checked correspondence

[Staging](stage.py) extracts the production declaration and requires the copies under vault and sync to agree. It preserves the byte accesses, shifts, loop and remainder expression. It replaces the final allocation and formatting with a return of that remainder as a u32.

The reference is [crates/vulti-core/src/totp.rs, lines 364–372](https://github.com/vultisig/vulti/blob/3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8/crates/vulti-core/src/totp.rs#L364-L372) at [the harness pin](../../../harness-totp/Cargo.toml) `3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8`. Staging reads this Git object and requires whole-file SHA-256 `f6dc8461f14cf4b3f7a19bf1d08bf66627345a89419a2a7670928bbac8ed99c0`. The [postcondition](specs/trunc_spec.blood) must equal the translation generated from that source.

The translation is trusted. It maps Rust's offset and byte expressions to Blood, expresses u32 shifts with widened operands and explicit narrowing, and specializes `10u32.pow(digits)` to the three permitted values. The [proof](proofs/trunc.proof) bounds the offset by 15, checks all four byte accesses and proves the loop maintains the exact power of ten with no overflow. It proves termination and agreement with each reference remainder. Changing the offset mask to 0x0e in a disposable staging copy left all three return branches open and no certificate was emitted.

The theorem ends at L2-BIR for the numeric projection. String formatting, caller behavior, HMAC computation, the correctness of the translation and compiler behavior remain outside it.

## Reproduction

Use the [parent proof build](../run.sh) from the Vulti Blood checkout. Set `VULTI_RUST` to the upstream Git clone.

```sh
verification/cic/truncation/run.sh "$BLOOD_BUILD_ROOT" .
verification/cic/truncation/run.sh "$BLOOD_BUILD_ROOT" . --replay
python3 verification/cic/truncation/compare.py
```

The first command rebuilds against the [locked contract](truncation.spec.lock) and checks the named proof. The second runs the [stock checker](truncation.recheck) on the [saved certificate](truncation.bproof). The third independently compiles the upstream Rust function and compares complete strings against the unmodified Blood function in a native release test. All [8,640 cases passed](truncation.compare), covering 45 lengths, all 16 offsets, three widths and four byte patterns per combination, including leading-zero output.

As a negative control, flipping one bit in the first expected Rust output in a temporary test caused the native release assertion to fail.
