# QUIC packet number length

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** `packet_number_len`, cut from `blood/net/iroh/quic/packet_number.blood` (byte-identical to upstream bquic).
- **Shows:** The encoded width, or refusal, for every packet number and optional acknowledged number.
- **Assumes:** Nothing beyond the argument types.
- **Does not show:** Decoding, or that replayed packets are refused.
<!-- scope:end -->

Blood verified all 22 obligations on 12 paths, including 10 arithmetic safety obligations, for the extracted [packet_number_len](../../../blood/net/iroh/quic/packet_number.blood) from build43 at b992abfd. The [specification](packet_number_len_spec.blood) leaves both inputs unrestricted. It handles the initial packet number space and a supplied acknowledgement separately, retaining the original optional input and optional result.

The result must be absent for a packet number above the 62-bit maximum or one no greater than the largest acknowledgement. For the remaining cases the gap is one plus the number before any acknowledgement, or the difference from the largest acknowledged number thereafter.

| Gap | Required result |
| --- | --- |
| 1–127 | 1 byte |
| 128–32,767 | 2 bytes |
| 32,768–8,388,607 | 3 bytes |
| 8,388,608–2,147,483,647 | 4 bytes |
| 2,147,483,648 or more | Absent |

The [staging script](stage.py) copies the original declaration, inline attribute and MAX_VARINT into a dedicated namespace. The earlier contract used a shared let-bound match the experimental prover could not elaborate. Separating the two acknowledgement cases in the contract enabled automatic proof. It required no source changes.

From the workspace root, supply the proof branch tree containing the built prover and checker as in [the network suite](../network/README.md).

```sh
verification/cic/packet/run.sh "$PROVER_ROOT" . --replay
verification/cic/packet/run.sh "$PROVER_ROOT" .
```

The first command checks the named theorem in the [saved certificate](packet.bproof). The second regenerates the proof from the selected source under the [specification lock](packet.spec.lock) and checks the result. See [the proof log](packet.log) and [strict checker result](packet.recheck).

This covers only encoding width selection. It assumes the caller supplies its actual acknowledgement state and excludes packet decoding, authentication, key management and all native code generation. The experimental BIR translation and specification elaboration remain trusted.
