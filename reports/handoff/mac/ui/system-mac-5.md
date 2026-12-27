# Where the 173 MB go (queue entry 49)

2026-12-27, 10:25 to 10:26 +04, Apple M5 Max, macOS 26.6. `mac/ui-probes/system/parts.m` from vulti-blood main `e670a325`, unmended, with the
`shaders.metallib` of the toolkit at `5ae75d24`. One run, 54 s, exit 0. Load 1.8 before, 2.1 after.

## Outcome

- **It compiles as written**, with `-Wall` and no output.
- **The 173 MB come with the first render pass, whatever its size.** A smaller picture or a smaller queue saves nothing.
- **A frame without any pass costs nothing** (0.0 MB). A copy into the window's picture costs 128.
- **At one frame a second, letting the queue go after each frame brings the average from 172 MB to 1.7.** A frame then takes 14.5 ms in place of 2.2, nearly all of it the kernel's (12.6).
- **Drawn by the CPU, a ticking code costs nothing:** 0.5 MB of graphics memory, the process at 28 MB.

## The figures

MB on average while it ran; ms of the last frame.

| Step | Added | Graphics, average | Whole process | Frame | Kernel |
|---|---:|---:|---:|---:|---:|
| nothing drawn | 0.0 | 0.1 | 14.4 | | |
| an empty pass, 20 frames a second | **173.1** | 170.9 | 203.5 | 1.0 | 0.09 |
| a picture of 64 by 64 | **171.5** | 167.1 | 190.1 | 1.0 | 0.09 |
| room for 2 command buffers | **172.4** | 168.7 | 203.2 | 1.0 | 0.09 |
| no pass at all, only shown | **0.0** | 0.4 | 27.9 | 0.1 | 0.01 |
| a copy into the window's picture, no render pass | **128.4** | 125.2 | 162.2 | 1.0 | 0.07 |
| an empty pass, one frame a second | 172.4 | **172.1** | 203.3 | **2.2** | 0.77 |
| the same, the queue let go of after each frame | 0.1 | **1.7** | 28.1 | **14.5** | 12.62 |
| a code of 200 by 30 points by the CPU, one a second | 0.0 | **0.5** | 28.2 | not measured | |
| the whole window by the CPU, 20 a second | 0.0 | 0.5 | 46.0 | not measured | |

## The text's questions

1. **The picture's size, or the queue's room?** Neither: 171.5 and 172.4 against 173.1.
2. **The render pass's, or any frame's?** The pass's. Showing a picture without one is free; a copy pass has its own 128 MB, the same figure as an upload's (`system-mac-4.md`).
3. **Does letting the queue go help a page that ticks once a second?** Yes, 172 to 1.7 MB on average, for 12 ms more a frame. The peak stays: "highest 172.9" in that step may be the step before
   it, but in the rest after it a frame still reached 92.7.
4. **A ticking code without Metal?** 0.5 MB, which is what the window has at rest.

- "last frame 14.8 ms" in the CPU steps is the last Metal frame's, left standing: those steps do not time a frame.
- What the CPU's drawing costs in time, and in the window server's memory, is not measured here.

`system-mac-5/`: `floor.txt` (the whole output), `clang.txt`.
