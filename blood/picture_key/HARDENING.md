# Hardening of blood/picture_key

The faults found while porting the hidden picture key, fixed first in the
Rust (Vulti branch `harden-picture_key`, from bcfd1b8d, the hardened base;
last commit 1b34077a7e54a5e831b5c43cefd87f61309b57d2) and then here. This code
takes a picture a user picks or photographs, and gives key material: no
picture may stop the app, keep it busy or fill its memory; a wrong key must
not come out as a right one; no key may linger.

| # | What was wrong | An input that showed it | The rule now | Commit | Test (both sides unless said) |
|---|---|---|---|---|---|
| 1 | a thin picture scaled to a side of 1 and panicked `find` and `hide` | 16 x 21,846 | `can_read`: at least 103 px on the short side once the long one is at most 2048 (no tile was ever found under that), at most 2^26 pixels, on every device; else "no key" | 7fb07172 | thin_long_and_tiny_pictures_are_refused_at_once |
| 2 | a long picture kept them busy for minutes to hours | `hide` of 4096 x 16, which the apps can send: 31 s; `find` of 16 x 2^21: 7.5 s, and rising | as 1; `can_hold`: 16 px a side, and 103 px on the short side also when shrunk to 800, the smallest `hide` must survive (so no longer than about 7.7 to 1); else "cannot hold" | 7fb07172 | a_strip_an_app_can_send_is_refused_at_once |
| 3 | `w * h * 4` wrapped to the length of no bytes, in the core and in vulti-ffi; `embed` and `read` used however many rows there were | 2^31 x 2^33 with no bytes: index panic | `is_whole`: sizes worked out checked, every byte there; else no key, no picture | 65a5ec67 | only_the_whole_of_a_picture_is_used; vulti-ffi tests/picture_size.rs (Rust only) |
| 4 | the range of cells over a picture overflowed: a panic in debug, a range the wrong way round in release | a map with no area | it stops at the ends of an i64; a lattice with an edge longer than the picture, or not a number, is not tried | 494a2223 | a_map_with_no_area_has_a_range_that_does_not_wrap |
| 5 | `VULTI_DEBUG` made a shipped app print where in a picture the key is | the variable set: 1,989 bytes printed | compiled into the crate's own tests only | 827627a1 | tests/picture_key_quiet.rs (Rust only: Blood never had it) |
| 6 | a made picture kept `find` busy | a perfect pilot over no key: 15.2 s | a read has a budget (below) | e1836349 | a_picture_made_to_be_slow_is_given_up_on; a_picture_on_a_page_of_text_reads |
| 7 | nothing said that the picture's check is no proof | a picture made with any key in it | the specification says a key from a picture is confirmed by the vault's sealed share before use; every caller already did | b548ef30 | words only |
| 8 | the message bits, coded bits, tile, soft values, decoded bits and readings were freed as they were; `{:?}` of a `Reading` printed the key | hide and find: 9 blocks with the key, 15 bits, 12 coded bits, 3 tiles, 252 soft values | each is wiped when done with; a reading prints its strength only (here: a linear struct with no `Show`) | 1b34077a | tests/picture_key_wipe.rs and a_reading_prints_without_its_key; here harness-picture_key/tests/wipe.rs |

Every test but those said below was run before its fix, in release, and
failed. The test of 2 took 31 s, that of 1 was stopped after 7 minutes. The
test of 4 fails before its fix in debug only; in release the range came out
wrong but no crash was seen. The page of text was read before too (3.3 s): it
guards the new order.

**The key into a blank picture.** The hardened base makes an oversized
picture 0 x 0, so could `hide` give one back with no key in it? No: what
`hide` gives was read back, with its margin, after every damage
(`hide_returns_only_pictures_the_key_reads_from`; it passed before these
fixes as well). `find` could not read pixels it was not given, but panicked
(3).

## The budget

