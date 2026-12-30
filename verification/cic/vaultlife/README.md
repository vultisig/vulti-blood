# Vault decisions: fragments of the port against hand-written readings of Rust and Swift

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Small functions assembled from text cut between markers in twelve shipped Blood files, with hand-written scaffolding and with each cryptographic or collection step replaced by a Boolean parameter. The postconditions are written by hand in `reference.py` from the cited Rust and Swift lines; only numeric constants are read from the originals. Twelve Blood and eleven Rust and Swift files are pinned whole by SHA-256.
- **Shows:** Each fragment has the outputs its hand-written postcondition states.
- **Assumes:** That each postcondition says what the Rust or Swift does. Formation: `deals == 3`, `two || (!duplicate && !named)`, `!two && !duplicate`; these leave out the inputs where the port refuses a share and the Swift app does not. Admission: target and postcondition are generated from the positions of the same list of strings in the two sources, so it shows that those strings occur in the same order.
- **Does not show:** That the port and the originals take the same decisions on all inputs. No differential run belongs to these bundles.
<!-- scope:end -->

[The seven bundles](evidence/) contain 61 Blood total contracts with 501 discharged goals and four further induction theorems. The standalone checker checks all 65 named results. **These are proofs about selected decisions and state transitions.** They do not establish equivalence of complete compiled programs.

| Bundle | Rust reference | Swift reference | Blood only | Goals | Additional induction theorems |
| --- | ---: | ---: | ---: | ---: | ---: |
| formation | 0 | 7 | 2 | 121 | 0 |
| combining | 8 | 0 | 1 | 50 | 2 |
| restore | 7 | 2 | 0 | 76 | 0 |
| credentials | 9 | 1 | 0 | 76 | 0 |
| rotation | 0 | 8 | 0 | 50 | 2 |
| records | 11 | 0 | 0 | 99 | 0 |
| admission | 5 | 0 | 0 | 29 | 0 |
| **Total** | **40** | **18** | **3** | **501** | **4** |

The Rust projections account for 315 goals, the Swift projections for 164, and the local checks for 22. The three local contracts are `ready`, `create_ready` and `keep_stamp`. Counts describe checked contracts. Some cover related decisions or a predicate also checked in another suite.

## How to reproduce

Use the Blood source tree with the experimental producer and stock standalone rechecker built by the parent suite. From the repository root run

```sh
export VULTI_RUST=/path/to/clone/of/vultisig/vulti
verification/cic/vaultlife/run.sh "$PROVER_ROOT" .
verification/cic/vaultlife/run.sh "$PROVER_ROOT" . --replay
```

The first command checks all four Rust harness revisions and reads pinned git objects from the local clone. It stages the Blood code, verifies the specification locks, regenerates the proofs, and checks the named headlines and stored checker verdicts. Replay checks the saved bundles alone and requires no upstream clone. The maintainer option `--record` updates the certificates, headline lists, verdicts and specification locks after review.

## What connects the two sides

