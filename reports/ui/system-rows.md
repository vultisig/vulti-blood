# What the Swift app asks of the desktop, and what the toolkit gives

2026-12-26, for the screen sessions. The Swift: vultisig/vulti 3f6bfc16. The toolkit: vultisig/blood `vulti/ui-system` at 89f942cf. Tested on Linux;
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
| 17, 133 | An image dropped from a browser (`EmergencyViews.swift` 376) | `sh.accept_pictures()`, `.PicturesOver` for the tint, `.PicturesDropped { pictures }`; read each with `p.with_bytes(..)` in the task that decodes it. Declare `accept_files` too, for a picture file from the Finder | **new**. From Photos: see below |
| 127 | Drag the emergency picture out (`EmergencyViews.swift` 176 to 205) | when the drag starts: `ui.Picture.from_bytes(png)`, a small copy without the key for `shown`, then `sh.drag_picture(id, "Picture", p, .Some(small))` until `DragEnded`. The ending (.png, .jpeg) follows the bytes | **new** |
| | The date of an ID: birth, issued, expires (`ItemViews.swift` 402 to 440). On the Mac a `DatePicker` in `.field` style, under the row once its day is clicked; a card's expiry is plain text | `ui.date_field_size()` once; `v.surface("date", slot, .Fixed(w), .Fixed(h))`; `sh.date_field(slot, label, day)`; `SystemEvent.DatePicked`. It is the system's `NSDatePicker`, so order, typing and VoiceOver are AppKit's. Where the size is `.None` (Linux, tests) keep the stand-in. AppKit holds the day in memory that is not wiped, as in the Swift app | **new** |
| | Lock while a picture waits | `ui.forget_pictures()` | **new** |
| 105 | File > Import from iPhone or iPad | the menu item: `sh.role(.ImportFromDevice, title)`; the photo: the shell session's responder (`blood/ui_shell/iphone.blood`), and the toolkit stays out of its way. Use it only after the Mac's `windows iphone` probe has shown that macOS fills the item | **new** |

**Words of the standard menus** (Undo, Hide Others, Bring All to Front, ...). The app gives them to `sh.role`; the toolkit cannot ask macOS for them. In the Swift app SwiftUI and
AppKit take them from tables of their own, in the language macOS picks from `CFBundleLocalizations` in the bundle (`project.yml` 82) and the person's list. No public call
hands them out. `mac/ui-probes/system/menuwords.sh` reads them off a real SwiftUI app, for a table of the app's own. **Do not use the key "About {0}" of the present tables:** there it
means "approximately" (German "Etwa {0}"). The bundle needs `CFBundleLocalizations` in Blood too: macOS adds items by itself (Dictation, Emoji, the Help search) and
draws its panels in that language.

No picture passes through a temporary file. Blood's one copy is overwritten after use; the system's and the other program's copies are out of reach.

## Not there

| Row | Missing | How it would be done |
|---|---|---|
| 17, 133 | A drop from a program that only promises a file, probably Photos | AppKit writes such a file into a folder the app names, so it cannot be had in memory alone. Refused for now; the Mac is to show what Photos offers |
| | One copy of the app at a time (`VultiMacApp.swift` 17 to 33); locking on sleep and screen lock | the shell session's |
| | Export to another app by the system's exchange (`continue userActivity`) | Swift only, by `reports/mac/ui-assessment.md` |
