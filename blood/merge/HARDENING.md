# Hardening of `merge`

What the port found in the merge of a login's versions (SPEC.md 6.34), and
what became of it. Fixed in the Rust reference first, on Vulti's branch
`harden-merge` (from 336499a), then here; the commits below are that
branch's. Tests are in `crates/vulti-core/tests/`: `merge.rs`,
`merge_fleet.rs`, `merge_wipe.rs`, `sync.rs`; the same cases are in
`merge_tests.blood` and `vectors/merge.jsonl`.

"Old" is the merge of 336499a, which 26.6 has. `merge_fleet.rs` keeps it
(`tests/old/merge.rs`) and runs three devices with any mix of the new
merge, the old one and newest-wins (an app from before change times).

## The issues

| # | What was wrong | An input that showed it | The rule now | Commit | Test |
|---|---|---|---|---|---|
| 1 | A password was lost when two devices changed only the password: the winner had the newest of every field, so nothing was written | password `pw1` at 100; `pw3` at 300 on one device, `pw2` at 400 on the other: `pw3` was nowhere | The merge is also written when the winner lacks a password or history another version had. The history is the union, the latest date of each password, newest first (then by text), no repeats, 10 | 5fe7173 | `a_password_changed_on_two_devices_is_in_the_history` |
| 1a | Which ten passwords stayed depended on what merged first, while the login had no password | twelve past passwords split over two versions with an empty password, one of them in use again on a third | 11 are kept while the password is empty | f20e784 | `the_passwords_remembered_do_not_depend_on_the_order` |
| 2 | The later change time of an equal value was forgotten, and an older change could then win | label `home` at 243 and at 304, `work` at 270: `work` won | Written when a change time is later, too | db2cf8c | `the_last_change_counts_though_it_set_the_same_value` |
| 3 | An earlier `created_at` (and the history, 1) was dropped when no field differed | winner with `created_at` 0 or 200, the other 100 | The earliest that is not 0. Not for the app's own records (`vulti-...`), which are written anew each time and would be merged at every save | 65620c2 | `the_earliest_date_added_is_kept_when_nothing_else_differs`, `ordinary_saves_write_no_merge` |
| 4 | The merge was not associative: a tie went to the newer version and then its whole content, which a merge changes; a change time past its version's date counted in one place and not in another | 106 of 2,000 random triples | See "The order" | 23bc190 | `the_order_of_merging_never_matters`, `a_tie_...`, `every_fleet_settles_whatever_the_order` |
| 5 | `combine` with no logins ended the app | `combine(&[])` | `None`. Its one caller has two logins or more, and passes over a `None` | 0b2a8aa | `combining_no_logins_gives_none` |
| 6 | Members this version does not know are dropped | an entry with `"of_tomorrow":1` | Not changed: for the owner, below | | |
| 7 | What the merge replaced, and its work copies, stayed in freed memory | 13 freed blocks with a secret in one merge | Replaced secrets are wiped, nothing is copied when nothing is written, texts are made at their full length | 4e58bf5 | `a_merge_leaves_no_secret_in_freed_memory` |
| 8 | The harness had `psl` 2.1.284, Vulti 2.1.265 | | `psl = "=2.1.265"` in `harness-merge`; the workspace's `Cargo.lock` has it for every harness | (this repo) | `vectors.rs` |
| 9 | A version dated at the end of the clock's range made the unlock fail (a panic in a debug build; dated 0 or 1 in a release one) | versions at `u64::MAX` and one second before | The date stops at the last there is | 44c8ea5 | `versions_dated_at_the_end_of_time_still_merge` |

## The order (issue 4)

Each field is a pair (change time, value), and the greater pair stays:

- The change time is the version's stamp for the field, else its date, and
  never past its date.
