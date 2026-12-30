# Slot lock coverage

[Staging](stage.py) checks selected source fragments for lock routing and extracts the worker admission predicate. [The proof](lock.proof) establishes at most one active writer at every finite prefix of a serialized occupancy model. It assumes at most one initial writer, no grant while occupied and owner-only exits. It does not verify filesystem lock semantics, callback scheduling, liveness or transaction linearizability.

The disk backends now use the same slots.lock gate. Workers skip callbacks when acquisition fails and notify a waiting nested caller. [Slot tests](../../../blood/ui_app/tests/slot_lock_tests.blood) exercise lock failure, worker recovery and contention across backends.

The second theorem starts inside a held section. For any number of steps without release it proves the section stays occupied and every competing grant is denied under the same mutex assumption. It does not prove that the OS implements the assumption.

[UI runner](../../ui.sh) assembles a clean checkout, checks the app and runs all ten accessibility partitions, the screen inventory, slot, worker, vault and key tests. Set BLOOD_SRC to the toolkit clone, put Blood 0.0.23 (#a6b7e1c4) on PATH and set BLOOD_STD_STORE to its matching store. The legacy pin uses a [backport](../../../blood/ui_app/field-tabs.patch) from vultisig/blood cf3bd4f7. This includes the Mac keyboard event flag and visible and scrolled editor traversal. The newer toolkit already has the feature and is unchanged.

The emergency key form intentionally changed the action label to “Replace key” in bb7ece5f. The accessibility checks require that label and still check the disabled state for an empty code form. These tests exercise the toolkit without a native window. They do not drive macOS VoiceOver.

[Recorded run](ui.log) covered 123 screens with zero reported faults. Of 99 tests, 98 passed together. The picture-key test hit its 180-second annotation, then passed individually with a 900-second timeout. The runner now applies that override to the case by name. No accessibility assignments were removed. The Mac shell passed Clang syntax checking. The newer toolkit pin was assembled and compared to its source after the existing pointer-origin patch, without a full 0.0.25 build.
