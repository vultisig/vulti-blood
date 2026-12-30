# Review of `verification/` (30 December)

Reviewed at main `c513f7a1`. Machine: Linux x86-64, 4 cores, Blood 0.0.22 `#22a8a91f` and 0.0.23 `#304e45c1` (the Linux builds of the pinned versions). Nothing on main was changed. All runs were in scratch copies.

**Short verdict.** The artifacts reproduce: every stored certificate rechecks, a full regeneration gives the same verification-condition digests, and the model and vector suites pass. What they establish is much smaller than the README's headline suggests. More than half of the 3,320 "verification conditions" are branch paths of four character classifiers, about half of the contracts are hand-written projections, and the proofs named "mutual exclusion", "decoy isolation" and "port equivalence" assume or define away the property in their title. The one behavioural change that came with this work (`cd545c3b`) appears to break saving on Android and in two other disk layers, and moved a check in the pairing nonce path without a red-before test.

## Findings, most severe first

### 1. The "fail closed" storage fix breaks every disk layer that was not updated (regression, by reading)

- `blood/ui_app/core/device.blood:10` adds `fn checked_read(_name: str) -> Option<Option<Vec<u8>>> { .None }`. The default means "I/O failure".
- `blood/ui_app/core/stored.blood:336` (`newer_in_slot`) and `:560` (`Stored.is_main`) now do `let .Some(found) = app.device.Disk.checked_read(...) else { fail unwritten() }`. `newer_in_slot` is called on every `Stored.sealed()` (`stored.blood:371`), which is every save.
- These layers implement `Disk` and do not override `checked_read` or `checked_remove`:
  - `android/ui_shell/phone.blood:246` `Lent`, the Android app's disk (`android/ui_shell/entry.blood:55`, `:187`).
  - `mac/ui-shell/extensions/fill/fill_ext.blood:48` `Files`.
  - `web-demo/blood/web/account.blood:34` `Disks`.
  - `checks/walks/walker/world.blood:27` `Bad`, and the test layers `android/ui_shell/tests/worker_tests.blood:5`, `blood/ui_app/tests/d_drops_tests.blood:56`.
- Consequence: through those layers every save and every `is_main` fails with `unwritten`. `Stored.remove` fails too, because `checked_remove` has the same default.
- Not run: I did not build the Android app or the walks. This is from the source, where the default and the caller are unambiguous. Whoever reviews Android, Mac and the walks should run one save.
- `verification/check-evidence.py` does not notice: appending a line to `android/ui_shell/phone.blood` still prints "Sources and receipts match".

### 2. The proofs with the strongest titles assume their conclusion

Read by hand, because the prover has no vacuity check (finding 5).

