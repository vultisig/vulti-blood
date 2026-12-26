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

Seed 79, on both back ends, every test of the harness: 0 mismatches, 0 traps.
