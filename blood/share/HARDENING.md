# Hardening of `share`

Fixed first in the Rust, on Vulti's branch `harden-small3` (from 336499a, last
commit `11be36880d641294fcc551c5f0a9710c4d901ddf`, which `harness/share` is
pinned to). Each test failed before its commit.

| # | What was wrong | Showed it | Rule now | Commit | Test |
|---|---|---|---|---|---|
| 1 | `{:?}` of an `UnsyncedNote` printed the site, the username and the device, which are sealed because a locked device must not show them | `format!("{n:?}")` | Kind and time only | 281bf05 | `tests/share.rs`, `a_printed_note_does_not_show_whose_login_it_is` |
| 2 | A note's text stayed in freed memory after sealing and opening, of a locked device too | any note | The JSON is made in a buffer that never moves, and wiped; so is what was read | 11be368 | `tests/small_wipe.rs`, `a_saved_changes_note_is_not_left_behind` |

Compatible: no format and no answer changed. Against the unhardened 336499a, the
432 vectors and 5,000 random cases have 0 differences.

Left in Rust: when a note's text has an escape (a quote, a backslash, a control
character), serde_json reads it through a buffer of its own that cannot be
wiped. Blood's reader (`sjson.blood`) has no such buffer: 0 copies, escapes and
refused notes included.

For the owner (reports/phase-6/seam.md): notes and share packages are sealed
under one label.

The caller wipes packages, notes and `out`.
