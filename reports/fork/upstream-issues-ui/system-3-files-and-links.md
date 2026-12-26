Title: `ui` on macOS: drop files on a view, drag a file out, open links and files
Labels: enhancement

**Problem**
Files dropped on a `ui` window are refused; `HostCap.FileDrop` is reserved. An app cannot offer a file for dragging out, and nothing tells it about a link or a document it was opened with, because the app delegate does not implement `application:openURLs:`.

**Proposed behavior**
- `View.on_input` gets `.FilesOver`, `.FilesLeave` and `.FilesDropped { paths }`, routed like a wheel event: innermost handler first, `.Pass` goes to the one below. Answering `.FilesOver` with `.Take` or `.Send` is what lets the desktop show that a drop is possible.
- `sh.drag_file(id, "note.txt", "public.plain-text")` starts a drag of a file that need not exist yet; a message with the path asks for it when it is dropped (`NSFilePromiseProvider`).
- A message for each opened link and file.

**Alternatives**
Swizzling the delegate from a shim, and an extra `NSView` over the window for drops, which then has to pass every other event through.
