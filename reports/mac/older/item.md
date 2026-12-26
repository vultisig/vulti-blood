# item at 3f6bfc16

2026-12-26, Linux x86-64, Blood 0.0.22. An experiment; nothing ships.

**Nothing differs.** Read line by line, `778e8406` to `3f6bfc16`: the 20 lines are all in `search_text` (Rust `e375d67`). It borrows its parts where it copied them, in the same order, and wipes the joined text. item.rs uses nothing
else of the core whose behaviour could have changed (its other mentions are in comments).

**Changed.** Nothing but the pin. `blood/item` and `vectors/item.jsonl` are as they were; the harness's test makes the 1,373 cases again from the new reference and compares them.

| Run | Result |
|---|---|
| `blood check`, `blood test` | ok, 19 of 19 |
| all harness tests, both back ends (every Unicode character, the memory searches) | pass |
| differential, 5,000 (seed 1) and 300,000 cases (seeds 1, 20261226), clang `9968b1e1acbbabe9` | 0 mismatches |
| the same, Blood's own back end `871df97d4c9cb0b4` | 0 mismatches |

**Not run.** The broken copies: `broken.txt` is there and the port did not change. **OWNER:** nothing.

## Run again by the lead

Seed 81, both back ends, on libraries built from a clean checkout of main at 861bf4ff, judged by each program's exit code: every test program of the harness passes. (A first rerun with seed 79 was
read from output that was cut short, and is no evidence.)
## Wipes, added later

Lines are the Rust's `item.rs` at 3f6bfc16. Read line by line, one is missing, in a file that is copied into frozen packages, so nothing was changed.

| The Rust wipes | In the port | |
|---|---|---|
| 78 what is read of an item that is refused, and a value a repeated key replaces | `Item.from_json`, `Fields.settle` | there |
| 103, 115 every text of an item, keys too, when it is dropped | `Item` is linear: `Item.wipe`, called in every function of the seam | there |
| the same: a field another value replaces, or that is removed (`with_photos`) | `Fields.put`, `Fields.remove` | there |
| 255 a card number's digits | `card_name`, `network`: only the first and last four are taken | there |
| **572 the text `search_text` joins, before it is lower-cased** | `Item.search_text`: `parts` grows and is freed as it is | **missing** |
| 633 a Wi-Fi code's key and value as they are read | the key is a view; `value` | there |
| 638 to 653 its name, password and type | `Code.wipe`, also when it is refused | there |

**Missing: `blood/item/item.blood`, `search_text`.** What stays is the title, the kind's name and the fields that are not secret; card numbers and keys are never in it. `harness-quick/sync-copies.sh` copies the file into blood/quick, which is frozen. The change would be: room for all parts at once, then a wipe.

Texts handed out (a title, the search text) are the caller's to wipe in the Rust. The seam, which is that caller here, frees them as they are.

Run: `wiped.rs` and `escaped.rs`, both back ends, pass. They do not look for a title.
