Title: `ui`: windows with a `v.list` are not redrawn during a live resize
Labels: bug

**Problem**
`View.open_list` sets `reads_viewport`, and `can_live_relayout` refuses such windows. On macOS a page with a virtual list is therefore not laid out again while the window's edge is dragged, and its motion stops while a menu is open.

**Expected**
Lay out the last declaration at each new size, and rebuild it once the resize is over. Rows beyond those realized may stay blank until then.

**Better still**
Let `draw` run during the modal loop, so that new rows and size-dependent layouts appear while dragging.
