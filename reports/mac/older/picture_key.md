# picture_key at 3f6bfc16

2026-12-26, Linux x86-64, Blood 0.0.22. An experiment; nothing ships.

**The reference** is a copy of Vulti's `picture/` in `harness/picture_key/src/reference/`; its commit stood in `tests/reference.rs`, not in Cargo.toml: `1b34077a`. **Of 11 files 7 were the same as at 3f6bfc16 and 4 were not:**

| File | What differed |
|---|---|
| `hidden/attack.rs` | the damages `hide` tries (`b373506`, `44cd2bd`, `2985fa6`): the turn's sine and cosine are two calls; a very wide picture's screenshot has a line of it; `span` and `tilt` are held |
| `hidden/gallery.rs` | the gallery's pictures (`a5f1214`, `9b9ed97`, `f5ac6a3`, `07cc7e6`, `86df0fd`) |
| `hidden/read.rs` | 21 lines: a function for a test, and `search` says "budget spent" apart from "nothing found". Read: no answer changes |
| `hidden/tests.rs` | tests only |

**What it means for the port.** Its `gallery/` was the matching older copy of blood/picture_gallery. `embed`, `read` and `mod` needed nothing. Read: none of the differences can be seen through `hide` on Linux, as it never gives the
damages such a shape, span or tilt. On a Mac the sine and cosine could differ in the last place for some angles. **So no input shows it here:** the old port against the new reference has 0 mismatches (10 rounds, 3 `hide`).

**Changed.**
- `src/reference/hidden/{attack,gallery,read,tests}.rs`: the files at 3f6bfc16. `tests/reference.rs` checks all 11 against that commit. `build.rs`: one line, for a crate the new `tests.rs` uses.
- `blood/picture_key/gallery/`: the three files of blood/picture_gallery as they are now. README.md has their hashes, which a test checks. `package.blood`: the C functions they call.
- `linux/sincos.c` is deleted: nothing calls Apple's two functions any more.
- `harness/picture_key/broken.txt` (new).
- `tests/before.rs`: see below.

| Run | Result |
|---|---|
| `blood check`, `blood test` | ok, 17 of 17 |
| `reference`, `before`, `wipe`, `seam`, `findings`, both back ends | pass |
| differential, default size (40 rounds, 3 `hide`), seed 1, clang `13e8ce60b04476a2` | 0 mismatches |
| the same, Blood's own back end `0aeb188d319624d6` | 0 mismatches |
| reduced: 10 rounds and 1 `hide`, seeds 1 and 20261226, both | 0 mismatches |
| broken copies (clang), at 1 to 6 rounds | 11 of 11 caught |

One broken copy was replaced (a second check in `read.rs` made it harmless); the one in `gallery/` needs 3 `hide` cases to be caught.

**Not run.** A size above the default; `tests/vectors.rs` (it makes and hides all the pictures of the file: most of an hour); the ignored tests (every f32; `a_mark_that_never_decodes_is_given_up_on`).

**Open: `vectors/picture_key.txt` must be written again on a Mac** (`cargo run --release -p vb-picture_key --bin picture_key-vectors`). It holds the answers of the Mac's C library at `1b34077a`, so it was left as it is. With the new
reference, on Linux, 185 of its 1062 cases have other inputs (they are made of gallery pictures and damages); of the rest 784 have the file's answer, 74 another (taken to be the C library: the old port gives the new
reference's answers here, so the Rust's change is not the cause) and 19 hide a key and were not worked out. Until then `tests/vectors.rs` fails on a Mac. `tests/before.rs` counts the cases that are other cases afterwards; before,
it asks for the same numbers as it did.

**OWNER:** nothing.

## Run again by the lead

Seed 81, both back ends, on libraries built from a clean checkout of main at 861bf4ff, judged by each program's exit code: every test program of the harness passes. (A first rerun with seed 79 was
read from output that was cut short, and is no evidence.)
Not run: `vectors`, which needs its file written again on a Mac.
## Wipes, added later

Lines are the Rust's at 3f6bfc16. Three small ones were missing here, one is missing in a copied file.

| The Rust wipes | In the port | |
|---|---|---|
| mod.rs 73 the key's bits | `coded_of`; the caller of `message_bits` | there |
| **85 the bytes the decoded bits make**, also when the check is wrong | `key_of` | **new** |
| **89 the key taken from them** | `key_of` takes it out only once the check holds; `decode` wipes its own | **new** |
| 107 `Marked`: a picture with a key and each damaged one, the grey of a read, and the planes made from it | `hide_with`, `embed_checked_with`, `read`, `read_gray`, `search`, `lattices`, `autocorrelation` | there |
| 155, 179 the tile, the coded bits | `embed_scrambled` | there |
| 327, embed.rs 216 a marked picture that is not given back | `hide_with`, `embed_checked_with` | there |
| read.rs 70 a reading's key | `Reading.wipe`, now with a write the compiler may not leave out | there, **made sure** |
| 519, 543, 725 a folded tile, its correlation, a patch's | `orientations`, `pilot_at`, `soft_bits`, `locate`, `patch_offset` | there |
| 901, 926, 929 `equalize`'s correlation, transform and result (as in the Rust, not the transform when there is no pilot) | `equalize`, `soft_bits` | there |
| 971 and its copy for each scramble; 1011, 1015 the bits, and coded again | `decode` | there |
| conv.rs 31 the table of the decoder | `decode` in `base/conv.blood` | there |
| **conv.rs 28, 30 its two rows of sums** | the same | **missing** |

**Missing: `metric` and `next` in `base/conv.blood`.** The file is a copy of `blood/picture/conv.blood`, so it was not changed. Both are arrays on the stack.

**The new ones cannot be shown by a test.** They are of 16 and 20 bytes on the stack. After a hide and a read the stack holds 4 or 5 copies of the key, with them and without: a key given back by value is copied on its way, and Blood cannot wipe a stack. Bits with a wrong check, as the library's first call, leave nothing on either port. So there is no broken copy for them. Off the stack `wipe.rs` finds 0 copies, before and after.

Runs with the change: the harness's tests and the differential at its default size (40 rounds, 3 `hide`) for seeds 1 and 20261226, clang `4aa4ed9ca543091f` and Blood's own back end `aa2bf9d758efdab7`: pass, 0 mismatches; `blood test` 17 of 17. One older broken copy (`check-not-asked`) had to follow the new text of `key_of`: caught. The hashes in the table further up are the port's before this.
