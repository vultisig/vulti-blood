# Sync and the activity log: `sync.rs`, `activity.rs`

Branch `harden-sync` (local, not pushed), worktree
`/Users/dev/Dev/Vulti/worktrees/harden-sync`, from `336499a`, 35 commits.

**Result: 24 issues fixed, 22 of them with a test that failed before (20 and
24 have none, see below). No wire, storage or signature format changed.
All devices converge, old with
new, in every order tried; one case of a deleted login coming back needs a
format change. The suite passes: 391 tests before, 435 after.**

**Corrected after integration (R1):** issue 11's fix could delete a login from
every device where a released and an updated device both tidied it. The model
here had asked only whether devices end the same, which an empty vault
satisfies. See "Two versions deleting each other's copy".

**Corrected again (R2):** `df17d0d`'s message says that joined logins were
already dated by the version they had; they were not. And issue 16's fix took
the deletion of a login that was folded or joined for the user's own. See
"Changes lost to a join".

## Issues fixed

"Old devices": what one that has not updated sees. Every record, batch and
message is still one it reads.

| # | Was wrong | Rule now | Commit | Old devices |
|---|---|---|---|---|
| 1 | `updated_at + 1` at six places: a login dated `u64::MAX` panicked (debug) or got the date 0 (release), so its next change lost to it | One function, `later(now, than)`: later than what it replaces, or the last there is. Update of a login dated at the end fails and the save stays held; a save over a deletion dated there becomes a login of its own | `70a7bbaefe93a118d1c12a4127dae181fee8938e` | not affected |
| 2 | **One damaged character in one device's file deleted that login on every device**: the record did not open, so its good name was signed away | When a loaded log is first read, a record that is not its name's hash leaves that name (and is filed under its own); another device sends the good one again | `16619f382de713308347d15a32b13af1006a12f8` | they still do it to others |
| 3 | A damaged retirement or batch made every other device refuse all that device sent, for good | A retirement its signed batch does not prove goes at the same moment; if real, it comes back with its proof | `c2b1af227afb0385131a601c2d7baf408d2e685a` | not affected |
| 4 | A refused message had already put its batches in the log | Everything is decoded and checked before anything changes | `b2fcc1a9e08be1457c8e305aea3c9c313d99cd51` | not affected |
| 5 | Old batches sent again moved retirements back to the small batches and piled up | A retirement known here stays under the batch it has; batches nothing names go | `53df78fb1c344b6b0a1e8481c4e95ab4cd59a14e` | not affected |
| 6 | `delta_for` cloned the batch once per retirement (8,000 retirements: 2.3 s; 4 times that for twice as many) | Each batch once | `95b3a4a3c2fb950443621823dca026f2af606196` | not affected |
| 7 | All retirements merged into one batch, which goes whole with each part: past about 32,000 (packed) or 12,000 to 15,000 (JSON) it no longer fits a 1 MiB frame, and a device lacking any could never sync | At most 1,024 ids a batch (`BATCH_IDS`); `split` keeps a batch's retirements together; a batch over that never replaces one under it | `cc691b4367133bc849e04f948e5352f99826866b` | read them as before; still make big ones themselves |
| 8 | Each waiting save was compared with every login (2,000 of each: 0.7 s, quadratic): one locked device could make each unlock take minutes | Logins found by key | `0a7edb63d1ad48b79012a39ce77c6f8b0a2289e5` | not affected |
| 9 | A login a later version wrote in a way this one cannot parse counted as junk and was signed away everywhere | If the author's tag verifies it stays in the log, unseen | `b31919a1e4ab4a6f7aedd5c8dbfc26f659001bf6` | they would still drop one: any later format needs this out first |
| 10 | Of several locked saves for one new login only the newest was kept: its 2FA code or notes were lost, and a save dated ahead made an honest one vanish | One login with the last to set each field, and the other passwords in its history. A save counts as made now at the latest | `8851fa10d26e0da72d7d130bd35cf40e047e78ee` | one that takes the group in first still loses them |
| 11 | "Keep both" was undone at the next read when the first login had been saved while locked: the older login and its history were deleted | Only a copy no newer than the login folds into it | `21e8f268700fe8818667375e3ecdb6f5962b8080`, **put right by** `abbce4ebc1d78032510ad05b344454bc3576c6b4` | they can still fold it |
| 12 | An early copy without notes or label asked to empty the notes, and cleared the label unasked | Only what a copy holds counts | `861b749ef447be533f1e144f83f9911af2bb8b20` | not affected |
| 13 | The same login added twice became one with the newest's "no 2FA code", so the code was gone | What only one has stays; with two different codes both logins stay | `5f82c4d27994c77e1da490f774b68ee35424f596` | they can still lose it |
| 14 | **A deletion marker, kept for good on every device, held the login's 2FA secret, passkey private key and label** (the apps clear only some fields), a folded copy's the whole login, and a file's its key | A marker holds id, dates and a file's blob id. One that holds more is written again without it, dated one second later, once | `2d2de440611974e5c98f4af834a93133cde43738` | take the bare one like any newer version |
| 15 | An edit older than a deletion was merged into one newer than both when all three met at once | A version no newer than a deletion in the log takes no part | `09b5be26659741143c7d95ca2591678c0bc0cba9` | not affected |
| 16 | Deleting a login with a change to it waiting brought it back as a new login, with password and notes | An Edit no newer than a deletion read together with the login goes with it | `a0bde258f0128a1766eed51cef696e81b7b9a8a0` | not affected |
| 17 | The same waiting change, sealed by two devices, was asked about twice; refusing one left the other | Same content and times: one stays, the same on every device | `283f5affeb445aab0c7f07c4456f8346a0ca8899` | not affected |
| 18 | The label of a login saved while locked went in as it came, any length | Cleaned like the others | `a98ba3b29f0bc8757c34683c5898124f1f11b86c` | not affected |
| 19 | `Debug` of `PendingSave` and `Reconciled` printed passwords, notes, items | Ids, dates and field names only | `47f4a47fc309e008509b1b9570370172c8b875eb` | not affected |
| 20 | Versions that lost, saves taken in and markers were freed unwiped | Wiped when dropped | `46869a61c441fa23b892b12eb5baabd9278f0329` | not affected |
| 21 | An activity record dated `u64::MAX`: overflow, twice | Stops at the last date | `0a06dc19d637ad2c6de30ddbc07ea90298fa13e0` | not affected |
| 22 | **One locked device could write events dated years ahead that pushed every real event out for good** (a stolen phone hiding itself) | An event more than a day past its record's date comes after all others; stored as it is | `b843a6235cc15206d8793ee3ace603d6ab9f5b94` | still show the false ones first |
| 23 | One long event emptied the whole record at the next write; a long kind made `box_plain` loop for ever | Texts read back are cut to the lengths the app writes | `a2eb4751fdb23a651a4c18310792397c9c0a9c92` | not affected |
| 24 | The two derived keys that hide the decoy's activity were not wiped | Wiped | `6c76e2fc5649b1dd24e881b4c103b02ed1b5d2d8` | not affected |