| Bundle | README claim | What is actually shown |
| --- | --- | --- |
| `cic/concurrent` | "a conditional mutual exclusion invariant" (`verification/README.md:22`) | `lock.proof:6` takes as hypothesis `forall i, grant i = false \|\| active i = 0` (no grant while occupied) and concludes at most one holder, which is the first conjunct of the postcondition (`ret <= 1`). The only shipped code proved is the one-liner `may_run(slot, held) = !slot \|\| held` (`patient.blood:119`). The tie to the lock code is seven substring-presence checks (`concurrent/stage.py:17-23`). `remove_all` (`stored.blood:567-585`) deletes every slot and calls `prepare()` with no `alone(WRITING)`. |
| `cic/isolation` | "proves preservation across arbitrary histories of seven projected guards" (`README.md:18`) | The step hypothesis fixes `decoy = true`, and the policy's first line is `if decoy { ret == prior }`, so the induction proves "if no step changes the value, the value is unchanged". The real content is a regex check that seven functions begin with `if …decoy… { return }`. |
| `cic/storage` | "conditional epoch monotonicity and failure propagation through arbitrary sequences of represented writes" (`README.md:23`) | `epoch_step` is a hand-written four-line model with precondition `marked == false \|\| disk <= local` (`storage/stage.py:84`), restated as hypothesis `sound` in `epochs.proof:8`. Monotonicity for the cached branch is that precondition. `mark_of`, `round`, `write_held`, `load_from` and the lock layers are not pinned. The decoy's `sealed()` reads its slot outside the lock (`session.blood:480` then `:419`; `keys.blood:98`; `setup.blood:542`), and `Stored.write_at` (`stored.blood:395`) has no epoch check; the model orders the read under the lock. |
| `cic/threshold` | "covers the projected admission gates … across the three unlock implementations" (`README.md:17`) | Three hand-written Boolean functions. No code is extracted. The tie is that eight substrings occur in order inside `combine` in three files; replacing `let ok2 = …` with `let ok2 = ok1` in `unlock_ed.blood:93` would pass. |
| `cic/history` | "arbitrary sequential histories … cross-peer ordering under an explicit authenticated-origin assumption" (`README.md:21`) | The best-tied of this group: a projection of the counter updates in `Session.seal`/`open`, pinned by whole-function SHA-256. The ten lemmas are arithmetic on any sequence obeying it. The cross-peer lemmas assume the sender/receiver correspondence. Other writers of `.counter` and `Direction.nonce()` are not pinned. |
| `cic/pair_port`, `handshake` (non-dispatch), `vaultlife` | section title "Port equivalence" (`README.md:7`) | Both sides of every "parity" theorem are models written by the same author, with every cryptographic check a shared Boolean input. Several pairs are textually identical (`pair_port/projections.blood:115-131`; `tls_peer` and `old_tls_peer`, `handshake/stage.py:84-85` and `154-155`). Each parity theorem has the form "two outputs satisfying the same postcondition are equal". Ties to real sources are whole-file hashes plus substring order. |
| `cic/vaultlife` formation | "Setup.swift and the port agree on guest assignment …" (`vaultlife/README.md:38`) | Preconditions `deals == 3`, `two \|\| (!duplicate && !named)`, `!two && !duplicate` (`vaultlife/stage.py:121-132`) exclude exactly the inputs where the Blood setup rejects and the Swift one does not. |
| `cic/vaultlife` admission | "Five contracts compare the first failing selected operation" | Target and postcondition are both generated from the text positions of the same list of substrings (`stage.py:352-371`). It is a list comparison in Python, restated as five contracts. |
| `cic/gf256` | "compares two production loops with translated Rust loops" (`README.md:12`) | Covers scalar `gf_mul` and `gf_inv`. The "translated Rust" is alpha-equivalent to the Blood text. `gf_mul_all` (`totp.blood:296-319`), the routine applied to share bytes, is tested by `compare.py` and not proved. |
| `cic/framing` | "Size and capacity checks, error selection and output length for seal and open" | The target is the text of `seal`/`open` up to `let subkey:`, wrapped in a new function with the return value appended by the stager. Nothing after the length checks, including the returned length, is covered. |

### 3. The headline count measures branch paths of trivial functions

Recomputed from the 45 `.log` files: 45 bundles, 234 `PROVED` lines, 3,320 goals, 66 theorems. The arithmetic is right.

- `token_byte` is 1,443 goals and `host_byte` 228, for two byte classifiers with 256 possible inputs each, which `network/derp_tests.blood` already enumerates. With `is_white_space` (78) and `is_word` (66), four classifiers are 1,815 goals, 55%.
- In the 25 bundles (84 contracts, 2,263 goals) whose stagers extract shipped functions, 46 contracts and 2,064 goals have a postcondition that is the function body retyped by the same author. Example: `network/stage.py:74` proves `ret == r.end - r.at` of `fn left(r) { r.end - r.at }` under the precondition `r.at <= r.end`.
- 28 of the 76 "extracted functions" (185 goals) are declarations byte-identical to upstream bquic and Blood TLS. For the 14 DER and TLS record contracts the spec and proof are upstream's as well. `reference/transport/audit.py` "identical" is a text hash.
- 126 of 234 contracts are projections by the inventory's own count (`COVERAGE.md:3`).
- Six goals concern arithmetic on possibly secret values (ML-KEM compress/decompress, `sign_mask`, hex `digit`). No goal covers a key, nonce, MAC or AEAD computation. The TLV parser `DerReader.next` is not a target.

### 4. Pairing nonce path changed, with no red-before test and no write-up

