# `verification/`: what was mended after the review, and what is proposed

Branch `vulti-wip/review-verification`, from main `e341af2a`. Follows [verification.md](verification.md). Run on Linux x86-64, 4 cores, with the Linux builds of Blood 0.0.22, 0.0.23 and 0.0.27. Not run on a Mac.

Main moved while the review was written: `verification/` went from 45 bundles (3,320 obligations, 234 contracts) to 82 (5,290, 479). The review covered the first 45. The 37 added since were read for this branch, by their stagers, specifications and READMEs; none of their proofs was regenerated.

Main moved again while this branch was written, to 96 bundles (5,896 obligations, 564 contracts), and it was merged in at `e1ff0590` with a merge commit. Nine folders came with that merge; they have since been read in the same way and have their four lines. The same author also began accepting the Linux build hashes in the scripts on main; the merge keeps this branch's version, which compares no hash. While the other author keeps pushing to `verification/`, every merge of this branch will meet the same three files: `README.md`, `inputs.json` (run `pin-inputs.py` after), and the first lines of the run scripts.

## Done on the branch

### 1. READMEs say what was shown

- `verification/README.md`: the headline is a statement of scope. The counts and their make-up are written by `makeup.py` between two markers, and `check-evidence.py` fails when they are stale. The figures are in the README and follow the tree.
- "Port equivalence" is now "Comparisons with the originals", and says that no bundle proves a shipped function equal to its original. "Decoy isolation" is "Decoy guards". "Mutual exclusion" is gone from the slot-lock line, which now says exclusion is assumed.
- Every bundle README begins with four lines: what the proof is of, what it shows, what it assumes, what it does not show. `verification/cic/README.md` is the same as one table, and covers the bundles that have no README of their own.
- The three changes to product code that came with the proofs are described as changes, with how each is tested.
- Not touched: the root `README.md` section "Port verification", which has the same kind of sentence ("16 pairs of projections agree", "Montgomery outputs agree"). It is not in `verification/`.

### 2. Scripts run without editing

- `verification/env.sh`: the compiler and every path come from the environment. No build hash is compared (it differs by platform) and no `~/Dev` default remains in any script, stager or README.
- Three compilers, three pins:
  - `blood` on PATH for the core suites: the version in `BLOOD_VERSION`.
  - `BLOOD_NET` for the network packages: 0.0.23.
  - `blood` on PATH for `cic/run.sh`, which builds the proof tools: 0.0.22, whatever `BLOOD_VERSION` says.
- Each has an override (`VB_BLOOD`, `VB_BLOOD_NET`, `VB_BLOOD_PROOF`), as `harness-*/build-blood.sh` has.
- `pin-inputs.py` rewrites the hashes in `inputs.json` after a deliberate change. There was no tool for that in the repository.
- Run unedited here: `end-to-end.sh` (23 tests), `run.sh`, `red-before.sh`, `cic/history/test.sh`, `cic/storage/test.sh`, `check-evidence.py` with the new workflow log. `cic/run.sh` was not run again after the change of its first lines; the replay and the regeneration of the first 45 bundles were run before it, with the pin edited by hand.
- The prover patches are now ten, not three: `path-budget`, `contradiction`, `mask-bound`, `signed`, `signed-trunc`, `signed-compare`, `signed-mask`, `swap`, `lower-signed`, `elab-signed`. The README names each and says which change the statement being proved (see "Open" below).

### 3. Tests that are red before the mends

`verification/red-before.sh` (3 seconds) checks out the source before `cd545c3b` and runs the tests on it and on the present source.

| Mend | Test | Before | Now |
| --- | --- | --- | --- |
| A slot that cannot be read no longer counts as absent | `cuts_tests.blood` "newer epochs survive … an unavailable read" | fails | passes |
| A failed unlink is reported | "deletion reports unlink and settlement errors …" | fails | passes |
| An unreadable main file stops a delete | "deletion rejects an unavailable writer lock or unreadable main metadata" | fails | passes |