Tests only: `ded505592ac9fdb517718670ab43ba3ff01445e0` (fuzzers) and
`ec105c8f576a45b2a6c662347faaa18ed8156820` (three devices).

No failing-before run: 20 (its test calls `wipe`, which did not exist, so
"before" was a compile error) and 24 (nothing to observe). 9 is not a fault
any released version can trigger yet; its test did fail before. 14 changes
what a deleted file's marker holds, so SPEC issue 22 says so now.

## The questions asked

1. **Dates far ahead.** An authenticated version's date is never judged by a
   device's clock: the reader's can be the wrong one, and two devices that
   ranked differently could each sign away the version the other keeps, which
   loses the login everywhere. So order depends only on the dates written, and
   what replaces a version is later than it. Where only a locked device spoke
   (proposals, activity events) a date ahead gives no advantage.
   Three of the overflows (merge and combine) are `harden-merge`'s commit
   `44c8ea5` and were left to it: **until both are merged, `harden-sync` alone
   still overflows there.**
2. **`syncedAt + 300`** is in the apps only; the core has no such sum.
   `harden-behind` caps the time the core reports at the year 9999.
3. **Deletions**: next section.
4. **Resend loop: real, in the Mac and desktop apps.** See "Reported".

## Two versions deleting each other's copy

**Cause.** A login saved while locked and added again unlocked is two entries.
A released device always deletes the early copy for the other. Since `21e8f26`
this version skipped that fold when the other was newer; the join after it then
kept the oldest, the early copy, and deleted the other.

