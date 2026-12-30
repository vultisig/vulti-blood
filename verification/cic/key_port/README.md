# Emergency keys: four guards cut from the source, four decision models

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Frames: `is_key_id` whole, and three guards cut from `blood/emergency/emergency.blood`, against constants and four size arms read from `emergency.rs`. Recovery: `select_id`, `signing`, `restore`, `open_id` and their tables, all written by hand in `stage.py`. Both files are pinned by SHA-256.
- **Shows:** The cut guards accept exactly the stated IDs, lengths, formats and work factors. Each hand-written decision function meets its hand-written table.
- **Assumes:** In the recovery group, that the function and the table, two writings by one author, say what the Rust and the Blood do. Epochs, point equality, authentication and validity are free inputs.
- **Does not show:** Anything about `share_for`, `restore_pair` or `HiddenKey.open` beyond the order of quoted fragments; decoding, the AEAD, or the key material returned.
<!-- scope:end -->

Eight total Blood contracts discharge 119 goals across 100 paths, including 19 safety checks. The reference is [Vulti emergency.rs](https://github.com/vultisig/vulti/blob/3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8/crates/vulti-core/src/emergency.rs) at the [emergency harness](../../../harness/emergency/Cargo.toml) pin. [Staging](stage.py) reads that Git object and the [Blood module](../../../blood/emergency/emergency.blood) and checks [both file hashes](sources.sha256). It reads the Rust ID order, format constants, size formulas and work bounds independently of Blood's constants.

## Frame admission

The [frame certificate](evidence/key_frames.log) covers arbitrary byte slices, including empty slices. It checks the actual short-circuit loads and length arithmetic. The projections replace success and failure with true and false.

* `is_key_id` copies the entire function. Only 4 and 5 are emergency IDs.
* `code` extracts the guard from `seal_emergency_code`, passing the share ID separately. It admits ID 4 with a 145-byte spare beginning with format 4.
* `picture` extracts the prefix of `HiddenKey.open`. It admits format 4 at length 145 and format 3 at length 113.
* `header` takes the decoded bytes of `parse` as a slice. It checks the minimum length before loading the version, then runs the extracted size and work checks. The Rust match arms generate the postcondition. [Two hand proofs](header.proof) discharge rejection of a wrong size for version 4 and of unknown versions.

| Version | Decoded bytes | Body bytes | Sealed spare bytes |
| --- | ---: | ---: | ---: |
| 3 | 130 | 84 | 0 |
| 4 | 243 | 84 | 113 |
| 5 | 162 | 116 | 0 |
| 6 | 307 | 116 | 145 |

All four versions require a log₂ iteration count from 10 through 24 inclusive. The table shows the components used to derive each accepted total. Parsing the text prefix, hex decoding, decryption and slicing the decrypted body remain outside this gate.

## Recovery decisions

The [recovery certificate](evidence/key_recover.log) checks manually translated control flow. Staging checks the ordered fragments in both sources. It unfolds the two key IDs and represents the outcomes of cryptographic or map operations as shared Boolean inputs. In the recovery group both the decision functions and their postconditions are written by hand in stage.py; neither is cut from emergency.rs or emergency.blood.

* `open_id` tries ID 4 before 5. Failed authentication allows another attempt. A malformed body after successful authentication ends the search (1). Two failed attempts give Decrypt (0). Success identifies the chosen ID.
* `select_id` requires equal epochs and picks the first matching P-384 verification share. Zero represents EpochMismatch. `signing` checks the signing root for that same ID when both parties have one. Its outcomes are EpochMismatch (0), omit root (1), and include root (2).
* `restore` returns NotAPair (1) on unequal epochs, OtherVault (2) when neither ordering matches, and BadPoint (3) if public conversion fails on the first matching ordering. On success it returns the ID assigned to the first input, determining which input becomes share 4.

These contracts assume common observations for point operations, successful inversion for distinct IDs, map lookups, authentication and scalar validity. They do not establish the source translation, the cryptographic primitives, returned key material, caller composition, erasure or compiler correctness.

## Reproduction

Use the [parent toolchain](../run.sh) from the checkout. Rebuilding requires the upstream Git objects in `$VULTI_RUST`.

```sh
verification/cic/key_port/run.sh "$BLOOD_BUILD_ROOT" .
verification/cic/key_port/run.sh "$BLOOD_BUILD_ROOT" . --replay
```

The first command audits the sources and rebuilds against both locked specifications. Replay reads saved bundles alone. Both check every named headline with strict recheck for [frames](evidence/key_frames.recheck) and [recovery](evidence/key_recover.recheck).
