# Slot saving: five extracted expressions and an epoch model

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** Five Boolean expressions cut from `again`, `moved_in`, `newer_in_slot` and `round` in `blood/ui_app/core`. And `recover`, `ack_implies_recovery`, `epoch_step`: models written in `stage.py`. Four functions of `stored.blood` are pinned by SHA-256; `mark_of`, `round`, `write_held`, `load_from` and the lock are not.
- **Shows:** The five expressions are the stated conjunctions. In the epoch model, the stored epoch does not go down across any sequence of steps. One write of the program is no step of the model: a decoy made anew over a slot that its seal does not open (b3ae493f); that slot has no epoch to compare.
- **Assumes:** For a save that finds its own mark on disk, precondition `marked == false || disk <= local` and the same as hypothesis `sound`: the disk is not ahead. That is the property; it is assumed there. The model also reads the slot under the lock, which the decoy's `sealed()` and `write_at` do not.
- **Does not show:** Anything of a slot that holds another vault: since 78cea190 a vault's save is refused there and a decoy's goes over it; the model is of one vault's slot. That the program refines the model, durability on a real file system, or the lock. `test.sh` runs the shipped `round`, `saved_with`, `newer_in_slot` and `remove` over a fixture disk; `../../red-before.sh` shows three of its six tests fail on the source before cd545c3b.
<!-- scope:end -->

Run from the repository root with the experimental prover and checker described in the parent suite, plus Blood on PATH for the fixtures.

```sh
verification/cic/storage/run.sh "$PROVER_ROOT" .
verification/cic/storage/run.sh "$PROVER_ROOT" . --replay
verification/cic/storage/test.sh .
```

The first command proves against the saved spec lock and rechecks all eight total contracts and four named theorems. Replay checks the bundled evidence alone. Only use `--record` for a reviewed change to the proof or contract. The separate test runner uses a temporary source workspace and a synthetic in-memory Disk. It never opens vault storage.

## What the 34 pCIC goals establish

`stage.py` takes decisions from `blood/ui_app/core/{device,stored}.blood` and substitutes typed inputs for effects. Five total contracts cover the following source projections.

* `saved` uses the fallback result exactly when `soon` is absent. An explicit rejection remains a rejection.
* `installed` requires both completion and a successful rename.
* `prefer_disk` selects the strictly newer epoch for an equal vault identity once the comparison is reached.
* `fold_slot` preserves any previous failure and incorporates the current changed slot write.
* `ack` adds successful settlement to that conjunction.

Two further contracts describe an explicit model. `recover` assumes an atomic replacement, with no competing change to the same slot. A rejected replacement leaves the old image. A successful unsettled replacement may survive or revert. Successful settlement makes an accepted replacement durable. Under those assumptions, `ack_implies_recovery` proves that acknowledgement implies recovery of the fresh image for arbitrary old and fresh 64-bit image labels, previous accumulator, write result, settlement and survival choice.

The eighth contract, `epoch_step`, models a save of an **existing slot belonging to the same vault**. The stager pins the bodies of `Stored.saved_with`, `newer_in_slot`, `Stored.sealed` and `Stored.sealed_in`. It projects control flow onto the selected key epoch and calls the proved `prefer_disk` comparison. A skipped lock callback or failed checked read leaves the old epoch. A cache hit selects local keys. Otherwise the newer epoch wins. The Boolean `survives` says that the selected whole image is the one recovered. All other modeled outcomes leave the old image. A successful read and lock with a surviving image therefore recovers the larger of the two epochs, including ties.

## Unbounded histories

[Four pCIC theorems](epochs.proof) quantify over natural-number indices and arbitrary traces satisfying the relevant one-step contracts. No history length or round size is fixed.

* `epoch_step.monotone` uses induction on distance to show that an existing slot’s recovered epoch never decreases. `epoch_step.published` shows that if a save acquired the lock, read the slot and installed a surviving image, its proposed epoch is a lower bound at every later observation.
* `fold_slot.backward` shows a true accumulator implies every earlier accumulator was true. `ack.all_changed` uses that lemma to show an acknowledged round required success at any designated earlier changed-slot index, at the final write and at directory settlement. The one-step `ack` contract covers the single-write case. This is a property of the write attempts represented in the fold. It cannot detect omitted files or require success of ignored writes.

The epoch precondition is explicit at **every step**. A cached mark may match only if the slot epoch is at most the local epoch. The proof does not show this for the actual mark function or the lifetimes of cached objects. With no cache hits the condition holds automatically. Histories assume stable vault identity, serialized saves and whole-image recovery. They exclude deletion and recreation, external replacement, backup restoration, and independent writes that bypass `saved_with`. A surviving image is an input to this model. Neither acknowledgement nor later recovery is inferred from an OS error.

