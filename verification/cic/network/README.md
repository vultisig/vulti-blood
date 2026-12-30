# Network one-liners: twenty size, range and character checks

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Twenty functions cut from the shipped source at staging time. Thirteen are declarations byte-identical to upstream bquic. `relay_limit` runs against a stand-in `Node` rebuilt from five field lines.
- **Shows:** Each function returns what its postcondition says. For most the postcondition is the body written again (`left`: `ret == r.end - r.at`).
- **Assumes:** `left`: `r.at <= r.end`. `body_of`: `msg.len >= 4`. Both remove the input where the function would go wrong, and no caller is shown to respect them. `relay_limit`: timestamps below the overflow bound. `min_window`, `initial_window`, `smaller_size`: datagram sizes in the QUIC range.
- **Does not show:** Frame parsing, replay protection, packet authentication, or that a wipe runs.
<!-- scope:end -->

Blood discharged 202 proof obligations across [20 contracts](stage.py). Nineteen use extracted declarations directly and one uses a reduced Tailcat type. This supplements [network state and implementation tests](../../network/README.md). The target is build43 at b992abfd. Functions are staged in a separate namespace with their referenced constants and types. The proof is against Blood's intermediate representation in the experimental [verification branch](https://github.com/anomalyco/blood/blob/fe71aaefeb53982af2dd4b32ceaf81782250203c/docs/features/proof-spec.md).

## What the verifier checked

| Network path | Functions and guarantees |
| --- | --- |
| iroh/node | `app_kind` decodes 0 as QR and 1 as sync and rejects every other byte. |
| iroh/quic | `may_carry` classifies frame codes by packet kind, including the restrictions on Initial, Handshake and 0-RTT. This is only the packet-kind filter. A separate parser must recognize the frame. `check_data_end` accepts exactly ranges ending at or below the 62-bit limit. `varint_len` returns the shortest encoding length or reports the offending out-of-range value. |
| iroh/quic | `message_frame_limit` caps capacity at 65,535. `is_worth_raising` requires a strict increase by at least floor(window/4). `min_window` and `initial_window` implement the two congestion window formulas for datagrams 1,200–65,527 bytes. `smaller_size` remains at least 1,200 and strictly decreases for lost sizes 1,201–65,527. |
| iroh/quic/tls | `check_range` enforces inclusive bounds and reports the failing parameter ID. `max_body_len` chooses the expected handshake cap for every byte. `body_of` leaves a cursor after the four-byte header given at least four bytes. `left` returns the remaining size given ordered cursor endpoints. `binders_len` includes three framing bytes for lengths up to 255. |
| libtailcat, tcaddr | `digit` decodes ASCII hex or returns 255. `is_word` recognizes only ASCII letters and digits. `lower` changes only ASCII uppercase. |
| wireguard, nacl | `is_due` recognizes an elapsed optional timer. `made` selects a 128 or 512 byte wipe extent for the 512-byte scratch buffer. These claims do not establish execution of a wipe or packet authentication. |
| tailcat | `relay_limit` uses its original function body with a projection of Node onto the five referenced fields. Under timestamp bounds excluding overflow, joining and rejoining return 10 seconds after startup or restart. All other states return 10 seconds after introduction if the relay has not confirmed admission, or 120 seconds after the last relay activity if it has. [Twelve proof cases](timer.proof) cover all seven states and both admission values. |

## Replay

From the workspace root supply the extracted upstream Blood tree containing `prover` and `recheck` as built by [the CIC runner](../run.sh).

```sh
verification/cic/network/run.sh "$PROVER_ROOT" . --replay
verification/cic/network/run.sh "$PROVER_ROOT" .
```

Replay checks [the saved bundle](network.bproof) independently with 20 required named theorem pairs. The second command restages the current source and re-proves against [the specification lock](network.spec.lock) before checking the new bundle. See the [prover transcript](network.log) and [standalone verdict](network.recheck).

## Open obligations

The [patched prover](../toolchain/path-budget.patch) discharged 1,671 additional obligations for DERP's `host_byte` and `token_byte`. The [finite DERP check](../../network/derp_tests.blood) covers both predicates over every byte. A [separate packet number proof](../packet/README.md) covers `packet_number_len`. The network callers, peer identity, cryptographic handshake, key lifecycle, concurrency, wire interoperability and actual executable are outside these certificates. The trusted base includes Blood's frontend, contract elaboration, interim BIR translation and proof checker. The verdict lists the axioms used.