**Rule.** Of several entries for one login, the one that stays is the least by
(is it the released version's early copy, `created_at`, id): `stays` in
`sync.rs`. That is the released order for every pair, and total, so no two
devices can delete crosswise. The survivor keeps its own `created_at`.

| Commit | What | Failed before |
|---|---|---|
| `abbce4ebc1d78032510ad05b344454bc3576c6b4` | The rule. Test on a log written by the real 336499a core | yes, 2 tests |
| `df17d0d4fd49f80fba93d3ed7a2115f0730fc2ef` | A folded copy's deletion is dated by the copy, not the clock: it no longer beats an edit made meanwhile elsewhere | yes |
| `5613a634ce1b3ca072222c1a56429b08b03dd119` | The copy's earlier passwords go to the login's history, where there is room | yes |
| `13ec46e53d159aad12692688516cf650e06837e1` | A waiting save no longer names a login folded away in the same read | yes |
| `f17ee6e881b91d3db5a22cf06fdca28d2f81e011` | Style only | |

**Needed on the integration tree**, where hosts such as `acme.okta.com` are
sites of their own but released devices still read them as `okta.com`:
`/private/tmp/claude-501/s/599319929471/scratchpad/sync/reconcile-crossing.patch`,
applied after merging. It reads the early copy with `released_site`, and stops
issue 16's fix from dropping an Edit when the login may have been folded by a
released device, not deleted by a user. Both of its tests fail on the plain merge.

**Model.** 16,200 random runs a fleet: 27 meeting orders by 6 time orders, 100
times each; saves, adds, edits, renames, deletions, Keep both and Update; the
real old and new engines. Counts are runs, on the integration tree before and
after. "Mixed" is the range over the six mixes.

| | Old only | New, before | New, after | Mixed, before | Mixed, after |
|---|---|---|---|---|---|
| **Every login gone, none deleted** | 0 | 0 | **0** | 71 to 86 | **0** |
| A password saved unlocked is nowhere, nothing deleted | 527 | 5 | **0** | 194 to 341 | 57 to 198 |
| ... and in neither the old-only nor new-only run of that seed | | | | 133 to 149 | 5 to 10 |
| Unlocked password replaced without review | 0 | 2 | **0** | 39 to 44 | 0 (1 in one mix) |
| A password saved while locked is nowhere | 932 | 160 | 29 | 712 to 944 | 258 to 496 |
| Devices end different, or never settle | 0 | 0 | 0 | 0 | 0 |

"Replaced without review" is not judged in the quarter of runs that mix hosts.
`harden-sync` alone still loses unlocked passwords (516 of 16,200, new only):
that is the merge fault `harden-merge` fixes. It loses no whole login.

What is left in mixed fleets: the traced runs (seeds 1788, 7245, 428, 2326) show
the released device's own fold, dated by its clock and without the history. An
updated device cannot tell that deletion from a user's. Not every run was traced.

## Changes lost to a join

| Commit | What | Failed before |
|---|---|---|
| `fd6f0f79028cf68e9be6381b30755e9c459d95c7` | R2. A joined login's deletion is dated one second after its own version, not after the newest of the group: a new password set elsewhere meanwhile outlives it | yes |
| `8449246d691709167340a908019a9da22b411480` | A fold's review Edit is not dropped by that fold's own deletion once the login is renamed | yes |
| `72320275534701c7be555bbeb15086526f0ea2a5` | Several saves for a login renamed since all leave their passwords, not only the newest | yes |
| `7ff5c9223d61df46fb51fc703c54c8832c790061` | A change that waited for a login is not dropped because the login was joined to another and that one renamed | yes |

**Released devices.** They delete the same entry: which one stays does not
depend on the dates, so there is no crossing. They take the marker, since it
is newer than the version it deletes. Only its date differs (theirs is
`newest + 1`), and the later one stands. A version of the deleted login that lies between
the two dates lives on as a login of its own.

**The last commit is a judgement from dates.** A marker holds no reason. One
dated exactly a second after the version it beat is taken for a join's or a
fold's. A user who deletes a login in the very second after its last change
sees what waited for it once more; nothing is lost by that.

**Model**, integration tree `5e81b86` before → after, 16,200 runs a fleet of two or
three devices (o released, n updated), now also with two logins for one site
from the start and "edit to the other's password". Counts are runs. It is
harsher than the model above, so the counts do not compare with that table.

| |ooo|nnn|on|oon|ono|noo|onn|non|nno|
|---|---|---|---|---|---|---|---|---|---|
|every login gone|0|0→0|0→0|0→0|0→0|0→0|0→0|0→0|0→0|
|unlocked pw nowhere|1023|55→22|140→137|407→392|385→378|400→389|153→130|168→142|152→134|
| mixed only|0|0→0|4→4|12→12|7→7|9→8|7→7|8→8|6→5|
| by new|0|55→22|16→13|62→53|57→51|56→49|63→44|66→45|62→43|
|replaced w/o review|0|0→0|1→1|1→1|0→0|0→0|0→0|0→0|0→0|
|P2w|0|0→0|6→6|19→19|13→13|20→20|9→9|18→18|11→11|
|locked pw nowhere|674|8→3|162→159|330→326|319→316|341→339|166→164|191→184|180→180|
| mixed only|0|0→0|33→32|32→30|25→24|31→30|34→34|42→40|33→33|
| by new|0|8→3|60→57|118→115|118→115|121→118|111→109|116→110|112→112|
|end different|0|0→0|0→0|0→0|0→0|0→0|0→0|0→0|0→0|
|never settle|0|0→0|0→0|0→0|0→0|0→0|0→0|0→0|0→0|

"Mixed only": in neither the old-only nor the new-only run of that seed. "By
new": an updated device's read was among those that dropped it. No count rose in any mix.

**Locked passwords still lost among updated devices**, each run traced:

- The first model lost 29. 18 are fixed. The other 11 (seeds 814, 2974, 3060,
  5291, 6547, 6846, 7429, 8455, 12482, 12860, 15889) and the new model's 3 (4767, 5311, 9486)
  are one case: a newer save for the same login had replaced that password, and
  the newer one was then folded or joined away. The older one is below the
  deletion when it arrives.
- The 22 unlocked ones are the same with an edit: an edit older than the version
  that was joined away. Two plain edits would have kept the older password in the
  history, but the marker does not say that it was a join. See the proposal.

## Hosts as released versions stored them

`stored-hosts.patch`, for `align-core` (`ac56a06`), after the two others.
`login_key`, `proposal_key` and the member check read a stored host with
`site_of_login`.

**Before it, this was a crossing without end.** A locked Edit for a login
stored as `bank.com..` had no login here, so it became a new one. A released
device folded that back into an Edit; the updated one took it in again, for
ever, and passwords were dropped on the way.

**The lenient reader alone was not enough.** The Edit that a released fold
makes names the copy's host as stored, `okta.com..`. The rule that puts such an
Edit under the login on `acme.okta.com` compared text with `okta.com`, so the
same loop stayed (37 of 1,620 runs). `names_released_site` now decides it, for
the sync and for the member check.

**Model**, 8,100 runs a fleet, hosts stored as `bank.com..`, `BANK.com.`,
`login.bank.com..`, `acme.okta.com..`, `okta.com..`, `www.al.0`, `al.0..`,
`10.0.0.01`, `10.0.0.1..`, `0x7f.1`, `127.1` and their clean forms:

| |ooo|nnn|on|oon|ono|noo|onn|non|nno|
|---|---|---|---|---|---|---|---|---|---|
|every login gone|0|0→0|0→0|0→0|0→0|0→0|0→0|0→0|0→0|
|unlocked pw nowhere|444|4→8|65→64|192→186|157→154|183→181|64→56|62→67|60→64|
| mixed only|0|0→0|18→7|28→12|17→7|10→2|18→7|13→3|9→4|
| by new|0|4→8|9→9|24→21|24→18|24→19|22→18|21→18|21→19|
|replaced w/o review|0|0→0|1→1|5→0|4→0|0→0|6→0|1→0|0→0|
|P2w|0|0→0|3→0|0→0|2→0|0→0|5→0|0→0|0→0|
|locked pw nowhere|310|0→2|392→91|464→189|419→192|224→189|320→139|180→129|170→148|
| mixed only|0|0→0|327→39|308→47|267→46|94→42|235→64|111→55|96→65|
| by new|0|0→2|122→32|135→59|120→73|126→64|125→68|136→61|121→82|
|end different|0|0→0|611→0|608→0|572→0|596→0|644→0|670→0|642→0|
|never settle|0|0→0|611→0|608→0|572→0|596→0|644→0|670→0|642→0|

Two devices of either kind with each other always settled, before too: only
a mix loops. "Unlocked nowhere" is a little higher in `nnn` (4 to 8), `non` and
`nno`, and "locked nowhere" in `nnn` (0 to 2). All 10 seeds of `nnn` were
traced: these hosts are now joined as one login, so the joined-away case above
applies to them too. The `non` and `nno` runs were not traced one by one; what
only a mix loses, and what an updated device drops, fell in both. The rest is mostly
the released device's own fold, as with clean hosts, in the runs traced.

## The decoy's copies (review of `5e81b86`)

- **Right for what it covers**: 400 random runs of two devices, each with a real
  and a decoy vault, never showed a history, a waiting save, or anything but what
  the mirror was given.
- **It leaves one way open.** The decoy opened by its own password reads with
  the ordinary `reconcile`, as it cannot know what it is. After a sync it can find
  two copies, and the replaced password goes into the history (4 of 400 runs that open
  it). The mirror did not compare histories, so it stayed for good.
  `decoy-history.patch` lets the next real unlock empty it; its test failed before.
  Until that unlock, someone with the decoy's password can read that one earlier password.
- **Survivor rule and `5613a63`**: a copy meets a join or a fold only if the
  real vault passed on both logins, and its own read has joined them by then.
  No run made a history that way.

## Three devices

`tests/deletions.rs` (in the suite) runs 216 choices of what three devices
do, each with one set of times and one order of meeting (all 27 orders occur
across them). The larger model was a
scratch program with the real engines, old (`336499a`) and new side by side,
exchanging JSON. Each of three offline devices does one of eight things to
one login (nothing, new password, new notes, delete, edit then delete, delete
then save again, locked Edit, locked Add) at every order of times, then they
meet two at a time in all 27 orders of three meetings, reading after each or
only at the end, and then until nothing changes.

| | Old only | This branch only | Mixed, all six | All branches merged | Merged, with old (3 mixes) |
|---|---|---|---|---|---|
| Runs | 17,220 | 86,016 | 39,704 | 17,220 | 19,852 |
| **Devices end different, or never settle** | 0 | 0 | 0 | 0 | 0 |
| Deleted login back (no locked save involved) | 0 | 0 | 0 | 0 | 0 |
| Later edit lost | 0 | 0 | 0 | 0 | 0 |
| Deleted secret left in a log | 2,856 | 0 | 0 | 0 | 0 |
| Locked Add lost | 170 | 0 | 176 | 0 | 12 |
| A password lost with nothing deleted | 418 | 2,172 | 1,012 | 0 | 44 |
| Locked Edit older than the deletion became a login | 924 | 3,888 | 2,200 | 765 | 1,064 |
| *Choices tried (of 3,072 a fleet)* | 615 | 3,072 | 1,418 | 615 | 709 |
| Choices whose content depends on who met first: edits only | 3 | 18 | 8 | 0 | 7 |
| ... with a deletion | 30 | 90 | 76 | 78 | 103 |
| ... with a locked save | 74 | 444 | 141 | 133 | 128 |

- **In all 180,012 runs every device ended with the same vault**, old, new and
  mixed. No run without a locked save brought a deleted login back, and none
  lost a later edit.
- Old devices alone kept the deleted login's 2FA secret in the log for good.
  One updated device is enough to clean every device's log. (Not from their
  backups.)
