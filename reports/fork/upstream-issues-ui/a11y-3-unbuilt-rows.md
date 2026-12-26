<!-- DRAFT, not posted. Not searched for duplicates. Needs the coordinator. -->
**Title:** ui: rows of a virtual list that are not realized cannot be reached with VoiceOver

**Problem**
A `v.list` reports its full row count, but only realized rows are in the accessibility tree. A screen reader stops at the last one, and nothing tells the app to scroll.

**Proposed behavior**
The list reports all rows. Asking for one that is not realized sends the app an event such as `InputKind.RevealRow { row }`, and `VList` gets a `reveal(row)` that scrolls by the least amount. On macOS the placeholder object should become the real row, so that the reader keeps its place.

**Alternatives**
Realizing all rows while a screen reader runs, which gives up the virtual list.
