# TLS handshake and record parsing

The [certificate](tls_wire.bproof) covers 106 obligations across 15 total contracts, including all 12 modular call edges. [Strict replay](tls_wire.recheck) checks each named result. The proof uses unmodified Vulti TLS declarations shared with [Blood v0.0.23](https://github.com/anomalyco/blood/tree/f3fc22cb0beab5bef698feaf274a7d472deb61af/pkg/tls), with one explicit standard library substitution described below.

| Production behavior | Contract guarantees |
| --- | --- |
| `handshake_ready` | Fewer than four bytes means wait. A 24-bit body size above 65,536 fails immediately with ChainTooLarge for Certificate (11) and Decode for other types. Otherwise return the first complete message length including its header or wait. Suffix bytes are permitted. |
| `hs_finished_size`, `HashAlg.len` | Wrong first byte fails as UnexpectedMessage. A complete header must declare the correct 32, 48 or 64 bytes. Wrong size fails as Decode and trailing bytes as KeyBoundary. Incomplete valid prefixes wait. Success returns the exact complete size. |
| `record_frame`, `RecordKind.from_code` | Complete header required. Exact type and length on success. Reject unknown types and empty plaintext, enforce 16,384 and 16,640 caps for plaintext and application data, distinguish BadRecord from RecordOverflow. Partial valid bodies wait. |
| `hs_take`, `hs_u8`, `hs_u16`, `hs_done` | Starting with an ordered cursor bounded by the source on reads, obtain the original offset or exact byte or big-endian word. Advance by precisely the consumed length. Overrun returns Decode and preserves the cursor. Finish requires equality with the end. |
| `hs_alert_code`, `hs_alert_level` | Exactly two bytes, first byte 1 or 2. Return the second byte. Distinguish Decode from IllegalParameter. |
| `be16`, `be24`, `std.bytes.load_u24_be`, expanded `std.bytes.load_u16_be` | Exact byte composition at any offset with sufficient space, including all indexing and shift safety obligations. |

## Source and proof boundary

[Staging](stage.py) reads original Git objects at the commit in [pins.json](pins.json), checks whole-file SHA-256 digests on both sides and requires exact equality for the selected declarations including attributes. Only bytes.blood and record.blood match in full among the five TLS files. The remaining files contain Vulti changes elsewhere. The selected TLS declarations share a minimal vproof namespace. The scope excludes certificate contents, trust, signatures, Finished MACs, record encryption and compiled behavior.

The producer cannot lower the unary swap_bytes instruction. In the private proof workspace only, staging replaces that one expression inside the two-byte standard load with an explicit high-byte shift and low-byte OR. Both forms and their dependencies are checked against source pins before substitution. The proof establishes the expanded load. Its correspondence to the compiled original is checked separately by [a Blood test](wire_tests.blood) over all 65,536 byte pairs at offset 1, including a following byte, cursor reads and completion. This finite test uses unmodified standard library code. It does not prove arbitrary alignments or machine-code equivalence.

The [postconditions](wire_spec.blood) are logical predicates. Header references in them use the prover's total list lookup, and results for short inputs are independent of missing bytes. Do not execute these predicates as runtime parsers. Bounds on actual parser accesses are separate proof obligations.

## Reproduce

From this directory, set BLOOD_SRC to a Git clone containing the pinned revision. It defaults to ~/Dev/Vulti/blood-fork. BLOOD_NET can override the Blood v0.0.23 executable for the test. The full build checks source correspondence, regenerates the bundle against the saved lock and runs the stock checker. Replay reads the stored bundle only.

```sh
./run.sh "$PROVER_ROOT" ../../..
./run.sh "$PROVER_ROOT" ../../.. --replay
./test.sh ../../..
```
