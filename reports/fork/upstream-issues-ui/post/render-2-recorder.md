Title: [ui] Record frame times, so that a program can tell whether it drops frames
Labels: enhancement

**Problem**
`BLOOD_UI_METAL_TRACE` prints the renderer's phases, but not when a frame reached the display, nor the time spent in `update`, `draw` and layout. There is no way to tell whether a `ui` program drops frames. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
An opt-in recorder that costs one branch per hook when it is off.
- For each frame: the time in `update`, `draw`, layout, encoding and submission, the allocations, and on macOS `presentedTime` and the GPU time.
- A summary: median, 99th percentile, longest, and the number of frames over 8.3 and 16.7 ms. Only intervals during motion count: the pause before a click is not a slow frame.
- An environment variable names the output file, so any program can be measured unchanged.

**Alternatives**
Instruments, which shows presents but not `update`, `draw` or layout.

One way to do it is on the branch https://github.com/vultisig/blood/tree/vulti/ui-system, for reference only.