- `storage/test.py` could not stage the older source; it can now.
- The pairing change of `cd545c3b` is taken back on the owner's word: `blood/pairing/pairing.blood` is again the file of 28 December, with the Rust's order (the AEAD call, then the refusal; `pairing.rs:713-727` at `3f6bfc16`), on `vulti-wip/review-core` at `1eccce94`, which this branch has merged. `harness-pairing` there is 10 of 10. The two certificates that pinned the other order (`cic/history`, `cic/pair_port`) were staged and proved again against that file and pass the unpatched checker; `history/stage.py` now stops if either method's order changes. The reading check `order.py` that this branch had added is removed with the change it guarded.
- Not covered: the slot lock tests (`blood/ui_app/tests/slot_lock_tests.blood`). They need the UI toolkit and its standard library store, which this machine does not have. By reading, tests 1 and 2 fail on the older source.

### 4. ML-DSA signatures whose z is too large

- Vectors: Wycheproof `mldsa_65_verify_test.json` at C2SP/wycheproof `cb2308fa`, SHA-256 `1ca235f6…9034`, fetched and checked by `vectors/wycheproof/fetch.sh` (1.7 MB, not committed). 210 cases: 79 valid, 131 invalid, 52 of those flagged `InfinityNormViolation`.
- `verification/algorithms` runs all 210 through `mldsa.verify` (`wycheproof.py`, `wycheproof_tests.blood`), with a control that an altered verdict fails.
- On the shipped code: 210 of 210. With the z-norm check deleted from `mldsa.blood:332`: the suite fails, first at tcId 84. The mutant accepts that signature, so the failure is by verdict, not only by the kind of error.
- The same deletion passed all 402 NIST cases before.
- `end-to-end.sh` now expects 5 tests in `algorithms` and 23 in all; `end-to-end.log` is this machine's run.
- The core session was told the file, commit and digest, so that the Rust-differential side can use the same copy.

## Proposed, not done

### 5. The stored certificates out of the main tree

Facts: 82 `.bproof` files, 124 MB of the folder's 127 MB. Each carries the same prelude of about 1.4 MB, so together they compress to 5.8 MB with `xz` (75 MB with gzip, which is about what Git stores for each regeneration). The repository's pack is 432 MiB.

Proposal:

1. One archive, `verification-evidence.tar.xz`, on a branch of its own with no shared history (`vulti-evidence`), one commit for each recorded regeneration. Not a release asset: a branch needs no extra permission and is fetched by name.
2. In the main tree stay the small text receipts beside each bundle (`.log`, `.spec.lock`, `.recheck`), and `inputs.json`, which already has the SHA-256 of every `.bproof`. So the archive's contents stay pinned from main, file by file.
3. `verification/evidence/fetch.sh`, shaped like `vectors/acvp/fetch.sh`: fetches the branch, unpacks into `target/evidence`, checks every file against `inputs.json`.
4. `cic/run.sh --replay` and the forty `*/run.sh` read bundles from `${EVIDENCE:-target/evidence}` in place of `$here/evidence`. `check-evidence.py` does the same and says "run fetch.sh" when the folder is absent.
5. History is not rewritten. The 432 MiB stay; the tree stops growing by about 75 MB for each regeneration.

The alternative is to store none and regenerate. The run already compares its verification-condition digests with the stored logs (`check-evidence.py --rebuild-log`), and on this machine they matched. It costs 40 minutes for the first 45 bundles, and needs the Rust original, Cargo and Go caches and Lean. I would keep the archive.

### 6. What belongs in the gate

Cheap, and shown to catch real faults (each mutation was run):

| Step | Time here | Catches |
| --- | --- | --- |
| `end-to-end.sh` | 1 to 2 min | a wrong nonce prefix, a missing wipe on a bad tag, a hint or z-norm check removed from ML-DSA verify, a wrong TOTP mask; pairing, recovery, lifecycle and mirror models |
| `run.sh` | 2 min | the finite models and overlay tests over the unmodified packages |
| `red-before.sh` | 3 s | the three storage mends and the pairing order |

