Title: `ui`: record frame times
Labels: enhancement

**Problem**
There is no way to tell whether a `ui` program drops frames. `BLOOD_UI_METAL_TRACE` prints the renderer's phases, but not when a frame reached the display, nor the time in `update`, `draw` and layout.

**Proposed behavior**
An opt-in recorder, one branch per hook when off: for each frame the time in `update`, `draw`, layout, encoding and submission, allocations, and on macOS `presentedTime` and GPU time. A summary with median, 99th percentile, longest, and frames over 8.3 and 16.7 ms. An environment variable names a file, so any program can be measured unchanged.

**Notes**
Only intervals during motion should count: the pause before a click is not a slow frame.