- Change: `blood/pairing/pairing.blood:952-953`. `if s.send.counter == LAST { fail .Malformed }` moved from after the AEAD call to before it.
- Against the Rust (`crates/vulti-core/src/pairing.rs:713-727` at `3f6bfc16`): Rust encrypts and then fails on `checked_add`. The Blood order now differs from the original. The caller sees the same result either way: `Malformed`, no ciphertext returned, counter unchanged. So this is hygiene, not a nonce-reuse fix.
- Test: `verification/cic/history/exhaustion_tests.blood` passes 2 of 2 on the pre-fix `pairing.blood` (I ran it with `cd545c3b^`'s file). There is no test that is red before.
- Differential: `harness/pairing` against the Rust is green after the change (10 tests, including `counters`, 374 s).
- This is a change to nonce-counter handling in a cryptographic module. I found no write-up for a cryptographer.

### 5. The prover certifies anything under an unsatisfiable precondition

- With the path-budget prover built by `cic/run.sh`, the contract `pre: now > now`, `post: ret == 12345` on the shipped `since()` gives `PROVED vproof.since [pCIC total]: goals=3/3`, writes a bundle, and the unpatched checker answers `PROOF_OK … strict=true`.
- Without the precondition, a false postcondition (`ret == now - then`) is refused: `OPEN … goals=2/3`, no bundle. So the tools are sound in the ordinary sense and blind to vacuity.
- `check-evidence.py` requires `goals > 0` and `paths > 0`, which a vacuous contract meets. Upstream's DER bundle carries `.satisfiable` theorems; no Vulti-written bundle does.
- By reading, no precondition in the 45 bundles is unsatisfiable. Several exclude the interesting inputs (finding 2; also `left` and `body_of` in `cic/network/stage.py`).

### 6. Toolchain patches: three, not two; the checker is unpatched; the translation is trusted

- `cic/toolchain/` has `path-budget.patch`, `contradiction.patch` and `mask-bound.patch`. `verification/README.md` names the first two. The third is mentioned only in `cic/ids/README.md:7`.
- `cic/run.sh:22` builds the checker from pristine `fe71aaef` before any patch is applied (`:44`, `:104`, `:110`). I confirmed by the order of the script and by running it. All 45 stored bundles pass that checker.
- `contradiction.patch` and `mask-bound.patch` change proof search only. Their output is a term the kernel checks. `mask-bound` relies on `Blood.Arith.nat_land_le_right`, which is in the pristine prelude (`tools/verify/kernel-lean/Reflect.lean:826`).
- `path-budget.patch` changes `compiler/proof/cic/lower.blood`, the step that turns the function into the statement to prove. The checker does not check that step. The patch only changes when lowering gives up (both bounds fail closed), so I see no way for it to drop a path, but the statement side is produced by a patched tool. The README does list "compiler translation" as trusted.
- `mask-bound.patch` also rewords the prover's refutation output from "counterexample (goal is FALSE under known facts)" to "candidate arithmetic model (may contain unconstrained expressions)". Cosmetic.
- "Independent checker" means the kernel in the same upstream repository, built separately. No external Lean check was run (the README says so).
- Negative controls run: `test-contradiction.sh` (52 s) and `test-reference.sh` (75 s) both reject their mutants as described.

### 7. Reproduction needs edits and material outside the repository

| Step | Result here | Time | Needed beyond the repository |
| --- | --- | --- | --- |
| `check-evidence.py` | 45 / 234 / 3,320 / 66, matches | 0.3 s | nothing |
| `cic/run.sh --replay` | 45 `PROOF_OK`, matches stored `.recheck` | 8 m 20 s | upstream Blood clone with `feat/formal-verify` at `fe71aaef`; pin edit |
| `cic/run.sh` (full) | rc 0, 45 bundles, same `VC_LOCK` digests as stored | 39 m 52 s, 5.7 GB build tree | the above, Rust original at `3f6bfc16`, populated Cargo cache |
| `end-to-end.sh` | 4 + 2 + 2 + 2 + 3 + 8 = 21 tests, exact counts | 2 m 3 s | Blood 0.0.23, upstream clone, ACVP download (26 MB), Cargo cache for the Wycheproof file |
| `run.sh` (finite models and overlays) | all green | 2 m 14 s | upstream clone at `0d07ddcf` |
| `cic/history/test.sh`, `cic/storage/test.sh` | 2 of 2, 6 of 6 | 4 s, 3 s | Blood 0.0.23 |
| `toolchain/test-*.sh` | both pass | about 2 m | the full build tree |

- Every script compares `blood --version` with the macOS build hash (`#609f4152`, `#219fa5d2`), for example `cic/run.sh:8`, `run.sh:6`, `handshake/run.sh:7`. The older harness scripts strip the hash because it differs per platform (`harness/pairing/build-blood.sh`). I had to edit eleven pins to run anything. Since `inputs.json` hashes those scripts, an edited copy then fails `check-evidence.py`; I used an unedited checkout for that step.
- Defaults point at `~/Dev/Vulti/...` (`end-to-end.sh:5`, `reference/oracle.py:7`, `handshake/run.sh:5-6`).
- "build43 working tree at b992abfd" in several READMEs is not a commit of this repository. The recorded logs come from it. The results reproduce on main regardless.
- No gate calls anything in `verification/` (`push.sh`, `slow.sh`: no reference).
- Not run: `verification/ui.sh` (needs the UI toolkit clone and its std store), `network/full.sh` (898 tests), `sweep.py` and `build-seam.sh` (macOS linkage), `handshake/origins.py` (needs five upstream trees). The claims "727 ordinary tests across 48 packages" and "898 network tests" are not reproduced.

### 8. The source hashes are a snapshot check, not a binding

- `inputs.json` has 851 entries: 342 files under `verification/cic`, 307 under `blood/net`, 31 under `blood/ui_app`, and 1 to 10 files for each of 22 core packages. `regressions.json` fingerprints all `.blood` files of 48 core packages.
- It fails when a covered file changes: appending a comment to `ui_app/core/session.blood` gives "Changed input or certificate"; removing the ML-DSA bound check gives "Changed package: mldsa".
- A hash mismatch says the snapshot is stale. It does not say whether a proof still holds. That needs the 40-minute regeneration with the patched prover and the Rust original.
- For extracted one-line functions the regeneration does re-read the shipped source, and a semantic edit leaves goals open (their `autolock.mutation`, my `since` run). For projections it re-reads only hashes and substrings, so an edit either aborts staging (whole-file pins: `pair_port`, `history`, `ids`) or passes unnoticed (order-of-substring ties: `threshold`, `concurrent`, `isolation`, `vaultlife` admission; and `gf_mul_all`, the tail of `seal`/`open`).

### 9. Known-answer and Wycheproof runs: sound harness, one gap

- NIST ACVP at `3adf0837`: I enumerated the prompt files. For ML-KEM-768 and ML-DSA-65 every case is selected except `preHash` (105) and `externalMu` (105), which the port has no entry point for. 25 + 180 + 30 + 50 + 52 + 20 + 20 + 25 = 402. Other parameter sets are not in the port.
- Wycheproof XChaCha20-Poly1305: all 280 rows of RustCrypto's `chacha20poly1305 0.10.1` fixture (220 valid, 60 invalid), digest-pinned. I did not compare that fixture with Wycheproof's own JSON.
- Mutations of the shipped code, each run through the suite:

| Mutation | Suite result |
| --- | --- |
| `xchacha.blood`: nonce prefix byte set to 1 | fails |
| `xchacha.blood`: `volatile_zero(out)` on bad tag removed | fails |
| `mldsa.blood:327`: malformed hint no longer rejected | fails (sigVer tcId 31) |
| `totp.blood:336`: `& 0x7f` to `& 0xff` | fails |
| `mldsa.blood:332`: z-norm bound check removed | **passes, 3 of 3** |

- The last row is a gap in the vectors: none of the 30 ACVP sigVer cases isolates the norm bound. Wycheproof's ML-DSA verification vectors would. I did not check whether `blood/mldsa`'s own tests or `harness/mldsa` catch it.
- The negative cases do fail for the right reason: the model requires `Decrypt` and a cleared buffer for the 60 invalid rows and 30,906 modified inputs, and a length or context error is not counted as a rejection for ML-DSA.
- These runs test `split` plus `std.crypto.chacha20_poly1305_*` for XChaCha. The AEAD itself is the standard library's.

### 10. The three claimed faults

| Claim | Code change | Against Rust or released app | Red before? | Crypto, format, keys? |
| --- | --- | --- | --- | --- |
| "Disk callbacks previously ran after lock failure" | `device.blood:175-182` `with_slots`, `:235`; `places.blood:65`; `patient.blood:107`, `:119` | Deliberate departure. The old comment says "Where it cannot be made it goes on without, as the Swift app does (SharedContainer.swift:517)". Now a slot save is refused when the lock cannot be taken; other names keep the old behaviour. In `Folder` the lock file also changes from `.slots.lock` to `slots.lock`. | `slot_lock_tests.blood` tests 1 and 2 would be red by reading. Not run (needs the UI toolkit). The only record is `ui.log`. | No |
| "A simulated read failure let an older epoch overwrite a newer one"; "A failed unlink could be reported as successful" | `stored.blood:336-337`, `:560-561`, `:591-613`; new `checked_read`/`checked_remove` | Real defects of the port's storage layer under injected I/O errors. `Stored.remove` now removes slots before `MAIN`/`ROSTER` and calls `round([])` instead of `level()`; I did not compare that order with `Storage.swift`. Side effect: finding 1. | By reading, `cuts_tests.blood:49-50` and `:77-91` would be red. It cannot be shown mechanically: `storage/test.py` aborts on the pre-fix source (`ValueError`, I ran it), and `evidence/pre-fix-faults.log` is a different four-test set that passed. The fault is injected in a fixture disk; `Stored`, `load_from`, `sealed_in`, the RNG are stand-ins. | No formats or keys. It changes when vault slots are written or deleted. |
| "Sending now rejects exhaustion before encryption" | `pairing.blood:952-953` | Order now differs from Rust; same observable result | No. Green before and after (run). | Yes: nonce-counter handling. See finding 4. |

### 11. Wording that goes beyond what was shown

| Where | Line | Accurate |
| --- | --- | --- |
| `verification/README.md:3` | "Blood discharged **3,320 verification conditions across 234 contract checks**" | "3,320 path obligations, 55% from four character classifiers; 126 of the 234 contracts are hand-written projections" |
| `README.md:7` | "## Port equivalence" | "Port comparison evidence". No bundle proves a shipped Blood function equal to the Rust. |
| `README.md:12` | "compares two production loops with translated Rust loops" | "scalar `gf_mul` and `gf_inv` and a respelling of the Rust text meet one arithmetic spec; the bulk loop is tested only" |
| `README.md:12` | "HChaCha20 compares RustCrypto and Blood at word level" | "two generated word models agree; the SIMD code's correspondence to its model is assumed and sampled 256 times" |
| `README.md:18` | "proves preservation across arbitrary histories of seven projected guards" | "checks that seven functions begin with an early return on `decoy`" |
| `README.md:22` | "a conditional mutual exclusion invariant" | "`may_run` is proved; exclusion is assumed" |
| `README.md:23` | "failure propagation through arbitrary sequences of represented writes" | "five one-line Boolean expressions and a hand-written epoch model" |
| `README.md:24` | "The independent checker builds before the patch is applied." | True. Add that the patched tool produces the statement, and that there are three patches. |
| `README.md:47` | "Vulti's unmodified der.blood" | "upstream Blood's `der.blood`, vendored unchanged, with upstream's spec and proof" |
| `README.md:57` | "Size and capacity checks, error selection and output length for seal and open" | "the length checks before key derivation; nothing after them" |
| `README.md:53` (time row) | "All four callee edges proved" | Proved against the proof branch's standard library, not the one in Blood 0.0.22 or 0.0.23 that builds the product. |
| `cic/crypto/README.md` title | "Blood certificates for security boundary functions" | "certificates for nine one-line validators and encoders" |
| `cic/state/README.md` | "the four copies of `is_live`" | There is a fifth, `blood/sync/v_labels.blood:155`, identical today and unchecked. |
| `cic/ids` | nine copies of `check_ids` pinned | A tenth implementation, `blood/seal/pq_share.blood:57`, uses a different algorithm and is outside the pin. |

The README's own limits paragraphs are candid ("No theorem establishes the security of the full application", "Do not describe the release as formally verified"), and most bundle READMEs state their assumptions. The overstatement is in the headline, the section titles and the one-line summaries.

### 12. Cost

- `verification/` is 67 MB in 464 files. 65 MB is 45 `.bproof` files of about 1.4 MB each, each carrying the same prelude of roughly 2,650 constants.
- Suite times on 4 cores are in finding 7: about 13 minutes for everything except the full regeneration, which is 40 minutes and 5.7 GB.
- Worth a gate, once the compiler pin is by version and not by macOS hash: `end-to-end.sh` (2 min; the ACVP and Wycheproof models catch real mutations), `run.sh` (2 min), `cic/storage/test.sh` and `cic/history/test.sh` (seconds).
- One-off: the full regeneration, the 45 bundles, the transport audit, `COVERAGE.md`. `check-evidence.py` cannot be a gate as built: it goes red on any edit to 48 packages.
- The bundles could be regenerated on demand or kept out of the main tree; that would remove 65 MB.

## Speed, size, re-use

No product code lives in `verification/`, so there is no speed table or binary to compare. The only product changes that came with it are in finding 10; I did not rebuild any app. Re-use: the stagers each carry their own copy of the workspace scaffolding and the `prove` wrapper (`cic/run.sh`, and nine `*/run.sh`); `is_cosigner` is proved in two bundles and counted twice.

## What I did not check

- Android, Mac extension, web demo and walks builds for finding 1.
- `ui.sh`, `network/full.sh`, `sweep.py`, `build-seam.sh`, `handshake/origins.py`.
- The contents of `.bproof` and `.spec.lock` beyond what the checker reports, and whether the kernel itself is sound.
- About 45 of the hand-written `vaultlife` postconditions against their cited Rust and Swift lines; `Storage.swift` and `CodeAsks.swift`.
- Whether callers establish the preconditions of `left`, `body_of` and the ML-DSA rounding (canonical residues).
- The bundle-by-bundle reading was split across three passes; I re-verified the claims I rely on above (unlocked `remove_all`, the tenth `check_ids`, the formation preconditions, the green-before exhaustion test) and corrected one (the four `compare.py` scripts are run by `cic/run.sh` through `reference/compare.py`; I saw them run).
