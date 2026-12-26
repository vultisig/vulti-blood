# picture_key at 3f6bfc16

2026-12-26, Linux x86-64, Blood 0.0.22. An experiment; nothing ships.

**The reference** is a copy of Vulti's `picture/` in `harness-picture_key/src/reference/`; its commit stood in `tests/reference.rs`, not in Cargo.toml: `1b34077a`. **Of 11 files 7 were the same as at 3f6bfc16 and 4 were not:**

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
- `harness-picture_key/broken.txt` (new).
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

Seed 79, `VB_DIFF_CASES=10`, both back ends: every test but `vectors` (it needs its file written again on a Mac), 0 mismatches, 0 traps.
