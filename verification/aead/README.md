# XChaCha20-Poly1305 finite conformance

[Blood test model](aead_tests.blood) · [Input decoder](vectors.py) · [Recorded result](evidence.log)

Run `./verification/aead/run.sh` from the repository root. The runner temporarily copies the real `blood/xchacha` package from the repository root or `VULTI_ROOT`. It uses Blood 0.0.22 and upstream `pkg/verify` at 0d07ddcf. Set `BLOOD_SRC` to a local Git clone containing that commit for offline staging.

The independent expected outputs are the [RustCrypto chacha20poly1305 0.10.1](https://crates.io/crates/chacha20poly1305/0.10.1) Wycheproof test data already cached by Cargo on this machine. No crypto library is installed by the runner. The reader accepts only `tests/data/wycheproof_xchacha20poly1305.blb` with the pinned SHA-256 digest in vectors.py. Supply `XCHACHA_VECTORS` for a different file location. Each row supplies the key, nonce, associated data, plaintext, ciphertext with tag, and expected verdict. Vulti stores the 24-byte nonce before the ciphertext.

The finite graph requires completion with one reachable success state and 280 action edges. Each action starts from a new fixture and calls the original Blood functions. Each mismatch leads to a failing state with its zero-based row number.

- For 220 valid vectors, sealing must return the exact independent frame and length. Opening the independent frame must recover the plaintext and length. Both checks use exact capacity and one or two extra bytes. Unused output must remain untouched.
- All 34,152 shorter output capacities across valid frames must return `Room` without writing any bytes.
- For each valid row, flip the low bit in each key, nonce, ciphertext, tag and associated-data byte separately. Also append a zero byte to the associated data. These 30,906 changes and the 60 original invalid vectors must return `Decrypt`, clear the entire offered output slice, and preserve the two bytes beyond it.
- A separate control changes expected plaintext, expected frame and both verdict directions. All four deliberately wrong answers must be detected.

These checks cover the pinned corpus and listed transformations. Plaintext lengths range from 0 to 128 bytes and associated-data lengths from 0 to 64, with gaps. They do not prove arbitrary-input equivalence, protocol-level nonce uniqueness, cryptographic security, constant-time execution or erasure outside the caller-visible buffer. See [the separate short-frame checks](../crypto/README.md) for malformed inputs.
