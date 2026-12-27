Title: [ui] macOS: drag a file out of a window
Labels: enhancement

**Problem**
An app cannot offer a file for dragging to the Finder or to another program. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
`sh.drag_file(id, "note.txt", "public.plain-text")` starts the drag of a file that need not exist yet. When it is dropped, a message with the path asks the app to write it (`NSFilePromiseProvider`).

**Alternatives**
An Objective-C shim, which has to start the drag from an event that the host has already handled.

One way to do it is on the branch https://github.com/vultisig/blood/tree/vulti/ui-system, for reference only.

Related: #166 (files dropped onto a window).
