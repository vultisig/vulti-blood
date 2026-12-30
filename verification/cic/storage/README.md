# Persistent slot decisions and crash assumptions

Run from the repository root with the experimental prover and checker described in the parent suite, plus Blood on PATH for the fixtures.

```sh
verification/cic/storage/run.sh "$PROVER_ROOT" .
verification/cic/storage/run.sh "$PROVER_ROOT" . --replay
verification/cic/storage/test.sh .
```

The first command proves against the saved spec lock and rechecks all seven named headlines. Replay checks the bundled evidence alone. Only use `--record` for a reviewed change to the proof or contract. The separate test runner uses a temporary source workspace and a synthetic in-memory Disk. It never opens vault storage.

## What the 25 pCIC goals establish

`stage.py` takes decisions from `blood/ui_app/core/{device,stored}.blood` and substitutes typed inputs for effects. Five total contracts cover the following source projections.

* `saved` uses the fallback result exactly when `soon` is absent. An explicit rejection remains a rejection.
* `installed` requires both completion and a successful rename.
* `prefer_disk` selects the strictly newer epoch for an equal vault identity once the comparison is reached.
* `fold_slot` preserves any previous failure and incorporates the current changed slot write.
* `ack` adds successful settlement to that conjunction.

Two further contracts describe an explicit model. `recover` assumes an atomic replacement, with no competing change to the same slot. A rejected replacement leaves the old image. A successful unsettled replacement may survive or revert. Successful settlement makes an accepted replacement durable. Under those assumptions, `ack_implies_recovery` proves that acknowledgement implies recovery of the fresh image for arbitrary old and fresh 64-bit image labels, previous accumulator, write result, settlement and survival choice.

These results apply to the extracted expressions and model. There is no mechanized refinement from the complete program to the model. In particular a false write result after a partial commit need not imply the old image in a real backend. The proof does not cover filesystem or compiler behavior, calling order, loop traversal, lock exclusion, duplicate destinations, storage errors during reads, marker persistence, companion logs, backup recovery or atomicity across slots. Acknowledgement concerns the checked changed-slot writes and slot directory settlement only. The deployed code intentionally discards several other write results.

## Actual control flow under synthetic faults

`test.py` copies selected declarations including `again`, `round`, `write_held`, `saved_with`, `sealed`, `newer_in_slot`, `is_main` and both `remove` and `remove_held`. The recorded hashes in `evidence/faults.log` cover these selections before substituting the entropy namespace and empty serialized log. The fixtures replace the surrounding services and types. A slot carries one epoch byte, vault identity is fixed, sealing retains the selected key epoch, locking invokes its callback synchronously or skips it, filler succeeds without adding files, and auxiliary metadata operations are simplified. No real cryptography, platform I/O, concurrent processes or application UI execute here.

Six tests pass. The first checks 144 schedules across six fixed shuffle draws, two write APIs, four write/settle prefixes and three single-slot fault choices including no fault. It observes both slot orders. The cut simulation rejects later operations while allowing control flow to finish. A failed round can leave one changed and one unchanged slot visible. Visibility in memory is distinct from durability after reboot. A separate entropy-failure case checks that neither slot changes.

The old source under these assumptions allowed a single unavailable read to replace an on-disk epoch 9 with a stale epoch 7. It also allowed both slot unlinks to be ignored while the ordinary delete operation returned normally. The selection digests and four-test count from that characterization run remain in `evidence/pre-fix-faults.log`. Current assertions check that these operations now fail.

* An uncached epoch 7 in memory leaves a newer epoch 9 in place on both successful and unavailable reads. In the latter case the save fails before any slot write. A confirmed absent file still permits creation. Skipping the slot-lock callback rejects the save.
* Deletion fails without mutation on a skipped lock callback or failed main metadata read. It propagates errors removing either slot, MAIN or ROSTER, and a failed final settlement. Both present and absent decoy-slot controls succeed. The Boolean returned on success identifies whether the vault was main. The ordinary `DeleteVault` wrapper in `work.blood` handles explicit failures and refreshes main status.
* Production `Disk.checked_read` and `checked_remove` default to failure. The folder backend distinguishes the filesystem's missing-file result from other errors. Forwarders carry the result through the worker and disk layers. These methods are simulated in the fixtures. Neither their OS behavior nor the worker protocol is covered by the seven pCIC proofs.

Removal can make partial progress before a later error. Nothing here proves rollback, secure erasure, crash durability of main metadata, success of auxiliary cleanup or the absence of concurrent re-creation. The separate decoy `remove_all` path still uses best-effort listing and post-checks and is outside these tests. The save guard covers the read in `newer_in_slot` only. Other writes, mark reuse, lifetime of stale objects and recovery from stale backups are outside this result.
