# Step 6, group `quick`: vault slots, passkeys, the quick store and its memo

**An experiment. No cryptographer has read the code that joins the ports; no Swift was written.** Linux x86-64. Rust `3f6bfc16`.

31 calls of vulti-ffi are 41 exports, since a call that asks the device's key is two or three. `slots.blood` (also what all calls share that ask the key), `passkeys.blood`, `quick_calls.blood`; `parts_quick.blood` adds one
function to `blood/quick`'s namespace: how many slots a rebuild writes. Schema 19, 20, 21. Over `blood/quick`, `passkey`, `psl`, `xchacha`, and `blood/vaults` for names only: the rest of that port asks Vulti's Rust for its cryptography.
## The device's key, in halves
`_begin` gives the points (X9.63); the app asks the key for one after the other and stops at the first refusal; `_finish` takes `KeyAnswers`: the answers till then, and the `reason` of what the key threw. **The app calls `_finish` also
after a refusal**: that leaves the memo and the store as the Rust does. The points come of the port's own code, run with a key that writes down what it is asked.

| Call | Points | `_finish` |
|---|---|---|
| `VaultSlot.derive`, `decoy` | 1 | new slot |
| `get`, `find`, `passkeys` | 1 | what is found |
| `findWithFiles` | 1; 0 for an empty query | what is found |
| `upsert`, `upsertEdit` | **2, the same point twice**; 1 for an IP address or a passkey with no password or code | changes the store |
| `rebuild` | 1 for each site's name, IP address, and label or title that is no site's name | new store |
| `rebuildWith`, `rebuildRanked` | those of them the memo does not have | new store; the memo |

Same order and number as today, so what the app counts under one approval stays as it is. A refused name (`invalid host name`) throws in `_begin`, before the key.
A save and a rebuild are objects between the halves (`quickSavePoints`, `quickRebuildPoints` give the points), so entries are handed over once. `_finish` works once; then the object is empty and is to be ended.

**A refusal in the middle.** Rebuild: no store; the memo has all it had and the answers before the refusal. A whole rebuild leaves only the answers of the sites it asked for. Save, refused the second time: the site's slot is written, the
name's is not, and it throws, as in the Rust.
## Results
Cases of each seed (1 and 2), Blood's own back end and `--clang`: **0 wrong, 0 traps** in all twelve runs. Deepest stack 131 KiB of 512. `key` and `opening` run again on this library: 0 wrong.

| Part | Cases (seed 1 / 2) | Damaged arguments | Broken copies caught |
|---|---|---|---|
| `slots` | 25,197 / 25,172 | 5,889 / 5,888 | 13 of 13 |
| `passkeys` | 6,421 / 6,303 | 1,535 / 1,504 | 8 of 8 |
| `quick` | 39,470 / 39,431 | 6,108 / 5,999 | 39 of 39 |

In the first run 36 of `quick`'s 39: one copy did not build, one was named for the wrong call, and one showed a query the cases did not have (two dots at the end); mended and run by themselves.

The key in the test is vulti-core's software key with a script: it answers, refuses with any words, or gives 0 to 96 bytes, at any question. The error words of each answer were counted: every `VultiError` these calls give is there, in the first and the second question
of a save, and a refusal at the start, the middle and the end of a rebuild. Slots with contents no `QuickStore` writes (old whole codes, missing or wrong fields, cut, too long) are made with the slot's own key.

Not reached: a memo that opens and is not whole records (only `seal` writes one), a slot of over 4 GB, a name that cannot be hashed to a point. Speed, 1,000 sites on a busy machine: first rebuild 104 + 93 ms besides the key; with a whole memo 92 ms.
## Differs from the Rust
- A get reads the store when `_finish` runs, not as it was before the approval. A save does not lock the store while the key is asked: what others save meanwhile is kept.
- `quickKeyMemoCount` moves at the end of a rebuild, not with each answer: a progress bar must count the app's own questions.
- `clear` while the key is asked: the memo then keeps the new answers only; the Rust would also ask again for sites that were cleared.
- A sealed memo has its points in order; the Rust's order is its hash map's. Either opens the other's (Blood opens Rust's in the test; one of Blood's was compared byte for byte where the Rust's happened to be in order).
- Random bytes: a rebuild's first half draws what a rebuild needs and 32 more, and throws them away if the key must be asked; a refused rebuild draws none after it. A save takes 24 for each answer, also when a damaged slot stops it: then
  the Rust had asked the key once and the app asks twice (one approval, one point).
- The key's error is taken to be `VultiError.DeviceKey`, as all of the app's are. An answer that is not 32 bytes is refused where the Rust does, but the app has asked the rest by then.
- A rebuild with over 6 million decoys gives no result. serde_json's words, as everywhere. `changedSince` is written anew over the one type of entry: `blood/device` has its own.
## What is left in memory
`residue_quick.c`, both back ends alike: the key's answers and the keys made of them, a slot's key, passwords, notes, a code, a state, a passkey's key in four forms and its signature's nonce. **After the end: 0**, and 0 on the stack after every call.
While they live: a memo its answers; a slot its key; a save or a rebuild, till `_finish`, what was handed over. A `QuickStore` holds nothing secret.
**Left by a port:** a card's number, holder or expiry of 23 bytes or fewer stays behind where `blood/quick`'s `wipe_card` moved it out (2 copies after a find or a rebuild). Short passwords: 0.
## For a cryptographer
1. What a first half makes to learn the points is thrown away: for a save the login is blank; for a rebuild the slots are real logins sealed under the memo's answers or, where there are none, under 32 random bytes.
2. A rebuild between its halves holds the entries and the memo's answers a second time, as long as the key is asked. If the app does not end it, they stay.
3. A trap while a memo or a slot is lent strands it, unwiped. Both are only copied while lent.
## OWNER
**The app's memo is cut down by the decoy's store.** `QuickTier.rebuild` (QuickTier.swift, about line 940) writes the decoy's store with the same memo as the vault's; a rebuild keeps only the answers it used, so the memo, and the one sealed to disk after it, has the decoy's sites
only, and the next rebuild (each save) asks the key for all others again. `QuickKeyMemo.copy` was made for this and is not called. Found by reading; not run.