- The lost password is the merge fault that `harden-merge` fixes; with all
  branches merged it is gone among updated devices.
- "Locked Add lost" is issue 10, still there where an old device takes the
  group in first.
- The locked Edit of a deleted login is only fixed where one device reads both
  together (issue 16). It is the commonest thing left: see the proposal.
- The columns have different numbers of runs, so compare zero with not zero,
  not one count with another.
- Only the second column tried every choice; the others a sample spread over
  all operations, times and fleets.

How deletion works, exactly:

- A deletion is a version: the latest date wins, a tie goes to the greater
  record id. An edit dated later than the deletion brings the login back,
  whoever made it; an older one is retired when the two meet.
- Whether an *older* edit's fields are in a login that a *later* edit brings
  back depends on who met first: if the two edits met before the deletion
  arrived they are already one version. All devices still agree. By
  `harden-merge`'s own account this is where its model's 1,473 in 100,000
  come from; I did not rerun that model.
- The bare marker is one second later than the app's. A concurrent edit dated
  exactly that second now ties with it instead of winning.

### What needs a format change (proposal, not done)

- **A marker does not say that its login lives on in another entry.** Proposal:
  an additive `joined_into` id on markers made by a join or a fold. An older
  edit that arrives later could then go to that login's history, and the
  guess from dates in `7ff5c92` could go. Old versions ignore it.