A read may look up 2^30 cell samples (`WORK_LIMIT`), counted in whole
numbers from the picture's size and the lattice, before each step. Time is
never asked, so every device stops at the same place and gives the same
answer. To spend it well the order changed too: a lattice whose pilot stands
out (over 5.5) is tried at once, the others after all are found, and those of
very small cells last.

| Release, 8 threads (a Mac busy with other work) | Rust before | Rust now | Blood before | Blood now |
|---|---|---|---|---|
| perfect pilot, no key, 2048 x 2048, cells of 1.25 px | 15.2 s | 2.4 s | 16.6 s | 3.0 s |
| the same, 1.6 px | 9.2 s | 2.0 s | 9.9 s | 3.0 s |
| the same, 2.5 px | 7.3 s | 2.1 to 3.4 s | 7.6 s | 2.8 s |
| the same, 5 px | 2.0 s | 1.8 s | 2.0 s | 2.2 s |
| the same, 10 px | 1.0 s | 1.3 s | 0.9 s | 1.4 s |
| a photo with no key, 2048 x 1536 | 2.50 s | 2.27 s | 2.93 s | 2.65 s |
| the same, 1 thread | 6.06 s | 5.18 s | 8.54 s | 6.78 s |
| a saved picture with a key | 0.11 s | 0.12 s | - | 0.12 s |
| `hide`, 4096 x 16 | 31 s | under 10 ms | - | under 0.1 ms |

The most work any picture that reads was seen to need is 515 x 2^20 samples,
half of the budget. A picture that needs more would no longer be read; none
of the test pictures or vectors does.

## What is still read

Gallery pictures at steps 0 to 3 (`hide` begins at 2), 40 for each damage,
the old reader against the new with its budget. No picture changed sides, and no wrong key came out:

| Damage | Read before | Read now |
|---|---|---|
| saved PNG | 40 of 40 | 40 of 40 |
| JPEG 60 | 40 of 40 | 40 of 40 |
| screenshot | 40 of 40 | 40 of 40 |
| screenshot shared (75%, JPEG 70) | 40 of 40 | 40 of 40 |
| shrunk to 800 px, JPEG 70 | 40 of 40 | 40 of 40 |
| inkjet print, photo 1800 px | 21 of 40 | 21 of 40 |
| laser print, photo 1800 px | 21 of 40 | 21 of 40 |
| inkjet print, far photo 1100 px | 7 of 40 | 7 of 40 |
| on a page of text, at 0.6 | 34 of 40 | 34 of 40 |
| the same, at 0.4 | 2 of 40 | 2 of 40 |
| the same, at 0.28 | 0 of 40 | 0 of 40 |

The 66 pictures the vectors read directly (`read_gray`) give what they gave:
43 a key, 23 none.

## Compatibility

The payload and the mark are unchanged: old pictures read, and pictures made
now read on old devices. Of the 1,025 answers recorded before
(`vectors/picture_key.before.txt`; `harness-picture_key/tests/before.rs`):

- 986 are the same, all reads, finds and hides of a whole picture among them;
- 34 lists of the ways round a tile may lie (`orient`, an inner step) have
  the best 3 where they had 16: no more than 3 were ever tried;
- 5 were refused by the seam and are answered now: 4 on which the Rust
  panicked (a thin `read`, a thin `hide`, a map with no area, a fold over its
  horizon) and a `hide` with too few bytes.

## Not fixed here

- **A picture can carry a key someone else chose, and about 1 in 6 million
  pictures without a key would give a wrong one.** The check is 32 bits, has
  no key, and up to 720 messages are tried. Only a new format could do
  better. Nothing uses such a key: the vault's sealed share does not open.
- **Copies on stacks** are not wiped (Blood cannot; wipe.rs counts them: 6 of
  the key after a hide and a read).
- **Other files**: the working planes of blur, whiten, resize and the
  transforms in the base hold the marked picture, from which the key can be
  read, not the key itself. The large ones are wiped before they are freed
  (tests/given_back.rs); the Rust frees them as they are.
- **The caller** wipes the key it gives and is given, and its pictures. The
  bindings' `rgba` and `HiddenKey::to_bytes` are such copies.