What they need on the gate machine: a clone of upstream Blood with the pinned `pkg/verify` commits (`BLOOD_SRC`), the 0.0.23 compiler (`BLOOD_NET`), the ACVP and Wycheproof files (28 MB, fetched once), and one RustCrypto fixture that `aead/vectors.py` reads from Cargo's registry. That last one should be fetched like the others; it is the only reason the gate would need a Cargo cache.

Not for the gate:

- `check-evidence.py`. It fails on any edit to 48 packages, by design: it says the snapshot is stale, not that something is wrong.
- The replay. It checks stored certificates and reads no source, so it cannot fail because of a change to the product.
- The regeneration. 40 minutes and more, 5.7 GB, patched tools, three caches.

A middle step that would be worth having, not written: run the stagers alone. They take seconds, and they stop when a pinned source has changed. That would say, at the gate, "this proof is now of older code", which today nothing says.

## What depends on the compiler version

Tried with upstream Blood 0.0.27 (`#b574eb11`, Linux), not with the fork's `vulti/all-0.0.27`:

| Part | On 0.0.27 | Depends on |
| --- | --- | --- |
| `end-to-end.sh`: lifecycle, mirror, recovery, aead, algorithms | pass, same counts | the test runner's summary line, which the scripts match exactly; `--timeout`; `BLOOD_NO_VERDICT_CACHE` |
| handshake, `cic/history/test.sh` (network packages, recorded on 0.0.23) | pass with `VB_BLOOD_NET=0.0.27` | the `sed` edits of `package.blood` (`, source: .Blood`, `test_deps`), so the manifest's syntax |
| `run.sh`, `red-before.sh`, `cic/storage/test.sh` | pass | upstream `pkg/verify` at `0d07ddcf` and `f3fc22cb` must still compile |
| `cic/run.sh` (replay and regeneration) | **does not build**: `std/mem.blood:53`, `sealed_field_write`, in the standard library of `fe71aaef` | the proof tools are upstream's `feat/formal-verify` at `fe71aaef`, built with `blood build --dev`. They need a 0.0.22 compiler to build until upstream moves that branch. The eight patches apply to `fe71aaef` only. |
| `ui.sh` | not run | Blood 0.0.25 and the UI toolkit of that version |
| `network/full.sh`, `sweep.py`, `regressions.json` | not run | recorded test counts on 0.0.22 and 0.0.23; a new compiler means recording them again |

Two things follow for the move:

- The proofs do not move with the product's compiler. They are about the intermediate form that the proof tools' own front end makes at `fe71aaef`, and about that revision's standard library. Building the product with 0.0.27 does not make them stale and does not make them say anything about what 0.0.27 compiles.
- The stored logs and READMEs name compiler hashes of the Mac build. They are records of a run, and stay as they are.

## Open, for others

