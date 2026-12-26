# Step 6: a vault's log, and what an open vault does with it

**An experiment. No cryptographer has read the code that joins the ports; no Swift was compiled.** Linux x86-64. Rust `3f6bfc16`.

24 calls. `log.blood`: `VaultLog` `init`, `fromBytes`, `toBytes`, `add`, `apply`, `count`, `deltaFor`, `deltaPartsFor`, `deltaPartsForSketch`, `fingerprint`, `sketch`, `summary`, `version`; `packSummary`, `packDelta`, `unpackSync`,
`deltaChanges`, `sketchFingerprint`, `unseenDevices`, `deviceEntry`. `reconcile.blood`: `UnlockedVault` `sealEntry`, `reconcile`, `resolve`, `mirror`. Over blood/sync, blood/behind, blood/actlog, blood/vault, and the other groups'
`sharing.blood` (the sharing record's merge), `list.blood` (the list's number), `activity.blood` (`remember`). `parts_log.blood` looks at the records a session has read; no logic.

## Results
Library: own back end sha256 `117f417493cf6797`, clang `56e2f36a77ef1670`.

| Part | Seed | Cases | Damaged arguments | Wrong | Traps |
|---|---|---|---|---|---|
| `log` | 1, both back ends | 41,581 | 7,028 | 0 | 0 |
| `log` | 2, both back ends | 41,655 | 6,936 | 0 | 0 |
| `reconcile` | 1, both back ends | 22,060 | 439 | 0 | 0 |
| `reconcile` | 2, both back ends | 21,733 | 376 | 0 | 0 |

Deepest stack 234 KiB of 512. Broken copies: 58 of 58 caught, each call at least once: `log` 28 of 28; `reconcile` 24 of 30 at first. One of the six was an edit that changed nothing, one was named for the wrong call (its log was wrong), and four showed
that the cases lacked something: statuses of members beside a sharing record that has them, devices out of order, retired logins the decoy names, a clock that is put back. With `records_together` added those six, run by themselves, are caught.

- After every call that changes a log the whole log is compared (`toBytes`, `count`, `version`, `fingerprint`, `summary`), after errors too: both sides stop at the same record.
- **Which cases:** two sessions of one vault with a log each, records of locked and unlocked devices, dates seconds apart, deltas between the two; logins added twice, deleted and edited at once, early copies; every record of the app's own, whole,
  damaged, twice; damaged vaults, to which nothing can be sealed (reconcile, resolve, seal and mirror then fail in the middle); logs with 31 to 33 signed batches, 5 of 20 of them signed again as one.
- **Large, once a run:** 6,458 records (5,000 entries, rivals, deletions); then 40 entries and 400 saves of one login, 60 versions of one entry, 256 devices, 300 pieces of junk, 30 versions of the sharing record.
- What was reached is counted by the case program (`VB_SEEN=1`): each error, each kind of save, each field of `VaultContents` filled and empty. **Not reached:** the random source failing; no free slot; an answer past 2 GB.
- **Cases left out:** the Rust itself answers differently from run to run where two versions of an entry have one date (OWNER 1). Such calls are found by asking the Rust 16 times, and are not compared (33 of seed 1, 25 of seed 2).

**Speed** (processor time, the machine shared, one run): the first reconcile of the 6,458 records 2.3 s, the Rust 4.8 s; again, all read, 44 ms and 111 ms.

## Differs from the Rust
1. serde_json's words, as everywhere.
2. `VaultContents.list` is an object's number, not 1, 2, 3 (list.md). Compared: the last one again exactly when the Rust's is.
3. `reconcile` asks for room before it changes anything: the most the answer can take, worked out from the entries. For that it opens the records first. A call that is told "too small" has changed and drawn nothing, but the session has read the log.
   If an owner's device wrote a sharing record in which one member stands many times, the answer can pass that measure: then "too small" comes after the work, and the call that follows gives the same contents with `accepted` and `dropped` counted anew.
   An edit of the library that says when that happens found none in all cases, seeds 1 and 2, own back end.
4. `mirror`: a wanted login whose code has an empty secret and no piece number is taken for "the owner has the code" and is copied without one; the Rust makes the difference by a field that the frame does not keep. No call gives out such a code.
5. `vaultLogAdd` answers `true` always, `unlockedVaultResolve` nothing: the Rust's give nothing.
6. When the random source fails the answer is "no result"; the Rust panics.

## What is left in memory
`residue_log.c` (with `MANY=1` the 150 logins below), both back ends alike: the vault's keys (as opening.md), a login's password, notes, code, earlier password, passkey, a card's number, a file's key, two saves' passwords, and a password of 16 letters.
- On the stack: nothing, after each call and each refusal. Off it, while the session lives: the keys once, and the entries it has read, as in the Rust.
- **After the session ended: nothing of the keys nor of any text longer than 23 bytes. Of the password of 16 letters, which 150 logins had, 2 copies are left (66 after a single reconcile).** Texts of up to 23 bytes lie in the entry itself, not in a block of
  their own; when `blood/vault`'s list of opened records (`kept`) and `blood/sync`'s lists of versions grow, the old block is given back with them in it. The ports' own, changed by nobody here. The Rust has none: its texts are always blocks, wiped.

## For a cryptographer
1. The glue between secrets is in the ports; `reconcile.blood` chooses only which entry is stamped against which (`sealEntry` is the port's `stamped`, then `seal_exact`).
2. Session, vault and log are lent at once. A trap in one of these calls loses all three: `m`, `k`, every key made of them and every entry read stay in memory, unwiped, till the process ends.
3. A call told "too small" and never made again leaves the vault's entries read in the session; they go with it.

## OWNER
1. **vulti-core, `cached_version`:** of two versions of an entry with one date the session takes the one its hash map gives last, so change times, and with them what a later merge keeps, differ from run to run. In `mirror` it shows: one call on one
   log drew 1,168 to 1,616 random bytes in 12 runs. Blood takes the one read last. Breaking the tie by the record's id, as `scan` does, would settle it.
2. Short passwords left after lock, above: a change in `blood/vault`, `blood/merge` (`Entry.parse` could give every secret a block of its own, as `vault.text.own` does), not made.
3. `mirror` adds 1 to a date without a check (`e.updated_at + 1`): past the last date it is 0 in a release build, which is what Blood does, and a panic in a debug one.
