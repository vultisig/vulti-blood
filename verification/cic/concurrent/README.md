# Slot lock coverage

[Staging](stage.py) checks selected source fragments for lock routing and extracts the worker admission predicate. [The proof](lock.proof) establishes at most one active writer at every finite prefix of a serialized occupancy model. It assumes at most one initial writer, no grant while occupied and owner-only exits. It does not verify filesystem lock semantics, callback scheduling, liveness or transaction linearizability.

The disk backends now use the same slots.lock gate. Workers skip callbacks when acquisition fails and notify a waiting nested caller. [Slot tests](../../../blood/ui_app/tests/slot_lock_tests.blood) exercise lock failure, worker recovery and contention across backends.

For the focused UI run we assembled the workspace using blood/ui_app/workspace.sh and Blood 0.0.23 (#a6b7e1c4). The pinned toolkit at e83a66ea lacks field_tabs, so we omitted the two w.scene.field_tabs assignments from the temporary a11y_tests.blood copy. The accessibility suite was excluded. No such edit is needed for proof replay.

From the assembled workspace with the matching standard library store, run

```sh
blood check app
BLOOD_NO_VERDICT_CACHE=1 blood test app/tests/{slot_lock,one_round,full_disk,core,alone,places,inbox,files,screens}_tests.blood --timeout 360
```
