# Backup and sync decisions: hand projections of Rust, Swift and Blood

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Mostly functions over state codes and flags written by hand in `stage.py`, for both sides. Cut from the shipped Blood: the two `promote` conditions, a saturating size expression, one step of the `lists` search and one walk increment (`blood/sync/log.blood`, `blood/ui_app/core/backup.blood`), with comparisons replaced by flags. The Rust and Swift sides are transcribed by hand. Nine files are pinned by SHA-256; substrings must occur in order.
- **Shows:** Each projection meets its table, and each pair returns equal values on the inputs its precondition allows; `write` states the flags on which the two differ.
- **Assumes:** The history theorems assume that every step obeys `next = max(current, proposal)`; the Rust and the Blood rule are the same text, so they compare one formula with itself. `admit` is the same text on both sides. `total`: `size <= 2^64-1 - bytes`, which leaves out the inputs where Blood saturates and Swift would overflow. Signature checks, batch matches and decoding are shared flags.
- **Does not show:** That `VaultLog.apply` or `delta_for` in Blood equal Rust's; loops, maps, signatures, JSON, or that the search finds a present key (one step's index arithmetic is covered).
<!-- scope:end -->

The reference is Vulti at `3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8`
from the merge and actlog harnesses. [Staging](stage.py) checks the
[full source hashes](sources.sha256), including Swift VaultSession,
Rust sync and FFI code, and the Blood app, bridge and log. It also checks
ordered source fragments connecting the restore path to the summary,
delta and apply methods. The proofs operate on scalar projections.
Manual translation and the link to native execution remain trusted.

## Per-record merge and arbitrary histories

Choose a consistent record ID in a pair of well-formed logs. The states
are absent (0), held (1) and retired (2). These classes refer to sealed
records in VaultLog, before reconciliation into visible entries.

* Rust and Blood send a retirement only to a recipient lacking that
  retirement. They send a held record only to a recipient that neither
  holds it nor has retired it. The Rust set lookups and Blood's ordered
  walks are assumed to produce the same membership facts.
* The two `apply` projections cover the state after validating a delta.
  Retirement removes the record and prevents reinsertion. Rust delegates
  the retirement check to `add`, while Blood checks both sets inline.
  Preserving an existing retirement here concerns membership alone.
  A signed batch that carries it may change.
* Each `merge` calls its own proved send and apply projections. Both compute
  the larger of the two states. The paired check compares the results.
  `repeated` shows that the three-state Blood model returns the same state when one proposal is merged twice and `order` compares Rust merging in
  one direction with Blood merging in the opposite direction.

[Six history results](merge.proof) quantify over
traces satisfying the respective step postconditions. From any equal
starting observation and the same sequence of incoming states, Rust and
Blood agree after every finite number of restores. Blood's state never
decreases. A record once retired stays retired at all later observations
in the bounded state space.

The `same_merge.reordered` theorem also compares **different sequences and
different prefix lengths**. For every delivery on either side, a witness
points to an equal proposal in the other prefix. The witness includes the
remaining number of steps, so the matching delivery cannot be beyond the
observed prefix. Reusing a witness is allowed. This covers permutations,
retransmissions and duplicate elimination. `delivered` proves that a
proposal remains bounded by every later state. `covered` uses this to
prove one direction of the ordering by induction. Matching deliveries
both ways and equal initial states imply equal final classes. The checker
uses the definitionally equal Rust and Blood merge postconditions.

Only the per-record membership classes are
compared. This excludes malformed logs, misnamed records, concurrent
changes, reactivation via corruption repair, reconciliation, crash
recovery and interrupted writes.

## Validation and searches

The validation bundle compares four decisions. The `admit` pair is the same text on both sides.

* The batch identifier must match even for cached batches. Uncached
  batches additionally require successful verification.
* After the batch loop has succeeded, each incoming retirement needs the
  appropriate prefix, a supplied or held batch, and a successful listing
  check. The supplied batch takes priority. Rust's additional checked-set
  guard follows from that completed loop and the held-batch lookup.
* The first failed phase is batch verification, retirement verification
  or sealed-record decoding, in that order. These are aggregate input
  facts. The source guard checks ordering before the mutation phase.
* For two held batch identities, promotion uses the port's extracted
  length and tie conditions. An oversized incoming batch cannot displace
  an ordinary one. Otherwise length wins, followed by identifier order.

The search bundle checks local arithmetic from Blood's `lists` and
`Walk.meets`. It extracts the half-width, window updates and cursor
increment. For a representable, nonempty search interval of size above
one, the probe lies within it. The next interval shrinks strictly and
stays nonempty. On a strictly increasing list containing the target,
substituting ordered ranks for values preserves the target index and
the upper bound. A singleton containing that index returns it. A forward
walk that is still short of a present target advances without passing it.
These checks leave the full loops, array access, order correspondence,
absent-target behavior and Rust's library search outside the proof.

## File handling and a difference

The file bundle compares inclusion, held-size accumulation, counting newly
visible entries, and the size and digest gate for a blob. It assumes a
common list of distinct live file IDs, valid header IDs, stable contents
and matching read and digest results. The sizes must fit a Swift UInt64
sum and the entry count increment must fit a 64-bit Int. Blood saturates
the held-size sum on overflow. Ordering of emitted file bytes is outside
the proof. Swift throws on damage while Blood reports a cut flag. Both
apply the header before that file check.

For a wanted, validated blob the Swift missing set uses file existence.
Blood looks for a successful read. The write decisions differ exactly
when those observations disagree for a wanted blob. An existing but
unreadable file can therefore prompt a Blood write that Swift would skip.
This is a comparison of attempted writes with a stable Swift missing set.
It does not prove write success, file protection, authentication, or
equivalence of a live changing filesystem.

## Replay

From the project root run `verification/cic/backup_port/run.sh "$producer" .`
to stage and rebuild all four bundles against their spec locks, then
strictly recheck every named result. VULTI_RUST names the upstream
clone. Add `--replay` to check just the saved evidence
without source access. Add `--record` to regenerate after review.
