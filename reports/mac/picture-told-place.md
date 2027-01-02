# Hiding a key in a picture, faster

`hide` draws the key at one strength after another and reads each through eight damages until all are read. Four changes, none to what is
drawn, chosen or read. Everything below is Blood 0.0.22, x86-64, 4 cores: NOT the pin. It says before against after, nothing of the app.

1. **The reader is told where the tile lies** (`blood/picture_key/told.blood`). `hide` made the damage, so it knows. With no key there the
   strength is given up at once; with one, the free reader's walk decides as before. The picture is then read once more, as it is given, by `find`.
2. **The paper of the print asked first is kept**: the same at every strength. 50 MB at 2048 x 1536.
3. **What drawing takes from the picture alone is made once**, and the rows are drawn on threads.
4. **The blurs, the transforms and the prints work in place**, in room that is used again. Before, each step made a new array of up to
   50 MB and gave it back: 1.2 million pages a `hide`, a third of its processor time. What held a picture with the key in it is now wiped
   before it is given back; it was not before. That takes no time that can be measured (7.67 s both ways, the middle of three).

## What is promised

- Never a strength the free reader refuses: the same lattices in the same order, out of the same budget, with the same number.
- It may refuse one the free reader takes, if the lattice that gives the key lies more than 0.2 of a tile from the true one. Then the next
  strength is tried. The widest seen was 0.098, in 126 reads that gave a key (12 gallery pictures, 6 kinds of made-up photo).
- No picture is given that `find` does not read.

## Time

`hide` of each gallery picture, 2048 x 1536, one key (`mac/differential/picture-time`'s). One run each, one after the other, seconds. Every
pair gave the same picture, byte for byte.

| Picture | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | mean |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| before | 10.9 | 9.8 | 25.0 | 12.0 | 21.0 | 25.7 | 14.3 | 7.4 | 14.0 | 9.3 | 13.8 | 8.1 | 14.3 |
| after | 7.3 | 7.5 | 7.4 | 8.9 | 10.5 | 9.8 | 10.8 | 6.1 | 5.6 | 7.1 | 6.6 | 6.2 | 7.8 |

On the pin (0.0.27), by the re-proof session, the same bytes in every run. In seconds:

| Machine | all 12, mean, before and after | pictures 1 / 2 / 5 before | after | most memory |
|---|---|---|---|---|
| x86-64, 4 cores | 17.5, 9.1 | 11.9 / 29.6 / 28.1 | 8.1 / 7.6 / 10.7 | 324-329 MB |
| arm64, Neoverse-V3, 4 cores | 6.81, 4.46 | 4.81 / 12.00 / 11.48 | 4.17 / 4.10 / 5.58 | 322-337 MB |

Medians for the three; the 12 once each on arm64, twice on x86-64. On arm64 eleven of the 12 are faster and picture 7 is slower, 3.36 and 3.57 s.

The kept paper (2) by itself: 0.7 to 1.4 s on that x86-64 machine, 0.1 to 0.24 s on that arm64 one, faster in each of 21 and of 9 pairs of runs, for
48 MB more. It stays: speed before memory, and it is largest where memory is given slowly.

Most memory at once, picture 1: 348 MB before, 368 after. How a system gives and takes memory differs, so change 4 has to be timed on each.

## Run

| What | Result |
|---|---|
| `tests/told.rs`: 27 pairs, both readers on the same damaged pictures | the same strength 27 times; 302 pictures read both ways, and no answer that is strong enough differs; 6 hidden whole by the Rust too, the same bytes |
| `tests/given_back.rs` (new, Linux): what is given back of half a megabyte and more while four pictures are read | empty, but for the test's own picture |
| the other tests of harness-picture, -picture_gallery and -picture_key, but the slow vectors | all pass |
| broken copies for these changes | 21 of 21 caught: 17 new, 4 whose line had changed |
| `mac/differential/run.sh 1 emergency` | 0 wrong, 23 of 23 broken copies caught |
| `mac/blood-ffi/residue.sh` | nothing left behind, on both back ends |

That the wiping is kept rests on "never inline", which is a property of a compiler. Shown on Linux: 0.0.22 on x86-64, and the pin on x86-64 and on a
real arm64 machine, each with both back ends, where the test also fails when the wiping is taken out. On the Mac, Windows and Android: not shown.

On the pin, x86-64, all of the above and the slow vectors pass too; on the arm64 machine `given_back` and `residue.sh`, and the bytes of the 12 pictures.

Not run: the 3,000 pairs asked for, and a phone.

The pairs: `VB_TOLD_FROM=<number> VB_TOLD_PAIRS=<count> cargo test --release -p vb-picture_key --test told -- --nocapture`. Any number of
machines can take a share. Every disagreement is listed; a weaker strength fails it, and so does a stronger one past `VB_TOLD_STRONGER`.

## Tried and left

Smaller runs of rows for cores that are not alike: no gain with two cores slowed to a quarter, nor with eight threads on cores made as unlike
as a phone's, and a fifth more processor time in the blurs.
