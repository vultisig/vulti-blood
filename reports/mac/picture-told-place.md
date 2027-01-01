# Hiding a key: the place of the tile told to the check

`hide` draws the key at one strength after another and reads each through eight damages. It made the damages itself, so it knows where
the tile lies after each; the reader is now told (`blood/picture_key/told.blood`). With nothing there, the strength is given up at once.
With a key there, the free reader's walk decides as before. At the end the picture is read once more, as it is given, by `find`.

## What is promised

- Never a strength the free reader refuses: the same lattices in the same order, out of the same budget, with the same number.
- It may refuse one the free reader takes, if the lattice that gives the key lies more than 0.2 of a tile from the true one. Then the next
  strength is tried. The widest seen was 0.098, in 126 reads that gave a key (12 gallery pictures, 6 kinds of made-up photo).
- No picture is given that `find` does not read.

## Counted so far

On Blood 0.0.22, x86-64, 4 cores. NOT the pin, and not the 3,000 pairs asked for: those are still to be run, x86-64 and arm64.

| | |
|---|---|
| pairs of picture and key, chosen with and without the place | 26, all the same picture byte for byte; 3 of them also by the Rust |
| broken copies (`harness-picture_key/broken.txt`, `told-*` and `given-*`) | 6 of 6 caught |

To run: `VB_TOLD_FROM=<number> VB_TOLD_PAIRS=<count> cargo test --release -p vb-picture_key --test told -- --nocapture`. Every
disagreement is listed.

## Time

2048 x 1536, one key each, seconds, before and after. Without the last reading, 0.4.

| Picture | Before | After |
|---|---|---|
| gallery 0 | 22.4 | 13.1 |
| gallery 1 | 19.9 | 12.8 |
| gallery 5 | 36.9 | 15.5 |
| gallery 1, the key of `mac/differential/picture-time` | 10.9 | 10.5 |

The gain is in reads that find nothing: 3 to 9 s each before, about 1 after. The last picture has none of those: its two failed reads
find the key, too weak.