[Upstream binding](upstream.py) checks the `vulti-core` dependencies of harness/merge, harness/actlog, harness/vault and harness/emergency at [3f6bfc16](https://github.com/vultisig/vulti/tree/3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8). Swift references use the same tree as a comparison baseline. [Original hashes](upstream.sha256) cover the Rust and Swift files. [Port hashes](source.sha256) cover the corresponding Blood inputs. A changed file requires review before reproving.

[Reference contracts](reference.py) translate individual upstream predicates into postconditions. The loader extracts Rust sizes, version numbers, ID ranges, magic bytes and cost bounds, plus Swift lifetimes and reminder intervals. The translations of control flow, standard library semantics and input correspondences are manual. [Staging](stage.py) extracts the port's decision expressions, retains the enum algorithm mapping and co-signer predicate, or reduces larger bodies to checked guards over scalar inputs. Ordered source checks and full-file hashes fail closed on drift. In the admission suite the stager orders operations independently on each side and generates a Rust-side specification and Blood-side early returns. The kernel checks the resulting Blood contracts. The extractor, source translations, BIR lowering and compiler remain outside the kernel.

## Scope by bundle

- **Formation.** On the inputs the preconditions leave in, the port's fragments meet a hand-written reading of Setup.swift for guest assignment from the initial single-use state, other participant selection, the host's sender and destination guards after the three dealings, guest share guards, and public-key agreement for one-device creation and guest emergency keys. Messages are already decoded. On the three-device path Swift checks a host sender of 1 and expects a single peer response. Blood additionally rejects a host share addressed elsewhere or already seen and rejects a duplicate peer share. Those common-domain conditions are explicit preconditions. Neither scheduler equivalence nor all malformed traffic is covered.
- **Combining.** Both Blood copies of the selected merge methods must agree after namespace substitution. The contracts cover filtering deleted and unrelated revisions, taking the oldest nonzero creation time, field timestamps, Rust's last-on-equality maximum, the merge/no-merge decision, compacted stamp reads and TOTP algorithm ordering. Field equality, value order and password history equality are shared input facts. [Induction](combining.proof) shows the winning timestamp never decreases and dominates every earlier candidate for arbitrary fold lengths. No proof establishes the order or equality of secret values, full tie resolution over reordered collections, or full merge convergence.
- **Restore.** Rust backup.rs and vault.rs supply framing, key identity, per-blob validation, cursor advance, rejection of overflow or truncation, and exact end of input. The cursor projection leaves the current offset on failure and `blob_accepted` proves the success bit separately. Assumptions include 64-bit offsets, decoded integers, shared equality and digest outcomes, and a previously validated header length for partitioning. Swift's last-backup comparison and reminder expression agree on whole seconds when adding seven days fits. Blood avoids the addition overflow. No proof covers filesystem I/O, JSON decoding or file contents.
- **Credentials.** The emergency.rs comparisons cover code share ID and spare format, decoded sizes for legacy and current QR versions, cost bounds, picture formats, decoded body sizes, emergency share selection and signing-root admission, and the order tried during two-key restoration. Version selection and length admission are separate steps. Point matches and validity of cryptographic results are inputs. Swift's passphrase decision agrees for a common trimmed length and normalized-name comparison. Swift counts grapheme clusters, and since ea3c3234 so does the Blood UI; both cores count code points. This can differ for combining sequences. No text-level equivalence is claimed.
- **Rotation.** Storage.swift comparisons cover pending membership on a real vault's rekey, confirmation of one device, discarding an empty pending set, and decoy confirmation for the requested epoch. Stale-copy reload, error recovery and save order are outside the projection. CodeAsks.swift comparisons concern a decoded answer to one existing ID, the first-answer flag, outstanding asks and expiry. Times are common integral seconds with room for the 120-second addition. [Induction](rotation.proof) shows that an answered flag stays set and the pending set can only shrink through confirmations. Reusing IDs or starting another key epoch resets the model.
- **Records.** The Rust vault.rs comparisons cover the public-key checks, per-candidate cached-version choice, rejection of invalid tags, classification of unsigned proposals and authenticated records, mandatory backup tags, rejection of TOTP pieces on authenticated save, tombstone cleanup, co-signer eligibility, quick-store TOTP routing and local-envelope framing. The projected code state distinguishes absent, whole and piece. The observation for deletion is whether history or a URL remains. Equivalent iteration order, decoded fields, primitive outcomes and a valid device ID for quick-store routing are assumed. The check does not show that proposal acceptance is later authorized or that memory is wiped. Different iteration orders can select different equal-time records.
- **Admission.** Five contracts compare the first failing selected operation or success for ordinary creation, decoy creation, unlock, two-share restoration and the parsed backup-header path. Each shared Boolean represents a corresponding primitive's success. The symbolic stage IDs are internal labels. The projection abstracts differences in error encodings, omits successful representation conversions, and requires valid internal scalar and public-key conversions. Header comparison starts after the caller's opening and ownership checks. The result establishes precedence among the selected checks under those assumptions. Primitive correctness, key material, returned values, side effects and cryptographic security require separate evidence.
