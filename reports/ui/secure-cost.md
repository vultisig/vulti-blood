# What the secret field and the notes editor cost (decision 45)

Linux, Xeon 2.1 GHz, release, no window, toolkit 7de2d60d, 2026-12-27. **The host's shaping, the GPU and AppKit are not in these numbers, so this is no race yet**: the Mac has to run both sides
(`secure.md`, part 9).

| A key and its frame, µs | |
|---|---:|
| plain field | 3.7 |
| secret field | 5.1-5.7 |
| `secret_editor`, 400 / 3,400 / 100,000 bytes | 23 / 43 / 520 |
| notes editor, a letter, the same sizes | 20 / 42 / 62 |
| its longest single key at each size | 54 / 366 / 392 |
| **the 64 KiB of stack wiped after each secret key** (only on a Mac) | **1.0-1.3; the first time 26-29** |

The stack wipe stays at 64 KiB: also the first one is below the 50 µs asked for.

| Memory held, KiB, without the window's own 2,000 | |
|---|---:|
| secret field, with its store | about 6 |
| `secret_editor`, 100,000 bytes | about 640 |
| notes editor, 400 / 3,400 / 100,000 bytes, after the keys of the run, with their undo | 43 / 210 / 2,100 |

- A note of 100,000 bytes takes some 20 times its text. By reading, not measured apart: mostly the looks of its 2,300 lines, which are all kept; keeping them for the lines in view alone should save much of it.
  Not done: the drawing's 170 MB are the larger loss, and few notes are that long.
- A program with a secret field is 12 KiB larger than one with a plain field.

How: `linux.sh cost`, `linux.sh notes`; memory with `live.c`, which counts what `malloc` handed out.
