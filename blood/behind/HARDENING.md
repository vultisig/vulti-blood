# behind: hardening

What decides "Pixel hasn't synced in a month. Still have it?" (SPEC.md 6.36).
A wrong answer nags about a healthy device or hides a lost one.

Reference: Vulti branch `harden-behind`, eabe8e011b5953bd74496f5d89c9617f8c4a6a88.
The tests named are in `crates/vulti-ffi/src/behind.rs` there.

| # | What was wrong | Input that showed it | Rule now | Commit | Test | Old versions |
|---|---|---|---|---|---|---|
| 1 | A record written while a clock was ahead counted as just seen until that date and 30 days more, and no later record could replace it | device 2 synced "in ten years", the vault's newest change 40 days old: never asked about | A time more than a day ahead of the reader's clock, or more than a day before the change the record itself names, is not believed; the watermark stands in, else 0 (not known). If two or more records are ahead and none is from the last 30 days, the reader's own clock is behind and all are believed. The next record written goes 1 s past the one it replaces and keeps its real time in its notes: `{"w":…,"s":…}` | f6bf46015d0c231734d89884448cf1219d62be6c | `a_clock_once_set_ahead_…`, `a_record_with_its_own_time_…`, `a_clock_a_little_ahead_…`, `a_device_whose_own_clock_is_behind_…`, `the_decoy_shows_the_same_times_…` | see below |
| 2 | A device that joined and never synced has no record and was never asked about | roster 1, 3; one record, of 1 | The core names it (`unrecorded_devices`); a record dated when an app notices starts its 30 days. **The apps do not call it yet** | 3cbbc3b271c91394f8b91178639f2d28f1190a70 | `a_device_lost_before_its_first_sync_…` | the record is an ordinary one |
| 3 | A deletion was not a change, and deleting the newest entry took the watermark back | entries at 100 and 200, the second deleted at 300: watermark 100, `missing` 0 | A deletion counts at the time it was made, in `changes` and the watermark; bookkeeping records' do not | deb0c385e7fdcb21b881d8046cfb618413c943c4 | `a_deletion_is_a_change_…`, `a_login_folded_into_another_…` | an old device's watermark leaves deletions out, so it can show as missing some until it is updated; no app shows `missing` |
| 4 | A damaged watermark read as the last sync, so the device showed as up to date | notes `{"w":` at 300, changes at 100 and 200: `missing` 0 | Every change counts, and `DeviceBehind.unknown` is true. Too many costs a sync; too few hides that one is needed. No notes at all is a record from before watermarks: its last sync stands in, as the spec says. A watermark over a day ahead that is newer than every change is damaged too | b78b41645c182d96a8e514a84d40456f6f6a0e65, f6bf460 | `a_damaged_watermark_…`, `a_watermark_the_vault_never_had_…` | a new record field with a default |
| 5 | Nothing but the apps' rosters kept a co-signer or a key out | record and roster of ids 0 to 255: all asked about | Only 1 to 3, the owner's devices. A co-signer never holds the vault or syncs (6.35); both apps keep it beside the roster, not in it | e2876407708c059187e535a04b3fbbf12c8141da | `a_co_signer_or_a_key_…` | same answer for every real roster |
| 6 | The list came in the order of its input; two records of one device made two lines | records of 3 then 2: 3 first | Sorted by id, each device once, its newest record | af6bbaf636292fb85d009549c06e8bc6b3f3601b, b78b416, eabe8e0 | `every_app_gets_the_same_list_…`, `two_records_of_one_device_…` | order only |
| 7 | Nine comments in the apps cited SPEC.md 6.37 | | 6.36 | 3764974ecb841b0cb8bb7813f9e3e13f2001deff | | |
| 8 | The cap of `missing` at 4,294,967,295 was untested | | `capped`, a function of a count | 03e64b50dcf3d0a778e84c3fcec5e92db526aada | `the_count_stays_at_its_most` (new test, no behaviour changed) | |
| 9 | Found here: a sync time near the end of u64 made the apps' own `+ 300` overflow (Swift stops the app) | `updated_at` u64::MAX | No time is reported past the year 9999 | f6bf460 | `a_record_with_its_own_time_…` | |
| 10 | Found here: a clock that started again at 1970 made a healthy device look unseen for decades | synced at 60 s, watermark last week | The watermark stands in (rule 1) | f6bf460 | `a_clock_a_little_ahead_…` | |

## Issue 1: what each version computes from the same records

Both store and merge the same bytes: the newest `updated_at` still wins, and
no rule of the merge changed. Device 2's clock was ten years ahead once.

| Record of device 2 | Old version | New version |
|---|---|---|
| the wrong one | just seen, for ten years and 30 days | seen at its watermark |
| after a new version wrote again: `updated_at` + 1, notes `{"w":…,"s":now}` | the same as before; `w` reads as it did | seen at `s` |
| after an old version wrote again: `updated_at` + 1, no `s` | the same | seen at its watermark, which moved |

The recovery is in `seal_entry` (vulti-ffi `lib.rs`), which knows the record
the last reconcile read. It cannot be done in `device_entry`: the apps never
learn the stored `updated_at` once the reported one is repaired. The decoy's
`mirror` statement does the same, or the decoy would show another time than
the real vault.

## What is left, and what would finish it

- **The apps must call `unrecorded_devices`** and write each device named a
  record, and should also write one when Add or Replace device ends: a
  replacement takes over the old device's id, and until its first sync it
  shows the old one's last sync. Existing vaults' silent devices are dated
  when noticed. A joining time in the roster would be exact: a format change.
- **An old version** with a stuck record goes on hiding that device until it
  is updated. Nothing a new version could write would fix it there, because
  the merge keeps the later `updated_at`.
- **An old version writing over a stuck record** in a vault with no change
  for 30 days is asked about although it syncs: only its watermark is known.
  Updating it ends that.
- **Watermarks are times.** An entry dated ahead by a wrong clock makes the
  vault's watermark later than changes made after it, so a device can lack
  one and show as missing nothing. A summary of the versions held (a hash or
  a count per device) in the record would be exact: a format change.
- **A reader whose own clock is ahead** sees everyone as unseen, and one
  back from a year in a drawer asks about devices replaced or synced since,
  until it syncs. With one other record ahead (a vault of two devices), a
  reader whose clock is behind takes the record's clock for the wrong one:
  it then goes by the watermark. All need a time from outside the vault.
- **A record at the last second of u64** cannot be written over. Its time
  is not believed, so the device goes by its watermark.
