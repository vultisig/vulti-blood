Title: [ui.app] macOS: present at most one frame per display refresh
Labels: enhancement

**Problem**
`Runner.next` steps and presents after every batch of input that needs a repaint, and again for the display link's `EV_TICK`. During a scroll or a drag with motion running, one refresh can get two frames. With `maximumDrawableCount = 3`, `nextDrawable` then blocks the UI thread. Frames made for input are sampled at the current time and tick frames at the link's target time, so motion also steps unevenly. Read on 0.0.25 (427981f4) and dev (fa9bf527). Found by reading.

**Proposed behavior**
While the display link runs, a window's work waits for its next tick, with a bound for windows that cannot be seen. The first frame after rest is presented at once. A frame that is late is sampled at the next refresh.

**Alternatives**
None for an app.

One way to do it is on the branch https://github.com/vultisig/blood/tree/vulti/ui-system, for reference only.

Related: #4259.
