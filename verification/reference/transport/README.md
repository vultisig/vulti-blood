# Transport source correspondence

[The audit](audit.log) matched **28 of 35 certified functions byte for byte** to their upstream declarations. These account for 185 existing proof obligations. This adds source evidence to four existing bundles. It adds no proof obligations or certificates.

| Existing evidence | Original | Matched functions | Existing goals |
| --- | --- | ---: | ---: |
| [Network](../../cic/network/network.log) | [bquic fe89e484](https://github.com/deepso7/bquic/tree/fe89e48440800beaf375b17074bf560dd1ab2761/pkg/bquic) | 13/20 | 73 |
| [Packet number](../../cic/packet/packet.log) | bquic at the same commit | 1/1 | 22 |
| [DER](../../cic/evidence/der.log) | [Blood v0.0.23](https://github.com/anomalyco/blood/tree/f3fc22cb0beab5bef698feaf274a7d472deb61af/pkg/tls) | 12/12 | 74 |
| [TLS records](../../cic/evidence/tls.log) | Blood at the same commit | 2/2 | 16 |

The [manifest](transport.json) lists each declaration, file, SHA-256 digest, certificate digest and goal count. The audit re-runs the network, packet and TLS record stagers, checks the DER copy step, and compares the staged declarations with local sources and originals. Comparisons include adjacent attributes and internal comments. Preceding documentation and the trailing LF are excluded. Of 28 matching supporting declarations across the four bundles, 27 are distinct because both network and packet use `MAX_VARINT`. The audit also compares `std.bytes.Span`, `std.Option`, `std.Result`, `std.num.min` and `std.num.max` between the pinned Blood release and [proof branch](https://github.com/anomalyco/blood/tree/fe71aaefeb53982af2dd4b32ceaf81782250203c). All five match.

## Limits

Twelve of the fifteen mapped files match in full. The bquic `connection_send.blood` port adds a heartbeat timestamp update, and `tls/message.blood` has raw-key and related negotiation changes. Blood TLS `types.blood` has Vulti changes including a hybrid group, exporter state and external trust handling. The audited declarations in these three files still match. The TLS record target is `tls.sealed_len`, separate from the vault-length proof.

Seven local functions have no mapped Blood original in this comparison. These are iroh node `app_kind`, WireGuard `is_due`, libtailcat `digit` and `is_word`, tcaddr `lower`, NaCl `made` and Tailcat `relay_limit`. The last uses a five-field Node projection. Their contract proofs do not establish upstream equivalence.

This source audit relies on the existing proof producer, stagers, specifications and evidence checks. It cannot establish complete dependency closure, unchanged namespace resolution, equivalent compiled behavior or the surrounding protocol. It does not replay the kernel. Use the [proof runner](../../cic/run.sh) for that.

## Reproduce

From the repository root, set `BLOOD_SRC` to a Git clone containing both pinned Blood commits. The default is `$HOME/Dev/Vulti/blood-fork`. Set `VULTI_ROOT` to test another checkout against this audit’s local evidence. For full comparison provide a bquic checkout or unpacked source archive at the commit above.

```sh
python3 -B verification/reference/transport/audit.py --bquic "$BQUIC_SRC"
python3 -B verification/reference/transport/audit.py
```

The second command uses stored bquic source hashes. Both read original Blood Git objects. Use `--record --bquic "$BQUIC_SRC"` only to replace the reviewed baseline after an intentional source or certificate update.
