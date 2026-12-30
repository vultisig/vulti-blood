# Certificates for nine one-line validators and encoders

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Nine functions cut from the shipped source at staging time (`totp`, `emergency`, `passkey`, `sshroot`, `ui_keys`, `pairing`), with namespace and type names adjusted; `check_id` runs against a one-field stand-in for `Passkey`.
- **Shows:** Each function returns what its postcondition says for every input the precondition allows. Six postconditions are generated from the Rust at 3f6bfc16 (`reference/oracle.py`); three are the body written again.
- **Assumes:** `capital`: `n <= 15` (its two callers pass a nibble).
- **Does not show:** Anything about keys, hashing or signatures: these are length checks, code tables and character classes.
<!-- scope:end -->

The [proof log](evidence/crypto.log) records nine total contracts and 50 discharged goals against build43. The [standalone checker](evidence/crypto.recheck) accepted the [certificate](evidence/crypto.bproof) with all nine named headlines required. Rebuilding against the [locked specifications](evidence/crypto.spec.lock) also passed. Eight contracts use extracted functions with their argument types preserved. One uses a projection.

| Source under blood/ | Contract |
| --- | --- |
| pairing/pairing.blood | `Purpose.to_u8` encodes pair, unlock, reshare, share, sync and cosign as 1–6 in that order. `Purpose.from_u8` returns the corresponding purpose or rejects every other octet with Malformed. |
| passkey/passkey.blood | `check_hash` accepts exactly 32 bytes, with BadPasskey on every other length. |
| passkey/passkey.blood, projected | `check_id` accepts exactly 1–1,023 credential bytes, with BadPasskey otherwise. |
| sshroot/root.blood | `ident` rejects zero as BadDeviceId and preserves all other byte values when widening to u16. |
| sshroot/ssh.blood | `is_control` recognizes precisely 0–31 and 127–159 on u32 inputs. |
| emergency/emergency.blood | `capital` produces the uppercase ASCII hex digit for any nibble. The caller must establish the input is at most 15. |
| totp/totp.blood | `bits_of` maps A–Z and 2–7 to 0–31 and every other byte to 255. |
| ui_keys/move.blood | `Move.uses_new` chooses the new store for Done and OldLeft, and the old store for Stays. This does not prove keychain migration succeeds. |

[stage.py](stage.py) places the functions in an isolated namespace. It gives the SSH and passkey error types distinct names. The current prover rejected the real Passkey type with unsupported BIR type 16. For `check_id` the stage retains the function body and models its only observed field as a byte slice in place of a vector. [A separate implementation test](../../overlays/passkey/projection_tests.blood) checked the original package for lengths 0 through 2,048. The projection's correspondence for arbitrary vectors remains an assumption.

Run the following commands from the workspace with the Blood source and binaries produced by [the parent runner](../run.sh) at revision fe71aaefeb53982af2dd4b32ceaf81782250203c.

```sh
verification/cic/crypto/run.sh "$BLOOD_BUILD_ROOT" .
verification/cic/crypto/run.sh "$BLOOD_BUILD_ROOT" . --replay
```

The first command checks current source against locked contracts, produces a temporary bundle and rechecks every headline. Replay checks the saved bundle only. Review [the generated contract definitions](stage.py) when changing the lock.

**Additional certificates.** The initial attempts in [open](open/) are historical diagnostics. The [decompression proof](../decode/stage.py) uses the same [rounded division contract](open/decompress_spec.blood) and now [passes](../evidence/decode.log) for all three supported widths. The [pairing proof](../pairtext/stage.py) gives explicit positive and negative cases and closes [all 78 paths](../evidence/pairtext.log). The [framing proof](../framing/stage.py) covers the XChaCha size checks before subkey derivation. These four additional checks are counted separately from the nine above.

Whole algorithms, caller validation, side channels, memory erasure, entropy, key custody and compiled machine code remain outside these theorems. See also [finite implementation checks](../../crypto/README.md).
