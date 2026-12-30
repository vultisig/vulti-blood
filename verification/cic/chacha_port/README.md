# RustCrypto to Blood HChaCha20 port

[Blood proved one total scalar contract and three word-level theorems](chacha_port.log) comparing [Vulti's SIMD source](../../../blood/xchacha/xchacha.blood#L46) with [RustCrypto chacha20 0.9.1](https://docs.rs/crate/chacha20/0.9.1/source/src/xchacha.rs). The complete HChaCha20 comparison is for **every key and nonce at the word level**. The proof relies on the scalar and schedule translations described below.

| Named claim | Checked statement |
| --- | --- |
| `quarters.verified` | For every four u32 words, all four outputs of one projected SIMD lane match both the port and RustCrypto [word expressions](specs/chacha_spec.blood). |
| `double_round` | On arbitrary states, applying parallel columns, turning rows, applying columns and undoing the turns gives the same transformation as RustCrypto's four columns followed by four diagonals. |
| `hchacha_words` | For any eight key words and four nonce words, the two schedules initialized with their respective constants and repeated ten times agree on the eight selected output words. |
| `split_words` | On a six-word XChaCha nonce, both models return the same subkey and the padded nonce consisting of zero followed by the last two words. |

## Source and proof boundary

[Staging](stage.py) checks the [Rust harness](../../../harness-xchacha/Cargo.toml) and upstream [Vulti lockfile](https://github.com/vultisig/vulti/blob/3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8/Cargo.lock) at `3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8`. Vulti uses `chacha20poly1305 0.10.1` with `chacha20 0.9.1`. Staging reads `src/xchacha.rs` and `src/lib.rs` from the Cargo archive with SHA-256 `c3613f74bd2eac03dad61bd53dbe620703d4371614fe0bc3b9f04dd36fe4e818`. It checks the Blood source from `quarters` through `split` in xchacha, keys, vault, vault3, sync, seal, seal3, cosign and quick. In keys, the explicit length requirement on the slice is normalized to a 32-byte array signature.

Direct verification of `quarters` failed before lowering with `unsupported BIR type 71` for the SIMD signature. The staged scalar function preserves the wrapping additions and XORs and replaces each vector rotate with scalar left and right shifts joined by OR. A named four-field result replaces the tuple. The [contract proof](proofs/quarter.proof) checks against two expressions per result word, independently translated from the Rust indexed assignments and the Blood lane arithmetic.

The generated pCIC schedule represents a state by a function that accepts any selector of its sixteen words. A selector can inspect any position. The two models compose the word expressions using their own source-derived lane order. The double-round equality follows by reduction. The full function rewrites that step inside the iteration and checks initialization and output selection. The split theorem applies this equality to a selector extended with the padded nonce. The [statement digest](schedule.sha256) pins the generated script separately from the [scalar spec lock](chacha_port.spec.lock). In a disposable model, changing the first B-row turn from one to two left the double-round theorem and both dependent theorems open.

The translations, the interpretation of SIMD as independent lanes, little-endian word loads and stores, and byte copies are trusted. The verifier checks the scalar projection at L2-BIR and the generated functional models. It does not prove Rust compiler semantics, native vector execution, the AEAD as a whole, timing behavior or secret erasure.

## Reproduction

Use the [parent runner's tool build](../run.sh). Rebuilding requires the pinned Vulti Git object under `VULTI_RUST` (default `$HOME/Dev/Vulti/vulti`) and the checksum-matching crate in `CARGO_HOME/registry/cache`. Standalone replay only needs the stock checker and [saved certificate](chacha_port.bproof).

```sh
verification/cic/chacha_port/run.sh "$BLOOD_BUILD_ROOT" .
verification/cic/chacha_port/run.sh "$BLOOD_BUILD_ROOT" . --replay
python3 verification/cic/chacha_port/compare.py
```

Both a fresh build and [strict named replay](chacha_port.recheck) passed. The optional [offline comparison](compare.py) uses Cargo's cached dependencies and the locked Rust harness to generate 256 reference cases. It exercises the unmodified Blood SIMD implementation, subkey and nonce split, seal and open, covering all combinations of 16 message lengths and 16 associated-data lengths from 0 to 256 bytes. [All 256 cases matched](chacha_port.compare). These native cases check the translation boundary on concrete inputs.
