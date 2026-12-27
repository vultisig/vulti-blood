Title: [ui] macOS: rows of a virtual list that are not realized cannot be reached with VoiceOver
Labels: enhancement

**Problem**
A `v.list` reports its full row count, but only the realized rows are in the accessibility tree. A screen reader stops at the last of them, and nothing tells the app to scroll. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
The list reports every row. When a row is asked for that is not realized, the app gets an event such as `InputKind.RevealRow { row }`, and `VList.reveal(row)` scrolls by the least amount that shows it. The placeholder then becomes the real row, so that the reader keeps its place.

**Alternatives**
Realizing all rows while a screen reader runs, which gives up the virtual list.

One way to do it is on the branch https://github.com/vultisig/blood/tree/vulti/ui-system, for reference only.
