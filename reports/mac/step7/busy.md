# An object that another thread has

EXPERIMENT, Linux x86-64, Blood 0.0.22, both back ends; not run on a Mac.

The library lends an object to one caller at a time and tells a second one `VB_CLOSED` (-3). Swift never sees that: `BloodObject.held` locks all the objects of a call for the whole of it. The Blood screens call from several threads and ask again on -3. For them -3 must mean: **nothing was done, nothing was used up.** Five calls broke that. Screen group C found the first, and it lost saves; the others came out of reading every export for the same shape.

## Mended

| Call | What went wrong beside another thread | Now |
|---|---|---|
| `unlocked_vault_reconcile` | the log was changed, then the session was taken a second time for the list's number; not had, the number was a made-up 0 | one lending of the session for all of it |
| the same | the room was worked out in an earlier lending: a log that grew between could give "too small" (-2) after the log was changed. Read, not provoked | the same lending |
| `quick_save_finish` | the save was taken first, then the store: not had, -3, and asked again -1: the save was gone | the store first, then the save |
| `quick_rebuild_finish` | the store was made, then the memo was not had: -3, and the store was thrown away | the memo is looked at first and waited for at the end; if it was ended meanwhile the store is given all the same |
| `session_initiator_finish_sign`, `session_responder_new_sign` | the step was done, then not written down: -3, and asked again "already used" | it waits |
| `entry_index` | -1 was both "the list is gone" and "another thread has had it for half a second" | -3 for the second |

A wait is at most half a second for each lending; what holds these objects holds them for far less. An object that a trap lost is never given back: such a call says -3 after the wait, and the work is then lost as before.

## What a 0, -1 or -3 still means

- **A list's number 0** is real, but only when all 65,536 slots are taken. As in the Rust, `entry_index` says -1 for it and for a list that is gone; the caller then makes the index from the entries (`entry_index_new`). A caller that treats -1 as a failure is wrong.
- **-3 when no slot is left** for a new object: `hold` says it after the work. Asking again does not help there. Every call that makes an object.
- **`object_end`: -3** for one in use, too: ask again, or it stays.
- **`ssh_sign_session_finish`, `session_*_finish_end`, `session_responder_complete`, `quick_save_finish`:** once only. Of two threads one gets it, the other is told that it was used.

## Looked at and right

All other exports take what they need in one lending or in lendings one inside the other before anything is changed, or only read. With two lendings and nothing lost between: `activity_box_record` (the cell is put in last; -3 before that leaves the box as it was), `backup_header`, `open_backup`, `quick_key_memo_seal`, `quick_store_upsert_begin`, `vault_log_delta_for_sketch`. The list's indexes and picks waited already.

**Can the Swift app meet it?** No, from the code: every call of the five holds the locks of all its objects, in one order, from the first lending to the last, and no object has two wrappers. Not tried on a Mac.

## Tried

`mac/blood-ffi/threads.sh`: a second thread asks for the object again and again, the first does the work, asks again on -3 and compares. 400 rounds each:

| | before (own) | now (own and clang) |
|---|---:|---:|
| reconcile, its list and an index | 400 wrong | 0 |
| a save into the quick store | 98 | 0 |
| a rebuild beside its memo | 5 | 0 |
| `SessionResponder.init` | 106 | 0 |
| `SessionInitiator.finish` | 42 | 0 |

5 of 5 broken copies are caught (`broken/threads.txt`). The number of the second row and of those below it depends on how the threads fall. No test: the room of a log that grows, and `entry_index`'s -3.
The parts it touches again (quick, pairing, list, hold, activity, log, slots, reconcile), two seeds, both back ends: 876,708 cases, 0 wrong. The memory search: nothing left behind.
