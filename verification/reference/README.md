# From a reference implementation to a Blood contract

[oracle.py](oracle.py) reads Vulti at [3f6bfc16](https://github.com/vultisig/vulti/tree/3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8/crates/vulti-core/src) using Git objects. It checks the relevant harness manifests and regenerates [twelve postconditions](vulti.json). The normal run fails on any difference in the source digests, output digest or contracts. Use `--record` only after reviewing an intentional reference change. Rebuild the certificates and review both specification and verification condition locks after changing a contract.

| Source | How the expected result is obtained | What Blood checks |
| --- | --- | --- |
| cosign and emergency | Compile the original constants and predicates and check that the complete accepted byte sets are intervals | Membership of every byte in the corresponding interval |
| pairing | Run both original conversions over six variants and 256 input bytes, checking the malformed cases as well | Exact variant, encoded byte or malformed error |
| quick | Execute the original function with absent input and every piece and flag combination in a reduced record | Presence of a code, excluding its contents |
| passkey | Match the Rust hash-length check and credential-length guard, reading the bounds from source | Hash validation and the projected credential length decision |
| vault | Match the Rust liveness expression and its retirement sentinel | The two-field liveness decision |
| backup | Check the full Rust length function, derive both limits and check the u32 cast cannot wrap | Both lengths and the exact malformed error for all u64 input pairs |
| totp | Extract the Rust encoding alphabet | Inverse lookup on all 256 bytes with the Blood sentinel for nonmembers |
| ssh and vault | Check both filters and enumerate Rust char::is_control over every Unicode scalar | Two Blood predicates over u32, with Rust correspondence restricted to valid scalars |

The Blood stagers consume these postconditions. Trust extends to source extraction, supplied types, Rust compilation and the translation of observed behavior or expressions into postconditions. The kernel checks the staged Blood statements. It cannot independently attest that an adapter preserves Rust semantics.

[mlkem.py](mlkem.py) uses the archive checksum in the ML-KEM harness lockfile. It appends a test bridge in a scratch copy and exercises the original portable vector implementation. It compares that result with the formula and the Blood functions on all 16,645 coefficient and 3,122 encoded inputs. See the [run](mlkem.log), [original contracts](../cic/universal_crypto/) and [additional widths](../cic/widecodec/codec_spec.blood). This covers scalar rounding, excluding polynomial operations and the surrounding protocol.

Run from the repository root with Python 3.11+, Rust, Blood, a populated offline Cargo cache and `VULTI_RUST` pointing to the Vulti Git clone.

```sh
python3 -B verification/reference/oracle.py
python3 -B verification/reference/compare.py
```

[compare.py](compare.py) runs five native comparisons covering ML-KEM, TOTP share arithmetic, TOTP formatting, HChaCha20 with AEAD and ML-DSA rounding. It requires the recorded upstream output digests and execution counts to match. This catches changes in shared behavior that could otherwise leave a comparison green when both implementations change together. [Transport correspondence](transport/) separately checks selected Blood sources against bquic and upstream TLS.