- **A locked Edit of a login deleted elsewhere** becomes a login again when it
  arrives after the marker: a locked device's Edit names site and username,
  the marker names neither. Proposal: an additive `for_id` on locked Edits
  (the quick store would carry the entry id), which old versions ignore; a
  marker with that id and no older than the Edit then drops it.
- **"Older than the deletion" is forgotten** once a login is saved again and
  the marker is retired. Proposal: an additive `deleted_before` date on the
  new version. Old versions would drop it when they rewrite the entry.
- **Unknown members** (fields of a later version) are lost when an old version
  edits an entry. This stays the owner's open question from `harden-item`;
  commit `b31919a` only covers records that do not parse at all.

## Fuzzing

`tests/sync_fuzz.rs`, seeded, release with overflow checks and debug
assertions on, 1,200,000 damaged inputs each (`FUZZ_N`; 20,000 in the suite,
2,000 for `split`). No panic, no input taken in that read back differently, no
refused message that changed a log. The machine was busy; "slowest" is
mostly that.

| Parser | Inputs/s | Taken | Slowest |
|---|---|---|---|
| `Summary::unpack` | 584,172 | 166,990 | 7 ms |
| `Delta::unpack`, then `apply` | 14,476 | 179,371 | 281 ms |
| `Sketch::unpack` | 542,633 | 143,326 | 26 ms |
| `VaultLog` JSON, sketched and sent on (1 in 200 reconciled and synced) | 35,060 | 245,469 | 147 ms |
| `Delta` JSON, then `apply` | 69,808 | 245,440 | 35 ms |
| `Summary` JSON | 244,966 | 170,834 | 16 ms |
| `Delta::split` | 30,201 | all | |
| `ActivityBox::from_bytes` (1 in 2,000 opened) | 7,242 | 1,006,250 | 498 ms |
| Activity record rows | 59,703 | 104,615 | 68 ms |

