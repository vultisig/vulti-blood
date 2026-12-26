Title: `ui` on macOS: let the host place a native view in a `View.surface` slot
Labels: enhancement

**Problem**
`View.surface` resolves where a native subview belongs, but placing it is left to the app. `ui.app.Runner.next` has no moment between presenting and waiting, so a view moved after `next` reaches the screen a frame late (we measured up to 30 points off while scrolling on 0.0.22). The only cure is a copy of `Runner.next` with one line added, which goes stale silently. A window with any `View.surface` also stops laying out during a live resize.

**Proposed behavior**
A call that gives the host the view once:
```
uint64_t blood_mac_surface_attach(uint64_t host, uint32_t slot, void *view);
```
The host then moves, clips, hides and shows it just before it presents the frame that moved the slot, in the same transaction. Windows whose slots are all filled this way can keep laying out while being resized.

**Alternatives**
A `drawn` closure on `Runner.next`, called after presenting. Smaller, but every app then writes the same placement and clipping code.