- At one time the values decide, never the versions: the longer text, then
  the greater by bytes; something over nothing; `quick` off over on (no tie
  copies a login into a device's quick tier); more alternate sites; the rest
  member by member.
- "Longer" is needed, not taste: `combine` puts two logins' notes together
  under the time of one of them. The greater text alone could take the half
  over the whole.
- The history is a set of (password, latest date). One that lost is dated
  when it was set: the time it lost depends on what it met. So a date in the
  history can be earlier than when the password was last in use, and
  Password health reads the first as "last changed". It is wrong only when
  the winner has no history of its own, and then errs to "old".
- Members only a locked save has (`edit_of`, `changes`, ...) are cleared;
  no saved login has them.

What it costs: two versions that changed several fields in the same second
can now end with the username of one and the notes of the other. Before, one
version won all the ties, if nothing had been merged before it. A losing
password is in the history either way.

Counts on random triples, the same for Rust and Blood:

| Versions | Triples | merge(a,b) != merge(b,a) | merge(a,a) != a | order within one call | associativity |
|---|---|---|---|---|---|
| any, none deleted | 100,000 | 0 | 0 | 0 | 0 |
| edits made apart | 100,000 | 0 | 0 | 0 | 0 |
| any, some deleted | 100,000 | 0 | 0 | 0 | 1,473 |

**Deletions are left.** Every one of the 1,473 has a deletion with one edit
no later and another no earlier (the test checks it). An edit at 10, a
deletion at 15 and an edit at 20 by a device that had not seen it: if the
two edits meet first, the merge has both; if the deletion meets the first
edit first, that edit is gone, and a marker keeps nothing of it. No rule on
these versions can mend that. The devices still end with one vault. It
would take one of:

- a marker that keeps what it deleted: against SPEC.md 6.15 and 10.4; or
- a counter in each version, one higher at each restore: at one count a
  deletion beats every edit whatever its date. It is a join, but an edit
  made apart from a deletion would no longer bring the login back. A new
  member that old apps drop, so it needs every device updated first.

Neither is done. It is the owner's to choose, and I would leave it.

## Old and new apps on one vault

A new merge is dated two seconds after its newest version, an old one one
second. At one date the record id decides, by chance; with two seconds the
new one always wins over the old one of the same versions
(`a_tie_ends_as_this_merge_settles_it` fails with one second).

| Fix | Do all devices end with one state, in every order? | Loops? | Can the old app undo it? |
|---|---|---|---|
| 1, 1a history | yes | no | Not once a new app has written it and the old one gets it. Yes if the old app merges first, or edits its own version and merges the two before a new app sees them |
| 2 change times | yes | no | the same |
| 3 `created_at` | yes | no | the same |
| 4 ties, times past the date | yes | no | the same; and where the old app merged first, its choice stays |
| 5, 7, 8 | no result changes | | |
| 9 | yes | no | an old app fails or wraps on such a date by itself, as before |

Which state that is can depend on the order where an old app takes part;
with new apps only it does not.

What stands behind it: eight fleets of three devices; 40 seeds times 81
orders of meeting, 60 seeds times 216 orders where the old app acts before,
after or between, and 500 runs of 20 random edits, deletions, meetings and
a login added twice. Every one settled (the limit is 12 rounds); at most 3
were needed when last counted. This is a model of reconcile for signed
records; `convergence.rs` runs the real one with new devices only.

What stays lost until every device is updated: an old app that merges first
retires the version before a new one has seen it
(`an_older_app_that_merges_alone_still_loses_a_password`). It is what
happens today. **No coordinated rollout is needed**: nothing written is new
to an old app, no member and no meaning.

One more write: when an old app has merged the same versions, it dates the
lost password by the merge, the new one takes that later date in, and
writes once more. A login on which an app from before change times keeps
working is merged again after each of its edits.

## Members this version does not know (issue 6)

SPEC.md 6.34 gives the reason: an older build drops `stamps` when it writes
an entry, and "its edit then wins whole, as before". The merge relies on
that: a version without `stamps` changed everything at its date. If older
builds had kept unknown members, they would have carried old change times
past their own edits, and those edits would have lost.

To keep unknown members would take:

- a `#[serde(flatten)]` map in `Entry` and each type inside it (vault.rs,
  blob.rs, totp.rs, passkey.rs, item.rs);
- the apps' `Entry` in vulti-ffi to carry it, or `seal_entry` to put it back
  from the version it was made from: every edit goes through the apps;
- a rule for merging them. One value with one time for all of them would do;
- a rule that a later version's member is safe to carry past an edit by an
  app that does not know it. For `stamps` it was not.

It can be read by old and new apps. But it helps only from the release that
has it on, and each new member would then have to say whether it may be
carried. `stamps` with a key this version does not know are likewise built
anew: the value it dates was dropped, and a time kept without its value
would say "changed to nothing at that time" and could erase the real one.
Keep both or neither.

For the owner: leave it (as now: a new member is lost at the first edit or
merge on an older app), or add the map now so that members after it
survive. Not implemented.

## Wiping (issue 7)

Rust: tested with an allocator that looks into each freed block. Blood:
`Entry.wipe`, and the seam wipes the entries it read, those it made and
their JSON. Rust wipes a passkey's key when it is dropped; Blood has no
such hook, so whoever is done with an entry calls `wipe`.
`harness-merge/tests/wipe.rs` looks through memory after every call.

Until 2026-12-24 `std.json.Doc` read the entries. It unescapes a text into a
buffer it frees unwiped, so every secret written with an escape stayed: 260 of
260 calls in `tests/escaped.rs` left one. An entry refused at a late member
also dropped the secrets already read. Both are closed: `sjson.blood` keeps no
text, and `Entry.parse` wipes what it had read. Not reached: what a move
leaves on the stack of a text short enough to lie in the entry itself.

The caller wipes the versions it passed, the entry it got, and its buffers.

## In other modules' files

- vault.rs: `seal_exact` drops its compacted copy of the entry, `seal_body`
  the entry's JSON (`body`), `carry_password_history` its repeats, without wiping. `Entry`,
  `PastPassword` and `Totp` (totp.rs) derive `Debug`, which prints
  passwords, notes and secrets; so does `Item` (item.rs) and `FileRef`
  (blob.rs, the file's key).
- sync.rs: the same `+ 1` on a date with no check is left in
  `fold_early_logins`, the label step, a new login over a deleted one,
  `reconcile_merging`'s own merge and `resolve`. `scan` and the same-login
  step drop whole entries without wiping.
- vulti-ffi: `pending_password` and Password health take the first date in
  the history for the last change; the entry's own change time would be
  exact, but it is not handed to the apps.
