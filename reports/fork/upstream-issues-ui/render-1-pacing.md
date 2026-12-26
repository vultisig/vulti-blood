Title: `ui.app` on macOS presents more than one frame per display refresh
Labels: enhancement

**Problem**
`Runner.next` steps and presents after every batch of input that needs a repaint, and again for the display link's `EV_TICK`. During a scroll or drag with motion running, one refresh can get two frames. By reading, with `maximumDrawableCount = 3` the third drawable then runs out and `nextDrawable` blocks the UI thread. Frames made for input are sampled at the current time and tick frames at the link's target time, so motion also steps unevenly. A tick handled after its target falls back to the current time.

**Proposed behavior**
While the display link runs, keep a window's work until its next tick, with a bound for windows that cannot be seen. Present the first frame after rest at once. Sample a late frame at the next refresh, from `targetTimestamp` and `timestamp`.

**Also**
- With two windows open, `compute_wait_ms` caps the wait at 16 ms although one `NSApp` queue serves both.
- Switching the link off presents the unchanged frame once more.
- `Shell.frame()` runs the loop without pacing. A message once per refresh would serve app-driven motion.
