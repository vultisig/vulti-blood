# The list model: what this is a port of

vulti-core's `list_model.rs` at `3f6bfc16`, asked as vulti-ffi's `EntryIndex`
is: one export for each of its questions and for each of its functions without an
index. `harness/list_model` compares the two directly.

It was first a port of the apps' own Kotlin and Swift, held to a rule written
here because the two parted. The core has the rule now; on what the apps part
from it is in `reports/alignment/list.md`, counted by `harness/list-rust`. The
examples and counts that stood here are in git, before this file's last change.
`vectors/list_model.before.bin` belongs to that time and no program reads it.

## Another shape than the Rust's

- **No index.** The list's rows come with each question and are sorted for it.
  The core answers a search from the one before it; the answer is the same.
- **Every sort is by title, username, id and place.** The Rust sorts by Name once
  and keeps to it with stable sorts.
- `Pick` is the row numbers themselves (`pick`), given back as `only`.

## Not in the port: what `Rows::of` reads of an entry

The caller gives the rows (`seam/list_model.h`, ROW), by the core's
`sites::site_of_login`, `Item::display_title`, `Item::search_text`, `item::kind`
and `passkey::folds`. Whether an item's title is only the word for its kind
(`word`) is the caller's to say too.

## Beside the core's list

`used` (`used.blood`): the record of what was opened, which the apps keep
themselves. The core has no part in it. It is a port of `noting`, `mergeRecent`
and `byRecent`, checked against `harness/list_model/src/rule.rs`.
