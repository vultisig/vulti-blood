# usage: hardening

Every issue found while porting `usage` (use history, SPEC.md 6.28), fixed
in the Rust reference first and mirrored in Blood. Rules:
PORTING.md, "Hardening: issues are fixed, not carried over".

- Reference: Vulti branch `harden-usage`, worktree
  `/Users/dev/Dev/Vulti/worktrees/harden-usage`, from
  `336499a3f89d4d6bc3a84789e0e01a0dee2b19cf`. Seven commits, not pushed.
  Only `crates/vulti-core/src/usage.rs` and SPEC.md 6.28 change.
- The harness was pinned to the branch's last commit,
  `f4d743baa0a32152b3b5b44be741cd1b16d13138`; it is at 3f6bfc16 now, whose
  `usage.rs` is the same (reports/mac/older/usage.md).
- Each fix has a test in `usage.rs` that fails on the commit before it
  (run against the old code each time), the same test in
  `usage_tests.blood`, and cases in `vectors/usage.jsonl`
  (`hardening_cases` in `harness/usage/src/gen.rs`).

## The issues

| # | What was wrong | An input that showed it | The rule now | Commit | Test |
|---|---|---|---|---|---|
| 1 | A day, a count or `since` above 2^32 - 1 was cut to its low 32 bits when read. `day(t)` did the same to a time past the last day. One number of the wrong kind made the whole record unreadable, so the device's next use replaced its history with a new record. | `"a":[now,4294967301,7]` read as 7 uses on 6 January 1970. `"b":[now,19990,1.5]` made the record `None`. | Only what is damaged is left out: that day's count; a last use that is not a time reads as none (0); a `since` that is not a day reads as `NO_DAY` (later than any); an entry that is not a list is skipped. A time past the last day is the last day. Still not a record: not JSON, not version 1, no `u` object. | `a5e32f9210be149987c9ec656429fd728a695d07` | `a_damaged_number_is_left_out_and_nothing_else`, `a_time_past_the_last_day_is_the_last_day` |
| 2 | A day listed twice in an entry stayed two cells: both took a place among the 20,000, and which one the next use raised depended on the binary search. | `"a":[t,20000,1,20000,2]` | One day, the counts added (saturating), written back that way. | `ce5aa57af52021c8b5fbd906b30c6d9e37728b0f` | `a_day_listed_twice_is_one_day` |
| 3 | A stuck entry: a last use in the future (the clock was ahead once) held back every later use of that entry on that device until that time came. | `"a":[now + 400 days,19990,2]`, then a use of `a` now: `None`. | A last use later than now + 1 hour (`CLOCK_SLACK_SECS`) is no last use. `add` counts the use and makes it the last. `entry_usage` and `summary` do not report it. | `3c1d27866cdc579fde7beb2d25df8d54a4e2d74b` | `a_last_use_from_the_future_does_not_hold_uses_back` |
| 4 | Over 20,000 cells every cell of the cut day went, however many: with more entries used on one day than a record keeps, all of them, the new use too, and the record was written empty every time. Days yet to come were never the oldest, so they kept their places for ever while counted days went. | 20,000 entries used today, plus one: an empty record. A full record with a cell on day 2^32 - 1: it never goes. | Exactly as many cells go as are over: days after tomorrow first (the farthest first), then the oldest; within one day, by entry id. The same record is cut the same way on every device. | `db71a0ba9144e07dde1c4ab605a861c8a30e4c56` | `over_the_most_only_as_many_go_as_are_over`, `over_the_most_days_yet_to_come_go_first` |
| 5 | An entry whose only day was cut was forgotten with its last use. The same use, still in the device's Recent, was counted again at the next call, the record was rewritten, and another cell was pushed out: a full record lost a little history every time Recent was shared. | A full record, then `add` twice with the same own uses: the second call wrote again. | Such an entry stays as `"id":[last]` with no day until its last use is 730 days old. | `52d58d599998098169d630ac05bfc5c35fc865d9` | `a_use_whose_day_went_is_not_counted_again` |
| 6 | `summary` returned two `HashMap`s: anything that went through them met the entries in a different order on each run. | Two runs of the same summary, iterated. | Two `BTreeMap`s, in id order, with the same ids. `Summary` can be compared. | `f0535dda37d77401072cd0e78bd37415a8d3dc2b` | `the_summary_is_in_the_order_of_the_ids` |
| 7 | (Follows from 1.) A record whose `since` cannot be read never says since when it counted, so a vault with only that record never calls a login unused. | `"since":4294967301` | At the device's next counted use, `since` becomes the oldest day the record keeps, today at the latest. | `f4d743baa0a32152b3b5b44be741cd1b16d13138` | `a_since_that_could_not_be_read_is_set_again` |

Blood mirrors all seven in `usage.blood`. It never had issue 6: its
`Summary` was already one vector in id order.

## Compatibility, fix by fix

A device rewrites only its own record; every device reads all of them.
`harness/usage/tests/compat.rs` builds both versions of the reference (336499a
and the pin) into one test and runs vaults of three devices (one old, one
hardened, one that moves from old to new half way) for 30 rounds: after
every round both versions parse every record to the same value and give
the same totals, recent counts, months, device shares, last uses and
`since`. It does the same at 20,000 cells.