- The disk layers without `checked_read` (finding 1 of the review) are not mended here.
- Seven of the ten prover patches change `compiler/proof/cic/lower.blood`, which writes the statement to be proved: `path-budget`, `signed`, `signed-trunc`, `signed-compare`, `signed-mask`, `swap`, `lower-signed`. An eighth, `elab-signed`, changes how a contract's own text is read: before it, `a >= 0 - 3328` was read as `a >= 0`. No other bundle's contract has such a difference. The signed ones add facts about signed arithmetic, comparison and bit operations to a path as hypotheses. A wrong one would make a false statement about the code provable, and the unpatched checker would accept it, since it checks the proof of the statement it is given. By reading, the rules are right. This is the fork session's subject; the README now has a table of the ten.
- The bodies of the eighteen newer bundle READMEs keep their sentences ("agreement", "parity", "exact"). The four lines now at the top of each say what holds; the sentences below them were not all rewritten.
- Found while reading the newer bundles, recorded in their READMEs' top lines: `power2round` and `decompose` differ from libcrux on negative inputs (libcrux normalizes first), `use_hint` differs for a hint other than 0 or 1, and `check_ek` tests coefficients where libcrux compares a reserialized key. Each is outside the stated domain of the Blood function; whether every caller stays inside it is not shown anywhere.
- A second change to product code came with the newer bundles: `blood/net/iroh/relay/client.blood` (c00ddcc0) refuses a second login challenge before signing. It brings the port in line with iroh-relay 1.7.0 and it is on a signing path. It has a test (`relay_tests.blood:233`), red before by reading, with no recorded run on the older source.
- `bulk_port`'s Lean checks rest on `Lean.ofReduceBool`, that is, on Lean's compiled evaluator as well as its kernel. `check-lean.sh` does not restrict which axioms appear.
- A correction to the review: it cited the Rust `seal` as `pairing.rs:672-685`. That is the line in a later revision. At the pinned `3f6bfc16` it is `pairing.rs:713-727`.
- Two stored "before" runs are not red runs. `cic/store_port/evidence/pre-fix.log` and `cic/storage/evidence/adapters-before.log` were made with a test that asserts the old, faulty outcome, so they pass on the older source. The READMEs now say so. `red-before.sh` does not yet cover these two mends (the filler retry of 61852d39 and the forwarded disk calls), nor the worker change of c66496ca, whose new test would pass on the older code by reading.
- Four test disk layers still take the failing defaults of `checked_read` or `checked_remove`: `Held`, `Told`, and for `checked_remove` `Stuck` (`core_tests.blood`) and `Full` (`screens_tests.blood`). No test runs the mended platform layers (`Lent`, `Files`, `Disks`) themselves.

## After main moved again (merge at `efc0f2f7`)

- The core, network and transport reviews are on main and merged here. Every bundle's stager was run on the tree before and after: all stage the same text as before, so no certificate was regenerated. Whole-file pins were updated for `stored.blood`, `keys.blood`, `device.blood`, `places.blood`, `work.blood`, `jobs.blood` and seven relay files.
- One stager stopped: `cic/vault_port` looked for the line that counted code points in the UI's passphrase rule. Main now counts what a person sees as one character, as the Swift app does (`ea3c3234`). The stager reads the new line; what it stages is unchanged, and the READMEs say so.
- One test changed: main's slot removal (`cb07527c`) removes the main vault's files first, tries every slot and reports a failure at the end. `cic/storage/fixtures/cuts_tests.blood` expected the earlier order and is brought in line; it is still red on the source before `cd545c3b` (`red-before.sh`).
- Delete vault in the decoy now takes the slots' lock (`6272c856`); the lines here that said it did not are corrected.
- `pin-inputs.py --since <commit>` updates the bundles' whole-file pins for sources changed since that commit. After any later change to a pinned source: run it, then the stagers; a stager that stops names the line that moved.
- `blood/net/iroh/server` is gone; `network/README.md` no longer points into it, and its recorded count of 907 network tests is of the older tree.

## The certificates out of the tree (done)

As proposed in section 5, with one change that made it smaller: the certificates are fetched into the places where the scripts already read them, and Git ignores them there. So no run script changed. `verification/evidence.py fetch` takes the one archive from the branch `vulti-evidence` (3.6 MB for 96 certificates), refuses it unless its SHA-256 is the one in `verification/evidence.sha256`, and refuses any member that `inputs.json` does not name with that content. `check-evidence.py` and `pin-inputs.py` say to fetch when the certificates are absent. Tried: a fetch into an empty tree, then `check-evidence.py` green; a wrong digest in `evidence.sha256`, refused with nothing written.

Packed anew on 31 December from the tree of `vulti-wip/app-0.0.27-c` 6df300b7 (the same certificates as `app-0.0.27-d` dcdae436) after the certificates regenerated since (history, pair_port, isolation, decoy_restore, decoy_selection, storage, slot_history, slot_faults, slot_authority): 96 certificates, 3.6 MB, SHA-256 `c6e2a212…288b`. A replay runs `evidence.py verify` first and fails when a certificate is missing or is not the named one.
