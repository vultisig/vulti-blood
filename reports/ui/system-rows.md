# What the Swift app asks of the desktop, and what the toolkit gives

2026-12-26, for the screen sessions. The Swift: vultisig/vulti 3f6bfc16. The toolkit: vultisig/blood `vulti/ui-system` at b5895fa7. Tested on Linux;
the parts marked **new** have not been compiled or run on a Mac yet (`reports/handoff/mac/ui/system.md`). The rest passed `sysprobe check` there.

| Row | The Swift | In Blood | State |
|---|---|---|---|
| 176 | Menu bar item `key.horizontal`: a grey line, Open, Quit (`VultiMacApp.swift` 64 to 82) | `if s.agent { sh.status_item("key.horizontal", "Vulti"); .. }`; the grey line is an item with `enabled: false` | there |
| 25, 176 | Locks when the main window closes; quits unless the SSH agent is on | `r.set_quit_policy(.Explicit)`; `sh.on_close(.MainClosed)`: lock, stop declaring the window, `c.quit()` if the agent is off; `sh.on_quit(.Quit)`: clean up, then `c.quit()` | Cmd+Q apart from closing: **new** (upstream's); with no window open: **new** |
| 25 | A click on the Dock icon brings the window back | `SystemEvent.Reopen { visible: false }`: declare the window again | **new** |
| 216 | A second window, 640 by 760, at least 480 by 520 | declare a second `WinId` with `initial_size` and `min` | there |
| | Main window at least 460 by 600 | `min: .Some(ui.app.Size.new(460.0, 600.0))` | there |
| | Both windows come back where they were left (SwiftUI's own doing) | `sh.remember_frame("main")` | **new** |
| 216 | Help > Vulti Help, Command-? | `sh.help_menu(..)`, `ui.MenuItem { key: "?" }` | Help menu: **new** |
| 221 | Return, Esc; Command-B, I, K in a note | `v.key(.Enter, ..)`, `v.key(.Escape, ..)`; the note's chords belong in the note's native view | there |
| 104 | Drop files on the list, a folder, the Dock icon; Open With | `sh.accept_files()` and `.FilesDropped`; Dock and Open With: `SystemEvent.OpenFile`, one event a file | there. The Dock and Open With need `CFBundleDocumentTypes` in the bundle |
| 114 | Drag a file onto a folder inside the window (`VaultViews.swift` 840 to 882) | `sh.carry(id)` from `v.on_drag`; `.ItemOver` for the tint, `.ItemDropped` to move | **new**. The label under the pointer is the app's to draw |
| 114, 111 | Right-click menus with Move to | `sh.popup_menu(..)` with `submenu` | there |
| 83 | otpauth links, also before the window or the vault is open | `SystemEvent.OpenLink` | there. Needs `CFBundleURLTypes`. The link holds a secret: do not log it, and drop it once read |
| 107 to 110 | The note editor | `v.surface` and `blood_mac_surface_attach`; `sh.focus_surface(slot)` while it should have the keyboard | there |
| 107 | A click into the note takes the keyboard from a Blood field | `SystemEvent.NativeFocus`; Blood's caret goes | **new** |
| 210, 109 | Opens the browser | `ui.desktop.open_url` (upstream's; https, http and mailto only) | upstream's, not run by me |
| 216 | A web view for Help | **not needed:** the Swift draws Help from JSON (`HelpViews.swift` 910 on). A slot would hold a `WKWebView` all the same | there |
| 23 | Locks after 15 idle minutes | `ui.idle_ms()` on a timer; counts input in native views too | **new** |

## Not there

| Row | Missing | How it would be done |
|---|---|---|
| 17, 133 | An image dropped from a browser or Photos, which is not a file (`EmergencyViews.swift` 376) | hand the picture's bytes over in memory. It must not go through a temporary file: it can hold the emergency key |
| 105 | File > Import from iPhone or iPad (`ImportFromDevicesCommands`) | AppKit's own menu item and the same way in for bytes |
| 127 | Drag the emergency picture out | `sh.drag_file` does it if a file is enough; the Swift offers a PNG in memory |
| | One copy of the app at a time (`VultiMacApp.swift` 17 to 33); locking on sleep and screen lock | the shell session's |
| | Export to another app by the system's exchange (`continue userActivity`) | Swift only, by `reports/mac/ui-assessment.md` |

I can build the first two next; they share their work.
