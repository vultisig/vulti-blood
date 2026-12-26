<!-- DRAFT, not posted. Not searched for duplicates. Needs the coordinator. -->
**Title:** ui: Tab skips controls that a scroll container hides

**Problem**
Tab and Shift+Tab only visit controls that are visible. With eight buttons in a `v.scroll` that shows two, Tab goes from the second to whatever follows the container. The other six cannot be reached with the keyboard. Seen on 0.0.23; the code is the same on dev (940b4d7), where the traversal list is filled from visible hits.

**Proposed behavior**
Tab visits every enabled control in declaration order. When the next one is outside its scroll viewport, it is scrolled into view, with room for the focus ring, and then focused.

**Alternatives**
Binding Tab in the app and scrolling by hand. The app does not know the layout, so it cannot do this well.
