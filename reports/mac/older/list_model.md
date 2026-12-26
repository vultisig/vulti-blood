# list_model at 3f6bfc16
The reference is now the core's `list_model.rs` (it came with `c8744a31`), called directly. Before, the port was held to a rule written from the apps' Kotlin and Swift. **One export for each call of `EntryIndex` and each free function, stateless,** is done.

## What differed
The old port against the core, on what its five exports could say (27,419 and 27,488 questions, seed 3):

| texts | view | site | files | text |
|---|---|---|---|---|
| usual | 3 of 17,431 | 0 of 2,440 | 0 of 5,054 | 0 of 2,494 |
| nasty (`harness-list-rust`'s) | 52 of 17,404 | 0 of 2,545 | 0 of 5,010 | 6 of 2,529 |

| point | input | old port | Rust |
|---|---|---|---|
| a title's letter | `\nbank` | # | B |
| a 2FA address | ends in a line break, or ς for σ | another address | the same |
| a folder's name | U+200B alone | dropped | kept |
| a file with no type | `README` | "FILE" | empty |

Not in the old port at all: segments, a passkey shown with its login, counts and what is held for each kind, how many go each 2FA way, the app's words for untitled items, folders in order, inside and named, a vault with one id twice, row numbers of `pick`.

## Changed
- `blood/list_model`: `list_model.blood`, `file_tree.blood`, `seam.blood` and tests rewritten; `text.blood` in part; `sites.blood` (what is a host) and `used.blood` new.
- **All exports changed together**, with the header and the schema (`vbgen check`: the same 18 functions). 17 are the core's: `view factors site pick passkeys folders files_in count_in files_found moved folders_in_order folders_inside folder_moved folder_named file_type file_size title_letter`. `files` and `text` are gone. `used` stays: the record of what was opened, which the apps keep and the core has no part in. **Callers of the old five must follow.**
- The list goes in as the Rust's own `Rows`, and a login's notes no longer do. The caller works out of the core: `site_of_login`, item titles and search text, `passkey::folds`, and whether a title is only the kind's word. **That step, `Rows::of`, is not in the port.** `EntryIndex.count` is the rows given.

## Vectors
New format (`VBLM2`): 77 lists, 2,821 cases (720 before). None is comparable one to one, since every question changed.

## Runs
| | |
|---|---|
| `blood check`, `blood test` | ok; 32 passed |
| harness tests | 9 passed, none ignored |
| differential, seeds 11 and 12, `VB_DIFF_CASES=100000` | clang 4,220,893 and 4,220,492; built-in the same: **0 mismatches, 0 traps** |
| of those, every character of Unicode | 3,505,608 a run |
| damaged frames | 16,800 refused, 8,892 answered, 0 traps |
| broken copies | 35 of 35 caught |
| schema, through generated Kotlin on Java 17 | 2,821 cases of 18 functions right, with the patch below |

clang `ceabb3d3…6c77dd`, built-in `937b96b5…04be68` (sha256, first and last digits). Broken copies ran without the character and size tests. One index answers all questions of a vault in the reference, as in an app, so its search from the one before is compared too.

## The apps' runners
- Removed tests, by name: `blood_matches_the_rule_on_random_cases`, `blood_matches_the_rule_on_five_thousand_entries`, `vectors`, `labels_with_a_sigma_are_the_cores`,
  `the_examples_in_differences_md` (held to the old rule: the core itself is the reference in their successors); `blood_answers_as_the_apps_where_they_agree`,
  `every_character_as_the_apps_where_they_agree`, `folders_alike_but_for_case_as_the_apps_where_they_agree`, `apps_depart_from_the_rule_only_as_documented`,
  `what_changed_since_the_first_rule` (compared with the apps or the first rule: nothing does that now but `harness-list-rust`, which needs a Mac).
- Removed too: the programs `agree` and `differences` that held the port to the apps or to the old rule. The core differs from them on purpose, as `reports/alignment/list.md` has it. `vectors/list_model.before.bin` is left; nothing reads it.
- `harness-list-rust` still compares the apps with the core. It compiles; `threeway`, `big`, `letters` were **not run**: they need the Swift runner, so a Mac.
- `used` is compared with `rule.rs`, not with the apps.

## For the coordinator: files I may not touch
- `bindgen/tests/cases.py` reads the old vector format, so **`build-apple.sh` and `build-desktop.sh` fail their vector check until it was patched**, as they do for `password_import`'s new function. Patch, tried on a copy: applied to `bindgen` in the commit after this port.
- `scripts/loc.sh` says both modules port no Rust; `mac/tools/coverage.tsv` names old exports.

- **`blood/ui_proto` uses the old port** and takes its modules from `HEAD` by default. `Entry`, `ANY`, `visible`, `username_groups` and `recent_first` are gone, by name;
  it could not be compiled here (its packages would be a download). Until it follows: `VB_REV=921d90db blood/ui_proto/modules.sh`.

## Run again by the lead
Seed 77, which the port's author did not use: 3,741,789 cases on each back end, 0 mismatches, 0 traps, 9 of 9 tests.

- **What `ui_proto` must change:** `Entry` is `Row` (its `item` and `file` are `Item` and `File`; `root` is `site_of_login(host)`; no notes of a login), `visible` is the core's `view`
  with its sections and username groups in one answer, `ANY` is no second-factor choice, `recent_first` is part of the view's order. By names and reading, not compiled.
- **`Rows::of` is not in this package on purpose:** it reads an item's title and search text, `passkey::folds` and the Public Suffix List, which are other packages (`blood/item`,
  `blood/passkey`, `blood/sites`, `blood/psl`). It is to be written where they meet, in the Mac library with `EntryIndex`, and compared there with vulti-ffi's.

## Not checked
Speed (the frame is read and sorted at every question; `baseline` compiles, not run), a Mac, Swift.

## OWNER
- A folder may be named with an invisible character alone (U+200B): `folder_path` trims by `str::trim`, titles and searches by `sites::trim`.
