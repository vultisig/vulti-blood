# Items, IDs and Wi-Fi codes from a photo, the gallery

Step 2 of `../first-pass.md`, 14 calls, against vulti-ffi at `3f6bfc16`. `mac/blood-ffi/items.blood` over `blood/item`, `blood/idscan` and
`blood/picture_gallery`, none of them changed. **Nothing differs.** An experiment: nothing ships, no cryptographer has reviewed it, no Swift was compiled.

Two seeds, scale 1; the counts of seed 1. Blood's own back end and clang gave the same table (sha256 of the libraries `4294f9c9…` and `cbdcd221…`).

| Call | Cases | of them "none" | Wrong | Traps |
|---|---|---|---|---|
| `item_title`, `item_photo_label`, `item_search_text`, `item_photos`, `item_with_photos` | 21,323 each | | 0 | 0 |
| `wifi_qr` | 21,323 | 18,807 | 0 | 0 |
| `wifi_from_qr` | 24,593 | 15,492 | 0 | 0 |
| `id_from_text` | 27,377 | 19,830 | 0 | 0 |
| `id_from_barcode` | 22,177 | 8,768 | 0 | 0 |
| `id_from_printed_text` | 22,170 | 11,594 | 0 | 0 |
| `emergency_gallery_picture` | 1,653 | | 0 | 0 |
| `emergency_gallery_style` | 203 | | 0 | 0 |
| `item_kinds`, `emergency_gallery_count` | 1 each: no arguments | | 0 | 0 |

- **In all** 452,195 cases a library, 112,287 damaged arguments, none trapped. Deepest stack 22 KiB of 512; the task pool's own threads were not measured.
- **Broken copies:** 20 of 20 caught, at least one a call (`mac/blood-ffi/broken/items.txt`).
- **Every branch:** a scratch copy of `item.rs` and `idscan.rs` with a counter in each block was run over seed 1's cases. 244 of 250 blocks were reached. The other
  six are reading JSON, `Debug`, `kinds()`, and `from_mrz_lines`, which the case program itself calls. Blocks are counted, not the parts of one condition.
- **Pictures:** all 48 at three sizes, two at 2048 x 1536, one at 4096 x 4096, the rest under 100 a side, with sides and indexes past the limits.
- **Malformed input:** broken and cut zones, barcodes, codes; letters past ASCII; codes given to the wrong reader; texts of 100,000 pieces.

## How it differs in shape

- **`id_from_text` takes the time.** Swift passes `UInt64(max(0, Date().timeIntervalSince1970))`. In the test the C library's `clock_gettime` is replaced, so the Rust reads the same
  time; the program checks that it did. Clocks before 1970, in 2199 and past it are among the cases. So nothing about the day is left unchecked but Swift's own line.
- `ItemField` is `FormField` here: that name is taken in `2-entry.toml`.
- An item's fields come in the order of their names; vulti-ffi gives a dictionary.
- The picture's room is asked for before it is drawn. Swift should give `4 * w * h` bytes at once: the doubling buffer asks up to 10 times, cheaply.
- The library now needs the C library's `sin`, `cos`, `pow`, `exp` (`-lm` on Linux), and `.Scheduler`: a picture is drawn on Blood's task pool.

## OWNER

By reading, in the Rust; ported as they are or not reachable from here.

1. **Scanned text is not wiped.** `wifi_from_qr(text)`, `id_from_text(lines)`, `id_from_barcode(text)` and `id_from_printed_text(front, back)` drop their plain `String`s, which hold a Wi-Fi
   password or an ID. `idscan.rs` says "the caller wipes the lines it gave"; lib.rs does not. Blood wipes its copies.
2. **A birth date is compared with today in UTC.** East of Greenwich, a child born today is read as born 100 years ago until UTC's midnight. Small, and the user sees the form.

## Not checked

- Pictures on a Mac: its C library may round otherwise, for the Rust and for Blood alike. Speed, memory, and what the pool's threads do in an app extension.
- What is left in memory after a call; constant time.

## In the merged library

Run again by `mac/differential/run.sh 1 items files entries` after the three groups were put together (56 functions, sha256 `3719d6c3…` own, `a9ac9800…`
clang): 226,116 and 226,077 cases for seeds 1 and 2, 0 wrong, 0 traps on both. 62 of 62 broken copies caught over the three groups. The table above is the run
before; the part's place among the others gives it other random cases.
