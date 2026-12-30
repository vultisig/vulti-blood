# QUIC wire compatibility

All five [pinned files](bquic.json) match their complete originals in [deepso7/bquic fe89e484](https://github.com/deepso7/bquic/tree/fe89e48440800beaf375b17074bf560dd1ab2761/pkg/bquic) byte for byte. The [stager](stage.py) checks their SHA-256 digests and copies the declarations into an isolated namespace. The [contracts](wire_spec.blood) and [proof steps](wire.proof) cover 183 conditions.

| Target | Conditions | Claim |
| --- | ---: | --- |
| Production `take_chunk` | 10 | For every slice length, cursor and request size, a fitting request returns the correct offset and length and advances exactly that far. Every other case returns None and leaves the cursor unchanged. |
| Production `check_reserved_bits` | 4 | For every first byte, reject exactly the nonzero reserved bits with ProtocolViolation, using mask 0x0c for long and 0x18 for short headers. |
| Production `decode_packet_number` | 165 | For widths 1–4 under the bounds below, every path is safe and every returned packet number fits in 62 bits. The proof allows refusal and does not assert nearest-number recovery. |
| Scalar varint round trip | 4 | For every value through 2⁶² − 1, encoding with the production width and tag, then masking the two prefix bits from the resulting big-endian word, recovers the original value. |

For the packet decoder, the precondition requires the computed window to be below 2⁶⁴ − 1. Where the previous maximum is in range or absent, the candidate formed by combining the expected high bits and the supplied low bits must be below 2⁶³. Those bounds are assumed by this certificate. Neither the upstream caller nor the header-protection removal is verified here. The [packet-width certificate](../packet/README.md) covers the sender’s width choice separately.

The varint proof extracts thresholds and tag bits from the encoder declarations and folds the decoder's byte operations into a mask over a single word. It assumes correct big-endian byte transfer, width selection and bounds at the byte interface. Blood's interim verifier could not directly lower the slice operation and requires a separate invariant for the decoder loop. The kernel does not check this folding step, dynamic allocation, byte pushing or an end-to-end packet parser.

## Real-byte regression tests

The [tests](wire_tests.blood) use the original encoder, decoder, cursor, packet width, packet-number writer and packet-number reconstruction. They check values 0–16,383 plus four larger boundaries. Each varint is tried at every incomplete prefix with an unchanged cursor and then with a trailing byte. The packet tests cover 48 pairs of bases and gaps, reassembling emitted bytes in wire order and checking reconstruction against two possible receiver positions. These finite tests passed on Blood 0.0.23. See [results](test.log).

## Reproduce

Use the [proof toolchain](../run.sh). Set `BQUIC_SRC` to the root of the pinned bquic checkout or extracted archive to compare the originals again. Without it, the stager checks local files against the recorded upstream digests. Run from this directory.

```sh
./run.sh "$PROVER_ROOT" ../../..
./run.sh "$PROVER_ROOT" ../../.. --replay
./test.sh ../../..
```

Regeneration checks the specification and VC locks. Both proof modes use the stock checker and require the four named results plus the boundary digest. Replay reads only the stored bundle. See [proof log](quic_wire.log) and [strict verdict](quic_wire.recheck). Set `BLOOD_NET` to choose the runtime compiler. Machine code and the surrounding protocol remain outside these claims.
