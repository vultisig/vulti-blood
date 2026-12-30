# Slot sizes, open guards and filler retry: projections, and a test of `prepare` on a synthetic disk

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Cut from the source with substitutions: `sealed_len` (`blood/vaults/vaults.blood`), size lines and two guards of the Mac bridge (`mac/blood-ffi/slots.blood`), the decoy size expression, and the target and guard of `prepare` (`stored.blood`). Written for the proof: the open projections for Rust and Blood, the Swift and Blood visibility models, `retry`. The Rust side of the sizes is a formula written into the postcondition. Seven files are pinned by SHA-256.
- **Shows:** The Blood size expressions equal the stated formulas. The two open projections agree. In the model, `prepare` leaves a folder of five or more as it is and otherwise fills to the target. `test.py` runs the real `prepare` text over a stub disk: five or more fillers in all 392 schedules.
- **Assumes:** Lengths within the bridge's limits (larger ones, which Rust allows, are left out). Authentication is a shared input. The persistence theorem assumes that every later call obeys the model and nothing else changes the folder. The stored run on the older source (`evidence/pre-fix.log`) was made with the test's expectation rewritten to the old rule, so it passes there; it is not a red run.
- **Does not show:** That Rust and Blood seal or open the same bytes, crash durability, or that the real `filler` and disk behave as the stubs. Recorded differences from the Swift app: it makes the folder whole and moves it in, and never tops one up; Blood draws the count as a byte modulo 7, which is not uniform.
<!-- scope:end -->

[Staging](stage.py) checks the [source hashes](sources.sha256) and reads
upstream Vulti from Git. The vaults harness pins
`11be36880d641294fcc551c5f0a9710c4d901ddf`. The vault harness pins
`3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8`. The stager requires byte
equality of Rust vaults.rs across those revisions. Swift Storage.swift is
from the latter revision. The Blood sources include the Mac bridge used by
the UI as well as the separate vaults package.

## Recovery after an interrupted first save

Swift Storage.prepare writes five to eleven fillers into a temporary
sibling of the slots directory. It publishes the directory by moving it
after the writes. Blood stored.prepare writes each filler to the final
directory. In cd545c3b it skipped setup whenever any slot existed.
Consequently a failure after one filler could leave only one filler
after an otherwise successful retry.

[The fault harness](test.py) stages the actual prepare declaration,
substituting the entropy namespace. A synthetic Disk counts distinct
successful filler writes and refuses the next one at the selected cut.
A second call then runs without refusals. It tests every pair of the
seven possible target counts and every proper prefix of each first draw.
The namespace stub and synthetic filler replace entropy, file creation,
tag selection and I/O. No native vault is accessed.

| Source | Schedules | Successful retries below five |
| --- | ---: | ---: |
| [cd545c3b](evidence/pre-fix.log), run with the expectation rewritten to the old rule | 392 | 196 |
| [Current prepare](evidence/retry.log) | 392 | 0 |

The current guard skips setup only when at least five names are present.
Below five, it starts the filler loop at the observed count. The
`store_init` contracts extract the draw arithmetic and guard, then
replace the successful loop with its iteration count. They cover every
entropy byte and every proper prefix under the model. A successful retry
leaves five through eleven entries and cannot reduce the count. With
fewer than five present it reaches the target drawn on retry.
[Induction](init.proof) shows that, if every later call obeys the retry rule and nothing else changes the folder, later calls leave an
already adequate count unchanged for any number of calls.

The `same_visible` comparison models an interrupted prefix of successful
writes, or a fully published successful attempt. Under the atomic
directory move assumption, Swift has zero final entries before publication.
Blood already exposes the prefix. Both expose the target after a completed
attempt. The comparison does not cover the interval between Swift's last
write and the move. Other differences remain. Swift skips preparation
whenever the directory already exists. Blood's byte modulo seven gives the
same count range without establishing the same probability distribution.

The count results assume an initially clean target, distinct filler names,
accurate listings with no foreign entries, serialized writes and visibility
of the accepted prefix on retry. The code counts directory entries. It
does not establish that each name is a valid filler. Interruptions model
visible write prefixes, without proving kernel or filesystem durability,
locking, security of randomness, erasure, or atomicity across files.

## Slot representation

* **store_layout** checks the extracted sealed-length expressions of the
  Blood vaults package and Mac bridge against a formula for Rust's ceiling division written in the postcondition (the Rust text is checked by substring only).
  For every payload length fitting u32, the unframed size is 40 plus the
  least multiple of 4096 containing the payload and its four-byte length.
  The bridge adds five framing bytes. Its signed result length admits
  payloads through 2,147,479,548 bytes. This is a tighter bound than Rust's
  u32 plaintext check. The app's 8192-byte allowance covers framing and
  padding given the same encoded log length. The separate three-part
  check establishes the positions of the prefix, encoded log and suffix
  for u32 component sizes.
* **store_read** checks the extracted bridge size guards on arbitrary
  sealed and output slices with output length bounded by i32 maximum. The
  app's requested output capacity covers the unpadded data for bounded
  wire lengths. Paired Rust and Blood projections compare malformed,
  authentication failure and success given the same authenticated-opening
  result, declared length and sufficient output space. They check a
  four-byte length followed by that many bytes. Neither parser enforces
  a multiple-of-4096 padded length on incoming data.
* **store_filler** extracts Mac decoy sizing and compares all pairs of
  u32 draws to Rust's three match arms. The result ranges from 4136
  through 131112 bytes. The 64 tag digits fit between the length fields,
  and the UI's answer buffer covers the full frame.

These are arithmetic and decision proofs at the pCIC boundary. The source
projection, common input observations, framing conversions, base64 length,
authenticated encryption, distribution of draws, and native compiler
remain trusted or out of scope.

## Reproduction

From the project root, set VULTI_RUST when the Git checkout is outside
~/Dev/Vulti/vulti. The normal run checks the sources, spec locks and all
named proofs. Replay uses only saved bundles. The two fault tests need
Blood on PATH and the before run needs the local Git object.

```sh
verification/cic/store_port/run.sh "$producer" .
verification/cic/store_port/run.sh "$producer" . --replay
python3 verification/cic/store_port/test.py .
python3 verification/cic/store_port/test.py . --before
```
