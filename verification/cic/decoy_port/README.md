# Decoy decisions: hand projections of Swift and Blood

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Flag and code functions written by hand in `stage.py` for both sides. In the predicates group four Rust and four Blood conditions are cut from source with named terms replaced by flags. Twelve files are pinned by SHA-256.
- **Shows:** Fourteen pairs of projections return equal values. Four pairs differ on a stated combination of flags.
- **Assumes:** Both sides are given the same flags for load results, equality tests, decoding, selection and the clock. The Swift side is read by hand.
- **Does not show:** That either program computes those flags the same way, whether the two differing inputs can occur, or anything about what is stored.
<!-- scope:end -->

The reference is Vulti commit `3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8`
from the vault and emergency harnesses. [Staging](stage.py) checks the
[full file hashes](sources.sha256) using Git objects for upstream Swift
and Rust, and working tree files for Blood. It verifies the order of the
relevant source fragments. Most control flow is translated manually. The
Rust and Blood retention and existing-device update predicates preserve the
source connectives by substituting scalar atoms into the extracted expressions.

Each comparison has three total pCIC contracts. The two implementations have
separate outcome specifications. A third function calls both projections and shows that they return equal values, or states the combination of flags on which they differ. Check the
`same_*` postcondition before interpreting a headline. A verified difference
means that the projections make different decisions given those inputs.
4. `refuse_unread`, since 78cea190: where the file of a slot cannot be read,
   Swift's load returns none and `find` goes on; Blood's `find` refuses, for
   the name's file always, and for the companion's when it is asked (the
   name's slot gave no vault and did not throw). No pair states what Swift
   then returns: `find` and `admit` are compared for files that can be read.
5. `clear_unread`, since 3a08cf07: where the main vault's file cannot be read,
   Swift's `isMain` takes it for another vault's and `setMain` clears and
   writes; Blood's `set_main` refuses. `switch` and `clear` are compared for
   a file that can be read.

It does not establish that the inputs arise in a native session.

## What is compared

* **selection** follows Swift Storage.find and Blood stored.find. Each load
  outcome is absent (0), present (1), or thrown failure (above 1). Both choose
  the named vault before the companion, propagate the first encountered
  failure, and only admit new-device restore after two misses. These two
  pairs are of slot files that can be read. `refuse_unread` is of one that
  cannot: Swift's load takes it for none, Blood refuses since 78cea190
  (difference 4 below). The two
  `admit` implementations call the proved find routines. Their comparison
  covers attempted preparation, before backup authentication. The `switch`
  and `clear` projections compare AppModel.enterUnlocked and Storage.setMain
  against keys.enter / enter_shown and Stored.set_main. A decoy leaves the
  previous main identity alone. A real unlock selects its own identity, and
  old side data is invalidated exactly when changing main.
* **restore** compares EmergencyModel, EmergencyKey and Storage against
  renew.restore, renew.from_backup, Alone.commit and stored.decoy_of.
  Given reconciled contents, `prepare` distinguishes creating and recording
  a new companion from using a decoded one. `reuse` concerns the
  initial choice of log during commit. `publish` compares successful
  adoptFirstVault followed by enterUnlocked with setting main at commit.
  Ordinary mirroring uses a different Swift path, loadDecoy or newDecoy.
  Both reuse an existing log only if the vault bytes match.
* **mirror** compares VaultOps.DecoyOps with Open.keep_decoy and mirrored.
  Decision codes are no work (0), hollow state (1), initialize real state
  (2), and attempt mirror (3). `toggle` distinguishes no record, remove
  all, and replace with one occurrence. `stamp` compares the timestamp
  on a changed retired setting with the prior timestamp below u64 maximum.
  `show` admits selected entries except deleted entries and files. It
  assumes the same selection bit from Swift explicit IDs or retired policy
  and Blood's precomputed shown list.
* **predicates** compares the Rust FFI mirror loop with
  mac/blood-ffi/reconcile.blood. It checks which held records survive the
  special-ID exclusions, when an existing device record is refreshed, which
  incoming records qualify as ordinary copies, and which retained records
  receive deletion markers. The latter assumes set membership corresponds
  to Rust's existence check on wanted non-file, nondeleted IDs.

## Four conditional differences, and one that is gone

1. Gone since the picture-alone change: when a reconciled companion record
   exists but its vault bytes do not decode, Swift prepare falls back to
   creating a companion, and so does Blood now (it stopped with the decode
   error before). The two `prepare` projections are equal on all inputs and
   the bundle was regenerated with that statement.
2. Swift saveSetup starts with an empty companion log. Blood decoy_of can
   reuse a matching companion found at commit. The initial restore gate
   excluded such a slot, so the distinction requires a changed observation
   between lookup and commit, for example a slot appearing in between.
3. In a real session with a companion slot and no companion state, Swift
   keep attempts to initialize the state. Blood mirrored exits. Blood normally
   creates that state during setup or restore. The proof makes no claim
   about reachability after migration or recovery.

## Boundary and reproduction

Booleans are represented by zero or nonzero words. Identifiers preserve byte
equality, and a missing main is represented by zero. The comparisons assume
the same classification, load outcomes, equality tests, timestamps and clock
predicates. The lookup projection discards ownership of the empty named-slot
handle, which Blood releases on decoy fallback and Swift keeps. Reads that
the source maps to absence remain absence. Successful effects are assumed
unless the comparison explicitly models failure. Swift can ignore a failed
main publication where Blood propagates it. Swift saves real then companion,
while Blood batches the sealed slots. No crash atomicity, encoding, key checks,
list traversal, cryptographic operations, conflict convergence, secrecy or
native code equivalence is proved by these contracts.

From the project root run
`verification/cic/decoy_port/run.sh "$producer" . --check` with the same
producer as the ids suite. Set VULTI_RUST to the Git repository containing
the pinned revision. The `--record` mode
regenerates the four bundles, locks, names and logs. The `--replay` mode
requires only the stock rechecker and saved evidence, bypassing source checks.
