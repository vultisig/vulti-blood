# TLS helper functions: contracts written here for code identical to Blood 0.0.23

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Thirteen functions cut from `blood/net/tls`, each required to be the same text as in upstream Blood `pkg/tls` at f3fc22cb, and three `std.bytes` loads. The contracts are written by hand in `wire_spec.blood`; they are not upstream's.
- **Shows:** The functions meet those contracts: lengths, cursor movement and byte order of the header readers.
- **Assumes:** Cursor inside its range and enough bytes present (`r.at <= r.end`, `src.len - i >= 2`); no caller is shown to respect them. The byte-swap rule of `swap.patch`.
- **Does not show:** That the contracts are what RFC 8446 requires, certificate checks, the Finished MAC, record protection, or agreement with any TLS other than Blood's own.
<!-- scope:end -->

The [certificate](tls_wire.bproof) covers 114 obligations across 16 total contracts, including all 13 modular call edges. [Strict replay](tls_wire.recheck) checks each named result. The proof uses unmodified Vulti TLS declarations shared with [Blood v0.0.23](https://github.com/anomalyco/blood/tree/f3fc22cb0beab5bef698feaf274a7d472deb61af/pkg/tls) and the original three standard library loads.

| Production behavior | Contract guarantees |
| --- | --- |
| `handshake_ready` | Fewer than four bytes means wait. A 24-bit body size above 65,536 fails immediately with ChainTooLarge for Certificate (11) and Decode for other types. Otherwise return the first complete message length including its header or wait. Suffix bytes are permitted. |
| `hs_finished_size`, `HashAlg.len` | Wrong first byte fails as UnexpectedMessage. A complete header must declare the correct 32, 48 or 64 bytes. Wrong size fails as Decode and trailing bytes as KeyBoundary. Incomplete valid prefixes wait. Success returns the exact complete size. |
| `record_frame`, `RecordKind.from_code` | Complete header required. Exact type and length on success. Reject unknown types and empty plaintext, enforce 16,384 and 16,640 caps for plaintext and application data, distinguish BadRecord from RecordOverflow. Partial valid bodies wait. |
| `hs_take`, `hs_u8`, `hs_u16`, `hs_done` | Starting with an ordered cursor bounded by the source on reads, obtain the original offset or exact byte or big-endian word. Advance by precisely the consumed length. Overrun returns Decode and preserves the cursor. Finish requires equality with the end. |
| `hs_alert_code`, `hs_alert_level` | Exactly two bytes, first byte 1 or 2. Return the second byte. Distinguish Decode from IllegalParameter. |
| `be16`, `be24`, `std.bytes.load_u24_be`, `std.bytes.load_u16_le`, `std.bytes.load_u16_be` | Exact byte composition at any offset with sufficient space, including all indexing and shift safety obligations. |

## Source and proof boundary

[Staging](stage.py) reads original Git objects at the commit in [pins.json](pins.json), checks whole-file SHA-256 digests on both sides and requires exact equality for the selected declarations including attributes. Only bytes.blood and record.blood match in full among the five TLS files. The remaining files contain Vulti changes elsewhere. The selected TLS declarations share a minimal vproof namespace. The scope excludes certificate contents, trust, signatures, Finished MACs, record encryption and compiled behavior.

The [producer patch](../toolchain/swap.patch) handles u16 byte swaps. It checks that the input fits, represents it as two bounded base-256 digits and returns their reversed composition. It also uses commutativity to put a shifted OR operand first. These translation rules are trusted. The [proof](wire.proof) identifies the two digits with the actual source bytes using the little-endian load contract. No standard library source is replaced. The separate [native test](wire_tests.blood) checks the compiled loads over all 65,536 byte pairs at offset 1, including a following byte, cursor reads and completion. This finite test uses unmodified standard library code. It does not prove arbitrary alignments or machine-code equivalence.

The [postconditions](wire_spec.blood) are logical predicates. Header references in them use the prover's total list lookup, and results for short inputs are independent of missing bytes. Do not execute these predicates as runtime parsers. Bounds on actual parser accesses are separate proof obligations.

## Reproduce

From this directory, set BLOOD_SRC to a Git clone containing the pinned revision. BLOOD_NET can override the Blood v0.0.23 executable for the test. The full build checks source correspondence, regenerates the bundle against the saved lock and runs the stock checker. Replay reads the stored bundle only.

```sh
./run.sh "$PROVER_ROOT" ../../..
./run.sh "$PROVER_ROOT" ../../.. --replay
./test.sh ../../..
```