## Reported, not changed

- **Resend loop** (`VaultSession.keepShares`, `FolderOwner.keep`): both
  compare the *merged* `sent` with their own digest. Two linked, unlocked
  owner computers whose versions digest the same contents differently each
  find the other's `sent`, write the package and a status record, and so wake
  the other. Reproduced with the real records and merge rule but a stand-in
  for the app's loop: 51 packages in 50 rounds and no end; comparing with this
  device's own last `sent` instead gives 2. That is the fix, in the apps.
  Phone members are not affected (read, not run): each connection keeps its
  own last digest.
- `docs/PQ-HYBRID.md`, "Merging batches", still says one batch for every
  retired record; it is now one per 1,024. Not a file I own.
- A log that already has one huge batch keeps it until its next merge, and
  sends it with each part till then. A plain `Summary` (32 bytes an id) also
  passes a frame at about 32,000 items; the sketch does not.
- A locked device can still fill the log with junk proposals: each is retired
  at the next unlock, but its id stays for good and `version()` grows.
- A damaged log mended by commits 2 and 3 can report a lower `version()`
  until it has synced; a member then keeps its newer package.
- Several member Edits of one deleted note: only the newest is kept.
- `activity::add`, `keep_decoy` and the ffi's `activity_records` fallback
  reconcile without the sharing record's own merge. If two versions of that
  record meet there, field merge decides. By reading only.
- `vault.rs` (not mine): the session cache's copies of entries, and `Debug`
  of `Entry` and `Totp`.
- The apps' `max(now, updatedAt + 1)`: Swift traps and Kotlin wraps at the
  end of the range.

### Needs the owner and a cryptographer

