# Step 6: activity, the decoy vault, backups

**An experiment. No cryptographer has read the code that joins the ports; no Swift was compiled.** Linux x86-64. Rust `3f6bfc16`.

18 calls: `activityBoxSize`, `activityMaxShown`, `activityEvent`, `activityLine`, `decoyEntry`; `ActivityBox.init`, `fromBytes`, `toBytes`, `record`; `UnlockedVault.createDecoy`, `openDecoy`, `codePieces`, `openActivityBox`,
`setActivityDecoy`, `addActivity`, `keepDecoyActivity`, `backupHeader`, `openBackup`. `mac/blood-ffi/activity.blood`, `schema/16-activity.toml`, over `blood/actlog`, `blood/vault`, `blood/sync`.
`parts_activity.blood` reads two public fields of a `VaultPublic`; `parts_activity_opening.blood` lends `opening.blood`'s error words. No logic in either.

## Results
| Seed | Cases | Damaged arguments | Wrong | Traps |
|---|---|---|---|---|
| 1, both back ends | 16,884 | 2,797 | 0 | 0 |
| 2, both back ends | 16,923 | 2,763 | 0 | 0 |
| 3, scale 8, both back ends, before one case was added | 133,617 | 21,983 | 0 | 0 |

32 of 32 broken copies caught, each call at least once. They were built in ten libraries, several breaks of calls that do not touch each other in one; `run.sh`, which builds each by itself, was not run. A first try missed two:
for one a case was missing (a vault whose entry key does not read, in a header that names it; added), one shows only when the log it gives is asked. Deepest stack 212 KiB of 512.
In the scale 8 run 24 boxes are made, 152 opened, 208 marked and 56 decoys made: the few calls with under hundreds of cases.
After every call that changes a box or a log, all bytes of it are compared; every call must use exactly the Rust's random bytes.

- **The log's calls:** 90 pairs of a vault and its decoy a seed, each with new sessions and logs that other devices wrote (locked saves, damaged records, odd activity records, some reconciled before). In them `addActivity` and
  `keepDecoyActivity` mixed, known events again, another vault's log. All four answers of `keepDecoyActivity` and both of `addActivity` come up (the case program counts them with `VB_SEEN=1`).
- **The box:** cells no app writes (a wrong length, no JSON, no UTF-8, too few or many values, texts too long, another purpose), a box whose decoy key does not read, vaults whose entry key does not read, more marks than there is room for.
- **Backups:** heads damaged in 6 ways, another vault, another session, and headers tagged by the vault's own key that are none (40 a round).
- **Not reached:** a session that does not know `k` (`createDecoy` then says "malformed"): no call makes one. The two errors only `VaultLog.apply` and `resolve` give.

## Differs from the Rust
1. `keepDecoyActivity` with **one log given twice**: the Rust waits for itself for ever; here it is `CLOSED`. The Swift must not take one lock twice.
2. `activityBoxRecord` takes `ActivityLogin`: of a `FoundLogin` the site, user name and password, which is all the Rust looks at. The Swift copies three fields.
3. `keepDecoyActivity` works out all the records first and then seals them; the Rust does one after the other. The same bytes, draws and log.
4. The marks of the box are all compared; the Rust stops at the first that fits. (The port's choice; it says less.)
5. Without random bytes the Rust panics; here no result. With no object slot left: `CLOSED`.
6. Of two versions of one entry with one date the Rust takes any for the change times, the port the one read last. The cases avoid it.
7. `openBackup`'s answer ends in the number of its `VaultLog`. `test.c` was taught that.

## Is the decoy the same from outside?
The same sizes, draws and bytes as the Rust in every case, for the real session and the decoy's. What can still be told apart **is in the Rust too**, by its text:
- **OWNER: `openActivityBox` takes longer in the decoy.** The real session is done with a cell when its first half opens; the decoy tries both halves of every cell. With a box full of events: 43 ms for the real vault, 86 for the decoy
  (Blood, one core; the Rust was read, not timed). With a box of filler both take 85. Who measures an unlock could tell. Trying both halves always would end it.
- `keepDecoyActivity` runs at a real unlock only. That is the app's order of calls, not this library's.

## Order, and what is lent
The vaults are copied out (no secret), so one may be given twice. `activityBoxRecord` seals with nothing lent and lends the box again only to put the cell in: a trap in the seals leaves it as it was. `addActivity` and `keepDecoyActivity`
lend the session and the logs while they work, as reconcile must: a trap there strands the session's keys, unwiped, and its entries. All that change something ask for room first. A failure leaves the logs as far changed as the Rust does.

## What is left in memory
`residue_activity.c`, 74 patterns: those of `opening.md`, the same of the decoy vault, the two keys derived for activity, a site and a device's name. Both back ends alike.
- **Keys, passwords, codes:** what living objects hold and no more, after each call and each of 7 refusals; **0** off and on the stack when all is ended. A password read from the log stays in the session, as in the Rust, till it ends.
- **Sites and names of events:** some copies stay after the end (11 and 13 to 15 of a run of about ten calls), from the port `blood/actlog`, which copies events without wiping, as the Rust does. My own copies are wiped.
- Registers were not looked at.

## For a cryptographer
1. What joins the ports: the order of draws in `filler_box` and `record_`; `set_box` checks by `open_decoy` that the decoy is this vault's before it marks anything; the seed and copy key are `derived_key` with the Rust's labels, wiped.
2. `openDecoy` and `createDecoy` make the decoy's keys anew each time from `m`; `createDecoy`'s session is released in the port, `keepDecoyActivity`'s here, after a failure too.
3. `openBackup` gives one refusal for whatever does not open, as the Rust. A head too long to be read back is refused only after it is sealed, as in the Rust.
4. `backupHeader` writes the header's JSON here (serde's order of members) and not by the port's `header_parts`, which wants the log as another type: it saves a copy of the whole log.