These results apply to the extracted expressions and model. There is no mechanized refinement from the complete program to the model. In particular a false write result after a partial commit need not imply the old image in a real backend. The proof does not cover filesystem or compiler behavior, calling order, loop traversal, lock exclusion, duplicate destinations, storage errors during reads, marker persistence, companion logs, backup recovery or atomicity across slots. Acknowledgement concerns the checked changed-slot writes and slot directory settlement only. The deployed code intentionally discards several other write results.

## Actual control flow under synthetic faults

`test.py` copies selected declarations including `again`, `round`, `write_held`, `saved_with`, `sealed`, `newer_in_slot`, `is_main` and both `remove` and `remove_held`. The recorded hashes in `evidence/faults.log` cover these selections before substituting the entropy namespace and empty serialized log. The fixtures replace the surrounding services and types. A slot carries one epoch byte, vault identity is fixed, sealing retains the selected key epoch, locking invokes its callback synchronously or skips it, filler succeeds without adding files, and auxiliary metadata operations are simplified. No real cryptography, platform I/O, concurrent processes or application UI execute here.

Six tests pass. The first checks 144 schedules across six fixed shuffle draws, two write APIs, four write/settle prefixes and three single-slot fault choices including no fault. It observes both slot orders. The cut simulation rejects later operations while allowing control flow to finish. A failed round can leave one changed and one unchanged slot visible. Visibility in memory is distinct from durability after reboot. A separate entropy-failure case checks that neither slot changes.

The old source under these assumptions allowed a single unavailable read to replace an on-disk epoch 9 with a stale epoch 7. It also allowed both slot unlinks to be ignored while the ordinary delete operation returned normally. The selection digests and four-test count from that characterization run remain in `evidence/pre-fix-faults.log`. Current assertions check that these operations now fail.

* An uncached epoch 7 in memory leaves a newer epoch 9 in place on both successful and unavailable reads. In the latter case the save fails before any slot write. A confirmed absent file still permits creation. Skipping the slot-lock callback rejects the save.
* Deletion fails without mutation on a skipped lock callback or failed main metadata read. It propagates errors removing either slot, MAIN or ROSTER, and a failed final settlement. Both present and absent decoy-slot controls succeed. The Boolean returned on success identifies whether the vault was main. The ordinary `DeleteVault` wrapper in `work.blood` handles explicit failures and refreshes main status.
* Production `Disk.checked_read` and `checked_remove` default to failure. The folder backend distinguishes the filesystem's missing-file result from other errors. Forwarders carry the result through the worker and disk layers. These methods are simulated in the fixtures. Neither their OS behavior nor the worker protocol is covered by the pCIC proofs.

Removal can make partial progress before a later error. Nothing here proves rollback, secure erasure, crash durability of main metadata, success of auxiliary cleanup or the absence of concurrent re-creation. The separate decoy `remove_all` path still uses best-effort listing and post-checks and is outside these tests. The save guard covers the read in `newer_in_slot` only. Other writes, mark reuse, lifetime of stale objects and recovery from stale backups are outside this result.

## Disk adapters

The [review](../../../reports/review-2026-12-30/verification.md) found that Android Lent, Mac AutoFill Files, web Disks and the Bad disk used by the walk tests inherited the I/O-error defaults of checked_read and checked_remove. Each now forwards both operations. The walk disk still rejects removal in its simulated dead state.

Run `python3 -B verification/cic/storage/adapters.py --before` to extract the defaults used at 83943d23 and reproduce the [refused healthy save](evidence/adapters-before.log) in each case. Run without the flag for [six cases per adapter](evidence/adapters.log). Both runs use current save control flow. The harness extracts only the checked methods, substitutes the deterministic memory provider for the platform disk and exercises the walk disk in its live state. The other operations come from the fixture. This establishes behavior under the synthetic faults above. Platform integration and dead-process execution remain outside this test. What this runs is the two method texts cut from each layer, over a memory disk in place of the platform's; no test runs `Lent`, `Files` or `Disks` themselves. The run on the older defaults is one test that asserts the refusal and passes; it is not the six cases going red. Four test layers still take the defaults: `Held` (`android/ui_shell/tests/worker_tests.blood`), `Told` (`blood/ui_app/tests/d_drops_tests.blood`), and for `checked_remove` `Stuck` (`core_tests.blood`) and `Full` (`screens_tests.blood`).
