Title: [ui] macOS: let the host place a native view in a `View.surface` slot
Labels: enhancement

**Problem**
`View.surface` says where a native subview belongs, but placing it is left to the app. `ui.app.Runner.next` has no moment between presenting and waiting, so a view moved after `next` reaches the screen a frame late (up to 30 points off while scrolling, measured on 0.0.22). A window with any `View.surface` also stops laying out during a live resize (`can_live_relayout`). Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
A call that gives the host the view once:
```
uint64_t blood_mac_surface_attach(uint64_t host, uint32_t slot, void *view);
```
The host then moves, clips, hides and shows it just before it presents the frame that moved the slot, in the same transaction. Windows whose slots are all filled this way can keep laying out while they are resized.

**Alternatives**
A closure on `Runner.next` that is called after presenting. Smaller, but every app then writes the same placement and clipping code.

One way to do it is on the branch https://github.com/vultisig/blood/tree/vulti/ui-system, for reference only.

Related: #3268 (the same for Android).
