# Pairing and threshold unlock: hand-written summaries of the Blood and the Rust

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Seven table-like pairs (purpose, role, code, three wire layouts, DER width) generated from constants and match arms read from `pairing.blood` and from excerpts of the Rust at 3f6bfc16 (`audit.py` re-reads them from Git). Ten decision pairs (seal, open, next, response, auth, complete, begin, partial, final, contribute) written by hand in `projections.blood`, both the `rust_` and the `port_` side. Eight Blood files and four Rust files are pinned whole by SHA-256; substrings must occur in order.
- **Shows:** The constants, tables and field offsets of the two sources are equal. For the ten decisions: the two hand-written summaries return the same status code.
- **Assumes:** For the ten decisions, that each summary says what its source does, and that every primitive gives the same result on both sides: each signature check, key agreement, ID check and AEAD result is one Boolean passed to both. Four pairs are the same text on both sides.
- **Does not show:** That the Blood pairing or unlock behaves as the Rust does. No differential run belongs to this bundle; `harness-pairing` is the test of that. Recorded differences: Blood refuses an exhausted counter before the AEAD call, truncates DER to 256 bytes, and checks a 16-byte minimum in `open`.
<!-- scope:end -->

The [pairing harness](../../../harness-pairing/Cargo.toml) and [unlock harness](../../../harness-unlock/Cargo.toml) both target Vulti Rust [3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8](https://github.com/vultisig/vulti/tree/3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8/crates/vulti-core/src). The suite checks pairing and threshold-unlock decisions against that revision. It covers **33 total contracts, 224 verification conditions and 19 additional theorems**.

[Staging](stage.py) checks the hashes of eight Blood files and the revision in both harnesses. [Source audit](audit.py) reads four original files at that Git revision and compares their hashes and 31 selected declarations with [rust.json](rust.json). The stager extracts purpose arms, key assignments, numeric constants, frame boundaries and the code modulus. It checks relevant calls and guards in source order. [Scalar projections](projections.blood) express their observable results. The translation is manually reviewed and outside the kernel.

For each of 16 pairs the prover checks each implementation against an [exact postcondition](pair_spec.blood), then [shows](pair.proof) that the two give the same output when every primitive result is passed to both as the same input. The 33rd contract describes a length difference. Three additional induction theorems extend equality to histories.

## Pairing

- Purpose decoding covers all bytes. Tags 1 through 6 denote Pair, Unlock, Reshare, Share, Sync and Cosign. The other values yield Malformed.
- `offer_wire`, `reply_wire` and `finish_wire` identify the field at **every byte index** or report out of range. They check the 116-byte offer and the 6,559- and 6,381-byte fixed prefixes of the response and finish respectively. The final DER width is an input. Tags 1–8 denote identity, ephemeral key, encapsulation key, ciphertext, ML-DSA key, confirmation tag, ML-DSA signature and DER signature. Tags 9–12 denote version, purpose, session ID and QR secret. These are layout results. Values within each field are assumed equal.
- `response` covers the length and point-decoding order through the signed trailer. `auth` covers first matching pin outcomes, shared point validity, tag and both signatures. `complete` covers the responder's length, pinned PQ identity, tag and signatures. The fixed-size PQ public-key conversion is assumed successful once the signed trailer is long enough. The status encoding is 0 for success, 1 for Malformed, 2 for BadPoint, 3 for UnknownDevice, 4 for HandshakeFailed and 5 for Decrypt. A successful stage permits the next stage. Identity callbacks, RNG and the remainder of message construction can still fail.
- `role` proves the send and receive selection for both endpoints using arbitrary key labels. `code` proves equality of the numeric six-digit code for every common big-endian 32-bit word. Formatting, key derivation and equality of the underlying words or secrets remain assumptions.
- `open.history` and `seal.history` prove equality of statuses and directional counters at every step, starting with equal counters and using common operation outcomes and lengths. Rust’s AEAD is assumed to reject ciphertext shorter than 16 bytes. This covers arbitrary sequential calls on a live direction with no external counter writes.

**Two boundaries matter for compatibility.** Rust encrypts before attempting the checked increment. Blood now rejects LAST before encryption. Both preserve the counter and return Malformed at LAST. This deliberate hardening changes the call sequence. Rust appends the returned DER vector, while the Blood callback uses a 256-byte buffer and caps nonnegative reported lengths. The cap preserves widths through 256 and shortens larger reported lengths. Equality of complete wire layouts requires equal effective widths.

## Partial unlock and combine

The same control projection is checked against the Ed25519, P-256 and P-384 combine paths. `contribute` compares membership and point-conversion outcomes given successful random generation. `unlock_history` starts at the count and ID checks, folds over exactly the first threshold entries and compares the final point-conversion status. An earlier error persists so later failures cannot mask it. The status codes are 0 for success, 1 for NotEnoughDevices, 2 for BadDeviceId, 3 for EpochMismatch, 4 for BadPoint and 256 + device ID for BadPartial. Need and have are common inputs. The count-error payload itself is outside the status encoding.

The proof assumes equal ID-check results, membership, both proof-verification outcomes and coefficient and point-conversion outcomes. It does not prove group arithmetic, signatures, AEAD internals, payload bytes, full vault unlocking, authorization, wiping or side-channel behavior. The trusted base includes the source projections, compiler frontend, intermediate representation translation, contract elaboration and proof checker.

## Reproduce

From this directory use the [proof toolchain](../run.sh) and a Git clone containing the pinned Vulti revision.

```sh
export VULTI_RUST=/path/to/clone/of/vultisig/vulti
./run.sh "$PROVER_ROOT" ../../..
./run.sh "$PROVER_ROOT" ../../.. --replay
```

The first run audits the sources and regenerates against the pinned specification and VC locks. Replay checks the stored certificate only. Both require strict independent rechecking of all 52 named results. See the [proof log](pair_port.log) and [strict verdict](pair_port.recheck).
