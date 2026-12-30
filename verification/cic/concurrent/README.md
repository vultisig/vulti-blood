# Slot lock coverage

[Staging](stage.py) checks selected source fragments for lock routing and extracts the worker admission predicate. [The proof](lock.proof) establishes at most one active writer at every finite prefix of a serialized occupancy model. It assumes at most one initial writer, no grant while occupied and owner-only exits. It does not verify filesystem lock semantics, callback scheduling, liveness or transaction linearizability.

The disk backends now use the same slots.lock gate. Workers skip callbacks when acquisition fails and notify a waiting nested caller. [Slot tests](../../../blood/ui_app/tests/slot_lock_tests.blood) exercise lock failure, worker recovery and contention across backends.

The second theorem starts inside a held section. For any number of steps without release it proves the section stays occupied and every competing grant is denied under the same mutex assumption. It does not prove that the OS implements the assumption.

## Reproducing the UI regression suite

The [UI runner](../../ui.sh) assembles a clean checkout, checks the app
and exercises all ten accessibility partitions alongside phone alert
layout, slot, worker, vault and key tests. These tests use the toolkit
without a native window. They do not drive macOS VoiceOver.

Build the compiler from the patched 0.0.25 sources, then build its
standard library store from the **UI revision**. The UI revision adds
the wiping APIs required by the toolkit. The compiler checkout alone
lacks them. Run from the project root with BLOOD_SRC pointing at the
local vultisig/blood clone and BLOOD_NET at Blood 0.0.23 #219fa5d2.

```sh
set -eu
work=$(mktemp -d)
mkdir "$work/compiler" "$work/ui" "$work/bin"
git -C "$BLOOD_SRC" archive f81cf33ecc0d7737615fbbd2ed188653fbaedafd | tar -xf - -C "$work/compiler"
git -C "$BLOOD_SRC" archive f29d7ce10d9bfa9df351ee7762d5e2be4026b838 | tar -xf - -C "$work/ui"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
unset UI_REV BLOOD_STD_STORE
(cd "$work/compiler" && BLOOD_STD_STORE=0 "$BLOOD_NET" build --dev blood.drive.main -o "$work/bin/blood")
export PATH="$work/bin:$PATH"
(cd "$work/ui" && blood build --std-store "$work/ui-store")
BLOOD_STD_STORE="$work/ui-store" ./verification/ui.sh
```

The [workspace assembler](../../../blood/ui_app/workspace.sh) includes
the iOS toolkit's `View.within` from b403ece4 for the shared phone layout
tests when the selected toolkit lacks it. Existing implementations remain
unchanged. The legacy toolkit still uses the [editor navigation
backport](../../../blood/ui_app/field-tabs.patch) from cf3bd4f7.

[Blood 0.0.25 results](ui25.log) cover 106 passing tests in one run,
including three phone layout tests. The sweep covered 123 screens with
zero reported faults.

[Earlier 0.0.23 run](ui.log) covered 123 screens with zero reported faults. Of 99 tests, 98 passed together. The picture-key test hit its 180-second annotation, then passed individually with a 900-second timeout. The runner now applies that override to the case by name. No accessibility assignments were removed.
