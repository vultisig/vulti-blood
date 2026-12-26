# Three wipes more, and the copies that follow (decision 19)

2026-12-26, Linux x86-64, 4 cores, clang 18, built-in LLVM 20. An experiment; nothing ships and no cryptographer has reviewed it.

**What changed**

| | |
|---|---|
| `blood/item/item.blood`, `search_text` | the joined text is wiped, and has room for all of it from the start |
| `blood/merge/entry.blood`, `wipe_item` | an item's kind, title, folder and field names are wiped too |
| `blood/picture/conv.blood`, `decode` | its two rows of sums are wiped |
| `harness-sync/login_page_patch.py` | it left a doc comment of a function it had removed, and the copy did not parse |
| copies, by their own scripts | vault, sync (also newer totp and `quick_host`), actlog, passkey, quick |

No answer changes. New searches of memory show the first two: `harness-item/tests/wiped.rs` and `harness-merge/tests/wipe.c` fail on the ports as they were and pass now. The third lies on the stack and cannot be shown.

**Runs.** Each harness whole, 0 mismatches in every row. For 0.0.23, upstream's own binary.

| Port | Tests | Comparisons, 0.0.22 | 0.0.23 | Library, 0.0.22 | 0.0.23 |
|---|---:|---:|---:|---|---|
| vault | 15 | 3,082,831 | 3,082,831 | `2dae8a57464668dd` | `39aea11f94df4b1a` |
| sync | 12 | 3,153,048 | 3,153,050 | `25e38f9992509308` | `3378b00e612beb8d` |
| passkey | 10 | 1,431,315 | 1,431,315 | `1b63c9450894f418` | `3521baa5a8fe0400` |
| actlog | 16 | 2,476,151 | 2,476,151 | `1becc94a7e9b5d41` | `ed33e02d6d0b8d26` |
| quick | 13 | 11,659,183 | 11,659,183 | `469d6eb715ddb942` | `bf8a64e49307d164` |

These five on the built-in back end only. `sync`'s count is not the same from run to run, with one seed: its test takes fresh random bytes, which decide ties. The old library does so too.

| Port | Cases asked for, two seeds | Tests | Library, 0.0.22: clang, built-in | 0.0.23: clang, built-in |
|---|---:|---:|---|---|
| item | 300,000 | 9 | `387fe91f01334551`, `b481ebd98bbe7d53` | `fb174902d14b9f7d`, `22326ec891bf51a1` |
| merge | 100,000 | 18 | `ad63d517a1ad4699`, `995fadfb293f0f7a` | `955d035b98be8e72`, `e0cad543f27151c0` |
| picture | 20,000 | 27, 4 ignored | `8ff6970e28e44199`, `581cd618a0852959` | `f499af99a7800fe2`, `ee4379f1343bccc0` |

A first set of "0.0.23" runs of these three had used 0.0.22, by a fault in my script; the equal checksums gave it away. They were thrown away and are not above. On 0.0.22 `merge`'s memory test was run
again after its last change with seed 1 at its default size only.

**Not run:** broken copies of these ports, speed, arm64.

**Known, and not in this change**

- **Short secret texts (up to 23 bytes) can stay in freed memory** when a copy of an entry is moved: Blood keeps such a text in the copy itself. Found by the Mac session with a password; `merge`'s test finds it with the names of an
  item's fields, and names it as a known exception. Mended since: short-texts.md.
- `merge`: `maps` copies those names to compare two items and does not wipe the copies. Mended with them.
- `picture_key` has the same wipe as `picture` now. Its harness whole, seed 1, both back ends, 62 tests, 5 ignored, 0 mismatches. Libraries, clang then built-in: 0.0.22 `32998266c1a01285`, `04f8bd4ff42243b2`; 0.0.23 `e4d4dd90fb7f4393`, `12b881a60a3464b2`.
  A second seed was stopped, not run to its end: one run takes about two hours. Its speed was not measured.
- **`device` followed later the same day.** Its harness compared with Vulti 11be3688, before the host rules of 3f6bfc16; that made 229 of 5,000 cases differ. It compares with 3f6bfc16 now, its vectors are made anew by that Rust
  (137 of 532 changed, all `quick_view`), and the copies of `entry` and `quick` are up to date, the wipe with them. 100,000 cases for each of two seeds, both back ends, both versions, 7 tests: 0 mismatches. Libraries, clang then
  built-in: 0.0.22 `8e9b106e7559e35b`, `e01d125a09a6e2bd`; 0.0.23 `8a34e039211f417a`, `e06a7546c8dbdf65`. It had no broken copies; 12 are new, all caught (0.0.22, clang). Short item titles, and its speed: short-texts.md.
- **Was the Mac library exposed to `device`'s old host rules? By reading, no.** It holds `blood/device` with its own `quick.blood`, but those rules are asked only for a login's alternate sites, and `mac/blood-ffi/pairing_calls.blood`
  (`entry_of`) gives it none. The other host rules in that library are those of `sites`, `vault` and `passkey`.
