Title: [ui.desktop] macOS: open and save panels as sheets
Labels: enhancement

**Problem**
`open_files` and `save_file` run the panel with `runModal`. The app's window stands still while the person looks for a file. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
The panel is a sheet on the window (`beginSheetModalForWindow:completionHandler:`), the window goes on drawing, and the result comes as an app message.

**Alternatives**
Calling AppKit through `pkg/objc`.
