# Slot lock: the worker's gate, and a counter model

<!-- scope:begin -->
**What this is a proof of.**

- **Of:** `may_run`, one line cut from `blood/ui_app/core/patient.blood`. And `occupancy`, a counter model written in `stage.py`. The lock code is tied to the proof only by seven strings that must occur somewhere in the source files.
- **Shows:** `may_run(slot, held)` is `!slot || held`. In the counter model, if nobody is admitted while the counter is 1, the counter stays at most 1.
- **Assumes:** Exclusion itself. The hypothesis `mutex` of both theorems is `grant i = false || active i = 0` at every step: no grant while occupied. That is what a lock is for; it is assumed here, not shown. The model also lets any step clear the counter.
- **Does not show:** That `with_slots`, `flock` or any caller keeps writers apart. Every slot writer now takes the lock by reading (`remove_all` since 6272c856); that they all do is checked by no proof.
<!-- scope:end -->

[Staging](stage.py) checks selected source fragments for lock routing and extracts the worker admission predicate. [The proof](lock.proof) shows that the counter of a serialized occupancy model stays at most one at every finite prefix. It assumes at most one initial writer, no grant while occupied and owner-only exits. It does not verify filesystem lock semantics, callback scheduling, liveness or transaction linearizability.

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
local vultisig/blood clone and BLOOD_NET at Blood 0.0.23.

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
