# idscan, hardened

The Rust is fixed on Vulti's branch `harden-idscan` (from 336499a, last
commit `76ab7eabb42cf56411ba63b2a9ec10b9e59d7842`, which `harness/idscan` is
pinned to); the Blood here does the same. Each issue's tests were seen
failing on the code before its fix (8 is speed only, checked by its answers).

A scan only fills in a form that the user checks and saves. So no fix changes
or rereads anything stored, and nothing here reaches another device but as
an item saved as before.

## The issues

Tests are of `idscan.rs`'s test module unless a file is named;
`idscan_tests.blood` has most of them in words. ANNA is ICAO's specimen
passport, second line `L898902C36UTO7408122F1204159ZE184226B<<<<<10`.

| # | What was wrong | Showed it | Rule now | Commit | Test | Compatibility |
|---|---|---|---|---|---|---|
| 1 | A crash: the header's text was cut at a byte inside a letter | `ANSI 636014090102DL00410288DLDCSMUÑOZ` | Markers are looked for in bytes, and a cut is only made at one. Every other slice and index was read again: none can fail | 722c67d | `a_letter_beyond_ascii_after_the_marker_does_not_crash` | Such a licence reads |
| 2 | Days that do not exist were read | `DBA02302030` gave 2030-02-30 | One check for zones, barcodes and printed text: a day of the calendar, 1900 to 2199. A zone with such an expiry is not an ID; with such a birth date it has none | 9da8034 | `an_impossible_date_is_not_read`, `an_impossible_date_in_a_zone_is_not_read` | The field is left empty |
| 3 | The year came from an average year's length, so it turned hours early or late | a birth year of 27, late on 31 December 2026 | The exact UTC day. `from_mrz_lines_at(lines, now)` takes the time; the Blood never reads a clock. A time before 2026 is a clock not set, taken as 1 January 2026; past 2199, as its last day | 4d003af | `the_day_is_exact`, `a_birth_year_turns_on_1_january` | `from_mrz_lines` is as it was, for vulti-ffi |
| 4 | An expiry was always 20xx, and a birth date later this year was read as this year's | expiry `991231` gave 2099; birth `261225` on 24 December 2026 gave 2026 | Below, "Centuries" | a86f77d | `the_century_of_a_two_digit_year` | Only such dates change |
| 5 | Only the number's and expiry's check digits were needed; a wrong birth date was dropped, the last digits were not looked at, and a letter read for a digit in the number was changed to fit | ANNA ending `20`; `L8989O2C3` | Below, "Check digits" | 44bd131 | `every_check_digit_is_verified`, `a_misread_number_is_mended_only_from_the_page`, `a_number_the_page_contradicts_is_not_read`, `a_long_number_is_read_whole_or_not_at_all` and two more | Stricter: see "What remains" |
| 6 | A marker's letters inside a value started the data; the last of a repeated element won; a licence with one name had none | `DCSDAVIDDEAN`, `DCSSUKARNO` + `DACNONE` | Below, "Barcodes" | 865cbcf | `a_barcode_s_header_starts_the_first_element_only`, `a_barcode_with_one_name_or_a_letter_at_the_header_s_end`, `more_text_than_a_barcode_holds_is_refused` | Such licences read right |
| 7 | With no birth date found, a licence's issue date was taken for it | `01/02/2015` and `EXPIRY 01/02/2030` | The earliest date is the birth date only when more than 15 years before the latest | 81a6068 | `an_issue_date_is_not_a_birth_date` | The field is left empty |
| 8 | Printed text was copied for each label looked for | 1 MB of short lines: 2.5 s | Read in place, as the Blood did. Same answer on 5,954,464 made-up inputs | 689c582 | the tests there were | None |
| 9 | Copies of the holder's data were left in freed memory | any ID | Wiped: below | 76ab7ea | `tests/idscan_wipe.rs`; here `harness/idscan/tests/wipe.rs` | None |
| 10 | Blood only: `Item` and `Field` could be printed | `"${item}"` | They have no `Show` | here | does not compile | None |

`docs/SPEC.md` and `docs/APP-UI.md` say the new rules where they said the old.

## Centuries

A zone has two digits of the year. ICAO's Doc 9303 could not be read here
(icao.int refused the request); that it leaves the century to the reader is
from memory, and the field positions were checked against a secondary source.
The rule is ours:

- Birth: the latest such day that is not after today.
- Expiry: the latest such year at most 50 years ahead. In 2026, 76 is 2076
  and 77 is 1977.
- A printed `MM/YY` is 20YY. Cards that print it last a few years.

The vectors have every two-digit year as both, and both sides of midnight.

## Check digits

- Passports and ID cards (TD3, TD2, TD1): the number's, birth date's and
  expiry's, a passport's optional field's (0 or `<` when that is empty) and
  the last one over them all must pass. Visas have only the first three.
- A letter read for a digit is mended only where only digits can be.
- A number that fails is read only when the page also prints one that passes
  and differs just in characters readers confuse. When the page prints one
  that passes the same digit and differs so (`L`/`1`, `G`/`6`: the digit
  cannot tell), neither is taken.
- A number over nine characters on a TD2 card is read whole.
- Fillers lost or added are put right only when every digit then passes.

## Barcodes

- The header's version, count, offsets and lengths are never read, so none
  can lead outside the text, and any version reads by its element names.
- Only the first line naming `ANSI` or `AAMVA` is the header.
- The first of a repeated element counts.
- Over 8,192 bytes is refused: a PDF417 holds 2,710 characters at most.

`harness/idscan/tests/hostile.rs` gives every operation 1 MB made to be slow.
Time grows with length, not its square. Worst on a busy machine: 0.7 s in
Rust and 0.2 s in Blood, for printed text; 0.1 ms for a barcode.

## Wiping

Wiped: the lines cleaned and put in capitals, the zone, the page's words, the
fields' texts, and here also the seam's own copies and buffer. No error says
what was read, and nothing is logged. **The caller wipes** the lines it
passes and the item it gets (`Item.zeroize` here).

Searching the memory found a leak particular to Blood: a string of up to 23
bytes lies in the list that holds it, so a list that grows leaves it behind.
Those lists now have their room from the start.

## What remains

- **Some real documents may be refused.** A country that fills the last check
  digits in its own way was read before and is not now; so is a zone whose
  last digits the camera missed. The user types it in, or the printed text is
  read. Known issuers could be let through by name, given samples.
- **Someone over a hundred reads as a child.** The zone cannot say. The form
  shows the date.
- **The stack is not wiped**, in either language. In Blood it holds short
  strings that were moved, until later calls write over them: the number and
  dates were found there. A compiler that clears a moved value would finish it.
- **Rust's `to_lowercase` may grow its string** for `İ`, leaving a part of a
  name in freed memory. A lower-casing of our own would finish it.
- **A Medicare number's own check digit is not verified.** The docs and tests
  use a made-up number.
- **In other files:** `item.rs`'s `Item` prints its fields with `{:?}`;
  Android's `IdScan.kt` still says only two check digits are checked.
