<!-- DRAFT, not posted. Not searched for duplicates. Needs the coordinator. -->
**Title:** ui.desktop: panels as sheets, content types, and notifications at a set time

**Problem**
On macOS `open_files` and `save_file` run the panel with `runModal`, so the app's window stands still while the person looks for a file. The filter takes extensions only: "any image" needs a list that is never whole. A panel cannot say what the file is for. `notify` shows a notification now; an app that is not running cannot remind anyone tomorrow. Read in 0.0.23; the functions are the same on dev (889cf9f7).

**Proposed behavior**
- `OpenFileOptions` and `SaveFileOptions` get `content_types: Vec<str>` (`public.image`), `message` and `button`.
- The panel is a sheet on the window, and its result comes as an app message.
- `schedule(id, note, at)` and `unschedule(ids)`, over `UNCalendarNotificationTrigger`; elsewhere it answers `Unsupported`.

**Alternatives**
Calling AppKit through `pkg/objc`, which is what we do now.
