# picture and picture_gallery at 3f6bfc16

2026-12-26, Linux x86-64, Blood 0.0.22. An experiment; nothing ships.

**The reference.** Both harnesses compare with copies of Vulti's files in `src/reference/`; the commit stood in `tests/reference.rs`, not in Cargo.toml: `bcfd1b8d` for picture, `b373506d` for picture_gallery.

**The copies are the same as at 3f6bfc16, byte for byte**: `mod.rs`, `image.rs`, `fft.rs`, `conv.rs`, `par.rs` for picture; `mod.rs`, `image.rs`, `par.rs`, `gallery.rs`, `attack.rs` for picture_gallery. (`hidden/mod.rs` is
each harness's own list of declarations, as before.) picture_gallery also draws its pictures with vulti-core at 3f6bfc16 itself and compares (`tests/vulti.rs`).

**Changed.** The commit in both `tests/reference.rs`, which checks the copies against it, and `broken.txt` in both (new). Neither port, no vectors.

| Run | picture | picture_gallery |
|---|---|---|
| `blood check` | ok | ok |
| `blood test` | 17 of 17 | 18 of 18 |
| harness tests, both back ends | pass | pass |
| differential, default size (500; 300), seed 1 | 0 mismatches | 0 mismatches |
| larger (60,000; 1,200), seeds 1 and 20261226 | 0 mismatches | 0 mismatches |
| clang | `f9b4c9b437083379` | `17dafbfb2d99474f` |
| Blood's own back end | `5b4bf2f6839cc1bd` | `6570beec626855e6` |
| broken copies (clang) | 11 of 11 | 9 of 9 |

NaNs may have other bits on the two sides, as before.

One broken copy (a wide picture's screenshot without a line) is caught by the vector cases, not by the random ones.

**Not checked.** The vector files hold the answers of the Mac's C library, so on Linux the tests that read them are left out (4 in picture) and the same cases are compared afresh. **OWNER:** nothing.

## Run again by the lead

Seed 81, both back ends, on libraries built from a clean checkout of main at 861bf4ff, judged by each program's exit code: every test program of the harness passes. (A first rerun with seed 79 was
read from output that was cut short, and is no evidence.)
The test that the reference is a copy of the pinned source needs the clone's place (`VULTI_CLONE`): with it, it passes for picture, picture_gallery and picture_key. Without it
picture's says it skipped and passes, picture_gallery's fails.