- **Can merging tell a decoy from a real vault?** By reading, except where a
  test is named.
  - On screen, `5e81b86` adds no difference. What it does not remove: no
    copy has earlier passwords, whatever its age. A password changed in the decoy gets a
    history, which the next real unlock takes away with the change (SPEC issue 32).
  - To someone who opens the decoy and reads its raw records, yes. A real
    vault's edits from two devices leave a merged version dated two seconds past
    the newest, with dates for single fields (`stamps`). Copies carry no such
    dates, and the mirror leaves out versions that lost instead of merging them. A decoy
    merged by its own password does look like a real one.
  - Not from merging, but the same question: `mirror` leaves out a login's
    label, second factor and other sites, and it does not notice when only a login's
    2FA code or passkey changed, so the decoy keeps the old one.
  - Without the decoy's password, records are sealed as before: nothing here
    changes what is seen.

- Retirement batches are signed exactly as before, over a sorted id list, but
  there can now be several for one vault where there was one. I see no harm:
  each is as valid alone as a batch for one save always was. No primitive,
  message format or context string was touched.

## Merging

**Patches for later trees**, in `reports/hardening/patches/`, in this order:
`join-dates.patch` (the four commits of "Changes lost to a join"),
`decoy-history.patch`, both on `5e81b86` or `align-core`; then `stored-hosts.patch`, on
`align-core` only. Merging `harden-sync` instead of the first conflicts in one line of the
join: keep `out.deleted.insert(e.id.clone(), later(0, e.updated_at))`. That also
replaces the line that the paragraph below asks for.

`harden-merge`, `-item`, `-behind`, `-hashes`, `-usage`, `-login_page`,
`-quick`, `-cvault`, `-cproto`, `-small3` and `-csv` merge onto this branch
without a conflict, in that order. `-totp` and `-health` conflict with others
of them (one `use` line in `totp.rs`, one paragraph of SPEC), not with this.

**One line to change when `harden-merge` and `harden-behind` are both in**:
`out.deleted.insert(e.id.clone(), newest + 1)` in `sync.rs` must be
`newest.saturating_add(1)`, or `versions_dated_at_the_end_of_time_still_merge`
fails with an overflow. With it, the sync, merge, merge_fleet, convergence,
vault_v3, activity, sketch, history and hardening tests pass on the merge
(debug build). The full workspace was not run on it.

## For the porter

**The log.** Three maps: `records` (id, the SHA-256 of the sealed bytes, to
those bytes), `retired` (id to a batch's name) and `batches` (name, the hash
of its message, to a sorted id list with two signatures). An id is in
`records` or `retired`, never both; every retirement's batch is held, lists
it and verifies. `mend` makes this so once after loading; `apply` and
`retire_all` keep it so.

**A sync.** Each side sends a summary (or a sketch: salted 12-bit hashes,
Golomb coded, that can only err towards "you have it"), gets a delta, applies
it. `apply` is check everything, then change; order in it matters: add
batches, move retirements to bigger batches, add retirements, drop records,
add records, drop unnamed batches.

**A reconcile**, in this order: mend; scan (open each record; newest by
(date, id) per entry; the rest rivals; unsigned ones proposals; signed but
unreadable ones left alone); the caller's merge for the sharing record; field
merge with rivals newer than any deletion; strip markers; group proposals by
login (none live: one new login, or dropped if it was deleted; live: waiting,
or applied at once when only the label is new); fold early copies; join the
same login added twice; retire everything replaced in signed batches of
1,024.

**The rule never to break**: a record is retired only where a higher-ranked
version of the same entry is in the log. Rank is (date, record id) and nothing
else, on every device and in every version.

**Activity.** A box of 128 cells, each two sealed halves (real, decoy), written
locked, never growing. At unlock its events go into this device's record, an
entry with a fixed size budget, newest first; the decoy vault gets copies.

**Through the seam** (`vc_*`): in `sync.rs` `record_id`, `Batch::id`,
`sketch_hash`, `fingerprint`, `accepted_id`, `accepted_login_id` and the
duplicate check hash (`vc_sha256*`); `Batch::verify` and `retire_all` verify
and sign (ECDSA P-384 and ML-DSA-65); `scan`, `wrote`, `write` and every
`seal_exact`/`seal_entry` open and seal records. In `activity.rs`
`Event::new`, `ActivityBox::new` and `record` take randomness and seal cells,
`open` opens them, `mark` hashes, `set_decoy`'s filler and `copy_id` are HMAC
under `derived_key`. `seam/crypto.h` as I read it has hashes, HMAC, sealing and
randomness, but **no batch signature, no batch verification, no author tag
and no `derived_key`**: those four are missing for this module.

