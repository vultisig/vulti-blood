# health at 3f6bfc16

Old pin `d623a180`. Reference: vultisig/vulti `3f6bfc16`. Every changed code line of `health.rs` (47) and `usage.rs` (82) was read.

## What differed

| What | Rust commit | Input that shows it | Rust now | The old port |
|---|---|---|---|---|
| `change_password_url`: a last number past 32 bits is a number (`sites.rs` `ipv4_number`) | `1de676f`, `c8f256b` | `a.0xfffffffff` | none | `https://a.0xfffffffff/` |
| The weak line's time is rounded first, then given its unit (`genpass.rs` `human_duration`; not in `health.rs`, so not among the 47) | `7f55431` | a guess of 59.6 seconds | "1 minute" | "60 seconds" |
| A use record is read tolerantly: damage drops one count, one last use or `since`, not the record | `a5e32f9` | `"a":[now,19990,1.5,19993,4]` | 4 uses | record dropped |
| Numbers past 32 bits are left out, not cut | `a5e32f9` | `"since":4294967301` | no day (`NO_DAY`) | day 5 |
| A last use over an hour ahead of now is none | `3c1d278` | last use now + 3,601 s | 0 | counted |
| A time past the last day is the last day | `a5e32f9` | now = 2^32 days | day 2^32 - 1 | day 0 |

A day listed twice (`ce5aa57`) and the order of the summary (`f0535dd`) cannot show in a health report: the counts are summed, saturating, either way, and the port looks
entries up by id. The other changes in `usage.rs` are in `add` and `entry_usage`, which health does not call. `vault.rs`, `item.rs`, `blob.rs` and `passkey.rs` changed how
an entry is read, but by reading not what is accepted; the odd-entry cases agree.

## Mismatches of the old port, new cases

Vectors 114 of 1,057: `analyze` 4, `analyze_with_usage` 87, `change_password_url` 23. Differential, default size, seed 1: `analyze` 71 of 9,671,
`analyze_with_usage` 1,954 of 4,660, `change_password_url` 299 of 2,639. No traps.

## Changed

- `blood/health/genpass.blood`, `health.blood`: the two patches of `mac/blood-ffi/offers`, as they are, and a comment. `usage.blood`: from `blood/usage`.
- Tests: `helpers_tests.blood` (three behaviours), `health_tests.blood`. `HARDENING.md`: the pin, two items that are done.
- `harness/health`: `gen.rs` (`changed_case`, in the differential too), `reference/mod.rs` (`exp2` is `pub`), `broken.txt` (15 more), `Cargo.toml` (comment).
- `vectors/health.jsonl`: 802 to 1,057. Of the old 802, 17 changed, only the answer and only `analyze_with_usage`: use records that are damaged or have a last use from
  the future. The records of the 17 were looked at; the cause was not separated case by case.

## Runs

| | |
|---|---|
| `blood check`, `blood test` | clean; 30 of 30 |
| Harness tests, both back ends | 9 of 9 in 7 programs, each back end |
| Differential, seeds 1 and 7741, both back ends, default | about 24,000 cases a run, 0 mismatches |
| The same, 6,000 vaults and 25,000 cases | about 93,000 cases a run, 0 mismatches |
| Clang only, seed 1, 60,000 cases (with an earlier form of the time generator) | 198,004 cases, 0 mismatches |
| Broken copies | 35 of 35. The last run of all 35 caught 33; two were then mended and run alone: a new one that changed nothing, and `common-word-in-the-shape`, which had been caught by luck and now has 3 vectors |
| `vbgen check`, `sync-sjson.sh --check` | the same 7 functions; clean |

Libraries, sha256: clang `68e23a5395c62e91…`, Blood's own `0af533c7a27012bc…`; the old port `ddeea81c7d7365f1…`.

## Not checked

- Only times under seven hours reach the weak line, so days, months and years of `human_duration` are met by the unit tests alone.
- macOS and arm64. Speed was not measured.

OWNER: nothing.

## Run again by the lead

Seed 78, on both back ends, every test of the harness: 0 mismatches, 0 traps.
The first run of `escaped` on clang failed to start its helper program: both back ends ran at once and build it at one place. Alone it passes, three of three.

## Wipes

Every wipe in `health.rs`, read from top to bottom. **The port lacks none; nothing changed.**

| Rust line | What | The port, `health.blood` |
|---|---|---|
| 113, 204, 480, 493 | `Word`: a piece of the password, forwards and backwards | `vulti_style` 113; `words` 569. As numbers, both in one array |
| 403, 427-429 | the password in small letters, for the login's own words | `own_words` 373, 374: the password as written too |
| 429, 453 | the same, to be scored | `estimate_bits` 529 |
| 454 | the password as written, to be scored | 528 |
| 461 | its keys on the keyboards | 530 |
| 577 | the SHA-1 in hex | `breach_count` 645. `prefix_of` makes no hex |
| 578 | the SHA-1's bytes | 588, 600 |

The functions end in one place each once a secret is made, so there is no error path that leaves one. Run again on both back ends: `wipe` 2 of 2, `escaped` 1 of 1.