| # | Records already stored | Old device reading a hardened device's record | Hardened device reading an old device's record |
|---|---|---|---|
| 1 | Every record either version wrote reads exactly as before. Only records with numbers no version writes read differently: they were unreadable or wrapped, and now give what is intact. | Nothing new is written. | Same record, same totals. |
| 2 | Totals unchanged: the two cells were summed before, and are one cell with the sum now. | Reads the merged cell as an ordinary day. | No version writes a day twice. |
| 3 | Nothing is removed. A record with a last use in the future keeps it until its own device counts a new use. | After the repair the record is ordinary. Before it, an old device still shows that last use in the future where a hardened one shows none: last use only, the totals agree. | Same totals. |
| 4 | Nothing changes under 20,000 cells. Over it, a device cuts its own record its own way; readers only add up what is there. | Reads what was kept. | Reads what was kept. |
| 5 | None hold such an entry. | Reads `"id":[last]` as an entry with a last use and no counts, as the old parser always did (tested: `an_entry_with_no_day_reads_the_same_on_the_old_version`). An old device that takes over such a record drops the entry at its next write. | No old device writes one. |
| 6 | Not stored. | Not stored. | Not stored. |
| 7 | `since` is rewritten as an ordinary day. | Reads an ordinary day. | No old device writes a `since` out of range. |

The 20,000-cell cut on one input: the order is total (class, day, entry's
place by id, and a day is in an entry once after fix 2), so two hardened
devices given the same record and uses keep the same cells. The old cut
was also the same everywhere, but took whole days.

## What is not fixed, and what it would take

**Days from the future are not removed just because the clock says so.**
The request was to drop, in `add`, every day later than now plus the
slack. That is unsafe: `add` only has the device's own clock (the apps
pass `max(wall clock, last write + 1)`), and a device cannot tell "this
record has days from the future" from "my clock is behind". A clock
reset to an old date (a flat battery, no network yet) would make two
years of real history look like the future and delete it at the next
use. Nothing in a record or in the own uses tells the two apart: I
looked for a test on `since`, on the newest last use and on the own
uses, and each fails for a clock that is behind by less than the
record's age.

What was done instead, which is safe under either mistake:

- such days are still not counted when read (unchanged);
- they are the first to go when the record is over 20,000 cells (fix 4),
  so they can no longer hold a place for ever;
- a last use from the future no longer blocks anything (fix 3).

What remains: under 20,000 cells, a day yet to come stays in the record
and counts once its date arrives. For a clock that was briefly ahead
those are real uses on a wrong date.

To finish it, `add` needs a time the vault vouches for, not the device's
own clock: for example the newest `updated_at` among the other devices'
records or in the vault's log. With `now` at or after that time, days
and last uses beyond the slack can be removed safely. That is a change
to `uses_entry` in `crates/vulti-ffi/src/lib.rs` (another module's file)
and to `add`'s signature, with no format change. The owner decides.

The same reasoning is why `since` is repaired only when it is exactly
unreadable (fix 7), and a readable `since` in the future is left alone.

## Issues in files this module does not own

- `crates/vulti-ffi/src/lib.rs`, `uses_entry` (about line 3681): when the
  device's own record does not parse, `prev` is `None`, and `add` starts
  a new record that overwrites the old one. After fix 1 this only
  happens for notes that are not JSON, not version 1 or without `u`. A
  version-2 record written by a later app would be replaced by an old
  app's fresh version-1 record. `uses_entry` should tell "no record"
  from "a record I cannot read" and write nothing in the second case.
- Same file, `usage_records`: two records with the same device id are
  both summed by `entry_usage`, while `uses_entry` continues from the
  first only. Harmless while ids are unique; worth an assertion.
- `crates/vulti-core/src/health.rs` and `crates/vulti-ffi/src/health.rs`:
  checked for issue 6. Both only look an id up in the summary (`get`),
  and the sort of the report is stable, so no result depended on the
  hash order. They compile unchanged against the ordered maps.
  `Summary` is not a uniffi type, so the bindings and their checksums
  do not change.

## The Blood checker

`tools/checker-false-refusal.blood` (a package of its own, so `blood
check` in `tools/` shows it) is the smallest program found for the false
`view_escapes` refusal: a function that gives its view parameter to the
closure of `std.slice.partition_point` and returns a `u64` cannot be
called with a named view. The file holds the exact message and the four
changes that each make it pass. `find` in `usage.blood` keeps its
hand-written binary search because of it.

## Results after hardening

Taken on a busy machine (load average about 100).

- `blood check`: `ok: check`. `blood lint`: `ok: 0 lint findings`.
- `blood test`, `--asan`, `--release`: 15 passed, 0 failed each.
- Vulti, `cargo test -p vulti-core -p vulti-ffi`: every suite ok;
  `usage::tests`: 15 passed.
- `VB_REQUIRE_BLOOD=1 cargo test -p vb-harness`: compat 3 passed,
  differential 1 passed (15 large and 5,000 random cases, 0 mismatches),
  seam 5 passed, vectors 5 passed (add 324, entry 162, summary 133 cases,
  0 mismatches; traps checked after every call).
- `VB_DIFF_CASES=50000`, seeds 1, 2 and 3: 0 mismatches, the reference
  never panicked.
- `tools/edges.py`: exit 0.
