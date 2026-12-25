# The JSON reader and text that is not UTF-8 (`blood/sjson` and its copies)

EXPERIMENT. Nothing here ships and nothing is production ready.

## State (2026-12-25, cloud session, Linux x86-64)

**Done**

- `blood/sjson`, the source, now does what `serde_json::from_slice` does with a
  text it only passes over: not looked at for UTF-8. (The fault: passkey case
  85670, `quick.md` "What differed".)
- It also has `Doc.parse_text`, which is `from_str`: any byte that is no UTF-8,
  passed over or not, and the document is refused. **This half matters as
  much:** most modules' Rust reads text, and simply sweeping the fix through
  the copies would have made five of them read what their Rust refuses.
- Eleven copies resynced, every `--check` I may touch is clean, and every harness
  that can run here was rerun with 0 mismatches.

**To resync by their owners** (not touched; `--check` fails until then)

| Copy | What its script needs |
|---|---|
| `blood/passkey` | drop the `patch ... sjson-passed-over.patch` line (and the file) from `harness-passkey/sync-copies.sh`: the source has it, so `patch` now stops with "previously applied". Then run it |
| `blood/shares` | the same, in `harness-shares/sync-copies.sh` |
| `blood/actlog` | run `harness-actlog/sync-copies.sh`; until then it still has the fault |

Passkey and shares already behave as the source now does.
`Entry.parse` in `entry.blood` still reads bytes, so nothing else changes for them.
Each owner should look once at whether the Rust they port has `from_slice` or
`from_str` at each place, and use `parse_text` for the second.

**Not checked:** the agent against its Kotlin original (`harness-helpers`'s
`agent` and `harness-agent-blood` need the JVM program and a Vulti commit that
is not on GitHub); `blood/sync` has no harness and was only type-checked; the
memory-wipe tests (`escaped.rs`, `wipe.rs`) are macOS only and ran 0 tests.

## Who reads bytes and who reads text

| Package | Its Rust (or other original) | Reads with | Changed answers? |
|---|---|---|---|
| `device` | `from_slice::<Entry>` | `parse` | yes, now as Rust |
| `share` | `from_slice::<UnsyncedPlain>` in `UnsyncedNote::open` | `parse` | yes, now as Rust |
| `quick` | `from_slice` | `parse` | no: it had the fix as a patch |
| `sync` | `vault.rs` reads entries with `from_slice` | `parse` | yes, by the source alone (no harness) |
| `merge` | its reference: UTF-8, then `from_str` | `Entry.parse` after a UTF-8 check in its seam | no |
| `health`, `csv`, `item`, `totp` | the same | `parse_text` | no |
| `code_import` | an export is text already; everything in it is used (`is_value`) | `parse` | no |
| `helpers/agent`, messages | everything is used (`is_value`, `is_message`) | `parse` | no |
| `helpers/agent`, `saves.json` and `grants.json` | Kotlin's `Files.readString`, which throws on such bytes | `parse_text` | no |

`merge` has the check in `seam.blood`, not in `entry.blood`, because
`entry.blood` is copied into packages whose Rust reads bytes.

## The tests fail before the fix

Before: the old reader behind the new seam function. "Swept": the fixed reader
with the UTF-8 checks taken out, which is what copying it everywhere without
`parse_text` would have been.

| Test | Old reader | Swept | Fixed |
|---|---|---|---|
| `harness-sjson` `texts_that_are_not_utf8_agree`, 500,000 documents, three ways each | fails | fails | 0 differ |
| `harness-sjson` `the_modules_that_read_text_refuse_what_is_not_utf8` (merge, item, totp) | 0 differ | fails: `Entry` 4,161 of 10,000 | 0 differ |
| `harness-device` `entries_that_are_not_utf8` | 26,038 of 40,000 differ | not run | 0 differ |
| `harness-share` `notes_that_are_not_utf8` | 3,202 of 5,000 differ | not run | 0 differ |
| `harness-csv`, `harness-health` `entries_that_are_not_utf8` | 0 differ | both fail | 0 differ |
| Blood test in `helpers/agent` | not run | fails | passes |

The documents come from `vb_kit::ill_formed`: eleven ill-formed byte strings,
some among escapes and halves of a pair, in an unknown member (its value or a
name inside it) or in any text there is, and three that are no text for any
reader.

## Counts after the fix

`harness-sjson`, 5 fuzz tests, 0 differ in all:

| Test | Documents | As a value | As a struct from bytes | As a struct from text |
|---|---|---|---|---|
| `the_reader_agrees_with_serde_json` | 1,000,000 | 688,213 read | 130,872 read | 130,826 read |
| `texts_that_are_not_utf8_agree` | 500,000 | 258,610 read | 56,878 read | 39,392 read |
| `every_truncation_agrees` | 75,567 cuts of 200 | 1,277 read | compared | compared |

`the_modules_structs_agree` (merge, item, totp): 316,286 documents;
`the_modules_that_read_text_refuse_what_is_not_utf8`: 79,256 documents. The
reference of the "from bytes" columns is now `from_slice`, as `seam/sjson.h`
always said; it had been `from_str`, which is why this was not seen.

| Harness | Random cases | Vectors | Ill-formed documents | Mismatches |
|---|---|---|---|---|
| `merge` | 5,000, and 40,000 triples of its merge laws | 1,000 | (in harness-sjson) | 0 |
| `item` | 5,000, and every character | 1,373 | (in harness-sjson) | 0 |
| `health` | 19,004 calls on 3,000 vaults | 802 | 20,000 | 0 |
| `csv` | 10,000, 5,000 damaged, 2,000 round trips | 1,520 | 40,000 | 0 |
| `totp` | 5,000 | 2,068 | (in harness-sjson) | 0 |
| `code_import` | 5,000 | 1,370 | none: see the table above | 0 |
| `device` | 5,000 | 532 | 40,000 | 0 |
| `share` | 5,000 | 432 | 5,000 | 0 |
| `quick` | 11,659,183 comparisons | fixture | (in its own tests) | 0 |

The same binaries were run before the change too: every test that passed then
passes now, and the only new lines are the new tests.

Blood tests, all passing: sjson 10 (2 new), merge 23, item 19, totp 35,
health 26, csv 18, code_import 22, helpers/agent 44 (1 new), device 5, share 4,
quick 9. `sync`: `blood check`.

## Running these on Linux

- `target/blood/libvb_*.dylib` must also be there as `.so`: the harness kit
  looks for that off macOS, and without `VB_REQUIRE_BLOOD=1` a test that finds
  no library passes by skipping.
- `device` and `share` link `libvulti_crypto` through a macOS stub. They were
  built from a scratch copy of the package with a `linux: Link` beside the
  `macos:` one; the packages here were not changed.
- `harness-agent-blood` (7d46538) and `harness-agent-tools` (5438597) pin Vulti
  commits that are not on GitHub, which stops cargo for the whole workspace.
  They were excluded locally, not in the commit.

## For the owner

1. The Rust reads a stored entry or note with such a text in a member it does
   not know, and drops it when it next writes. Not a fault as far as seen; the
   port now does the same.
2. `code_import`'s seam reads its entries more strictly than its reference's
   `from_slice` (it refuses half a surrogate pair or such bytes even in a member
   that is passed over). The source calls that input trusted and not part of the
   port, so it was left.
