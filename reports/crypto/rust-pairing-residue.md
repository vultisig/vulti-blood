# What a pairing handshake in the Rust leaves on the stack

2026-12-26, for the cryptographer, beside `rust-nonce-residue.md`. Linux x86-64 only, vulti-core at 3f6bfc16, opt-level 3 with link-time optimisation as Vulti's release profile. **Nothing was changed in the Rust, and nothing is proposed for this branch.**

`harness-pairing`'s `secrets residue`: a child process does one side of a handshake through vulti-core's `pairing.rs`, wipes what it was given and got, and stops; its parent searches all its writable memory. Three handshakes with made-up keys, the same each time. All of it on the stack, nothing on the heap.

| Side | Left whole, on the stack | Places |
|---|---|---:|
| initiator | its ephemeral P-384 scalar, Montgomery form | 1 |
| | ECDH x | 1 |
| | the QR's secret | 1 |
| | K of the expanded ML-DSA key | 1 |
| | the two session keys | 3 each |
| responder | ECDH x | 1 |
| | the KEM seed | 4 |
| | the QR's secret | 1 |
| | the two session keys | 2 each |

A handshake that stops half way leaves more (added today, three handshakes, built-in back end's program): waiting after the QR is made, the ephemeral scalar and the QR's secret in 4 places each; an answer refused for its tag, the scalar in 4, ECDH x in 1, the QR's secret in 3;
waiting after the answer is sent, ECDH x in 5, the KEM seed in 10, the QR's secret in 4, K in 1.

First measured in `pairing.md` ("What is left"); measured again today with the same result.

- `Initiator` zeroizes its `ephemeral` when it is dropped. What is found are copies made on the way, which that does not reach. Which statement makes them was not traced.
- By reading, `pairing.rs` does not use `seal3::off_the_stack`, which vulti-core has round unlock, seal and open. `rust-nonce-residue.md` recommends it for `SoftwareIdentity::sign` in the same file; round the handshake's own steps it might clear these too. Not tried.
- Another build may leave more or less.
- The Blood port left the same scalar in 2 places. A wipe is on `vulti-wip/pairing-wipe`.