**Shared types**: `Entry`, `PastPassword`, `VaultPublic`, `UnlockedVault`,
`RetireSig` (vault), `Totp`, `Item`, `FileRef`, `Passkey`; `merge.rs`
(`merge_versions`, `combine`, `after`); `VaultLog` in backup and vulti-host;
`Changes`, `PendingSave`, `Resolution`, `Reconciled`, `Merge` in the ffi.

**Easy to get wrong**: every date sum saturates; string order is by byte;
maps iterate in id order and `split` and `retire_all` rely on it; JSON names
of the packed and stored forms are fixed.

## Tests

`cargo test -j 6 --offline --release --workspace --no-fail-fast`

- Before (`336499a`): exit 0, 37 suites, 391 passed, 0 failed, 4 ignored.
- After (`ec105c8`): 41 suites, 426 passed, 0 failed, 4 ignored.
- With the R1 fix (`f17ee6e`): 42 suites, 431 passed, 0 failed, 4 ignored.
- With the R2 fixes (`7ff5c92`): 42 suites, 435 passed, 0 failed, 4 ignored.
- `5e81b86` with `join-dates` and `decoy-history`: 69 suites, 704 passed, 0 failed, 8 ignored.
- `align-core` `ac56a06` with all three patches: 75 suites, 755 passed, 0 failed, 8 ignored.
- Integration tree (`a7ca1a9`) with it and the patch: 69 suites, 697 passed, 0 failed, 8 ignored.
- Nothing was failing before.

Every result line at `ec105c8`:

```
vulti_core unittests src/lib.rs: test result: ok. 97 passed; 0 failed; 3 ignored; 0 measured; 0 filtered out; finished in 423.27s
tests/activity.rs: test result: ok. 8 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 1.26s
tests/activity_hardening.rs: test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.45s
tests/backup.rs: test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.16s
tests/cards.rs: test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.06s
tests/changes.rs: test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
tests/code_import.rs: test result: ok. 12 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
tests/codes.rs: test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.06s
tests/convergence.rs: test result: ok. 5 passed; 0 failed; 1 ignored; 0 measured; 0 filtered out; finished in 11.76s
tests/cosign.rs: test result: ok. 9 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.11s
tests/curve_p384.rs: test result: ok. 6 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.10s
tests/deletions.rs: test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 8.95s
tests/device.rs: test result: ok. 6 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.04s
tests/emergency.rs: test result: ok. 12 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 4.07s
tests/flow.rs: test result: ok. 9 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.12s
tests/folders.rs: test result: ok. 2 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
tests/frost.rs: test result: ok. 7 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 2.21s
tests/history.rs: test result: ok. 15 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.08s
tests/import_counts.rs: test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 5.68s
tests/items.rs: test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.06s
tests/known_answers.rs: test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.05s
tests/pairing.rs: test result: ok. 10 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.06s
tests/pairing_v3.rs: test result: ok. 11 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.02s
tests/passkeys.rs: test result: ok. 6 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.06s
tests/quick.rs: test result: ok. 11 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.01s
tests/quick_agrees.rs: test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 9.78s
tests/quick_items.rs: test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.08s
tests/seal3.rs: test result: ok. 7 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.01s
tests/share.rs: test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.11s
tests/sketch.rs: test result: ok. 7 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 14.63s
tests/sync.rs: test result: ok. 20 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.14s
tests/sync_fuzz.rs: test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 4.81s
tests/sync_hardening.rs: test result: ok. 23 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 18.12s
tests/vault_v3.rs: test result: ok. 8 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 4.89s
tests/vaults.rs: test result: ok. 7 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.03s
vulti_ffi unittests src/lib.rs: test result: ok. 69 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 9.09s
tests/device_package.rs: test result: ok. 8 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.01s
vulti_host unittests src/main.rs: test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
vulti_relay unittests src/main.rs: test result: ok. 8 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
vulti_core: test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
vulti_ffi: test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
```

`cargo fmt --check` and `cargo clippy -p vulti-core --all-targets` are clean.
