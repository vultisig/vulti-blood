# Crypto verification scope

Run [the verification runner](../run.sh) on the selected Vulti checkout. Blood 0.0.22 passed the nine checks here and the twelve additional crypto checks in [overlays](../overlays) against the local build43 source. All fixtures use synthetic values. No application files are changed.

## What the verifier checks

[The framing model](xchacha_tests.blood) calls the real `xchacha.open` on every edge. Blood's `pkg/verify` must report `Proved` with one reachable state and 2,409 generated edges. The model takes a fixed zero key, empty associated data, zero-filled input lengths 0 through 72 and output capacities 0 through 32. Each call must give the expected malformed, short-buffer or authentication-failure result. The check observes every byte in a 33-byte allocation. Authentication failure must clear the offered output, and other errors and bytes beyond the offered slice must leave the sentinel untouched. Calls start with fresh buffers. This graph says nothing about accepted messages, arbitrary inputs or lifetime of secrets outside the slice.

The other checks are finite enumerations in executable Blood tests. They do not issue theorem certificates. [stage.sh](stage.sh) takes source from the selected checkout, changes namespace paths in temporary copies and extracts only the pure blob ID predicate to avoid a dependency on the external Rust library. The overlays instead compile inside isolated copies of the original packages with their existing fixtures.

| Component | Domain and assertion |
| --- | --- |
| ML-KEM | Centering and congruence for every signed 16-bit input, canonicalization of the resulting centered representatives, Montgomery product range and congruence for all 3,329² canonical coefficient pairs |
| ML-DSA-65 | Rounding, decomposition and freeze postconditions for all 8,380,417 canonical coefficients |
| P-256 and P-384 | Single-bit word import and export, comparison and equality for every ordered pair of single-bit words |
| FROST scalar | Encoding round trip for one-byte values and sum and product agreement for every pair |
| TOTP | All byte pairs for scalar and block multiplication against polynomial reduction, inversion for nonzero bytes |
| Blob | ID lengths 0–65 and each possible single-byte substitution at each of 64 positions in an ASCII-zero fixture |
| Seal and seal3 | All short P-256 ephemeral lengths, all strict truncations and all version octets for an empty-plaintext hybrid fixture |
| Shares and unlock | Every ordered participant byte pair for duplicate and zero rejection. All 36 ordered device-pair and epoch-flag combinations on one synthetic P-384 two-of-three setup |
| Pairing, cosign, emergency | All 256 octets for purpose decoding, cosigner membership and emergency ID membership |
| Keys | PBKDF2 zero rounds and all invalid u32 shift counts representable in a byte, including preservation of caller output |
| PQ identity | Wrong public key and signature sizes within 0–3,310, including distinct handshake and retirement error codes |
| Passkeys | Registration and assertion client hash sizes 0–256 on one test credential, plus credential ID lengths 0–2,048 in the real length guard |
| SSH root | Strict truncations of a synthetic Ed25519 blob and all low octets of its key-length field |

## Coverage still open

- Each row is narrower than its package. In particular, arithmetic checks leave whole algorithm equivalence, key generation, signing, encapsulation, nonce management, transcript binding and caller behavior open. Copies of primitives in other packages need separate evidence.
- The crypto inventory also includes the Rust-facing `cryp` seam, entropy and generation in `genpass`, device and picture keys, vault and vault3 wrapping, decoy derivation in `vaults`, `quick`, `share`, `sync`, `actlog`, code import, CSV, health and platform integration in `ui_app` and `ui_keys`. These checks do not certify those paths. See the separate [state suite](../state/) for its scope.
- Network dependencies include `net/{derp,disco,iroh,libtailcat,nacl,tailcat,tcp6,tls,wireguard}`. See the [network suite](../network/) for its scope. The framing model here does not certify a network protocol.
- No security claim about cryptographic strength, constant-time execution, machine-code equivalence, randomness or memory erasure follows from these functional tests. Review the [existing crypto report](../../reports/crypto/CLOSING.md) for prior differential coverage and its revision caveats. Keep those tests and independent review in the release process.

[Separate Blood pCIC certificates](../cic/crypto/README.md) cover eight extracted functions and one projected length check.
