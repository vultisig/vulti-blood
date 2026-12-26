# What the screens take from the system part, and what they have not joined

2026-12-26. `blood/ui_app` at d16939f4, read against `system-rows.md` and the Swift (vultisig/vulti 3f6bfc16). **Read, not run.** How each thing is
written: `system-rows.md`. A line that is done goes out of here.

Of the system part the app uses `window_with`, `on_change` and `every`. Most of this is therefore not misuse but rows not joined yet.

**How to join.** Only group A's `main.blood` has the `Shell`. Proposed: one hook for each group, `shell(s, mut sh)`, called for the main window, and one message
`.Sys { ev }`, handed to each group. Then each group adds its rows in its own file. The events that are not one group's are A's: look, reopen, quit.

## Wrong today

| Group | Where | What | Swift |
|---|---|---|---|
| A | `main.blood` 116 | `every("second", .Tick)` is always declared. Each message has the page built and drawn again, so an idle window draws once a second for as long as it is open. Declare it only while a code shows (`s.ticks()`) or something is timed | |
| A | `main.blood` 111 | least size 560 by 480 | 460 by 600: `VultiMacApp.swift` 38 |
| A | `screens/entry.blood` 220, 221 | Command-L locks and Command-N adds. The Swift has neither; Command-F is right | New is taken out of the menu: `VultiMacApp.swift` 53. Search: `VaultViews.swift` 518 |

## Group A: window, menus, list, way in

| Row | Not joined | Swift |
|---|---|---|
| | The menu bar. None is declared, so the toolkit's English menus show: `menu_bar` with the standard roles in the person's language, without New | `VultiMacApp.swift` 52 to 59 |
| | `remember_frame("main")`; the title "Vulti" | 36 |
| 25 | Closing the window ends the program. `QuitPolicy.Explicit`; `on_close`: lock, and quit only if the SSH agent is off; `on_quit`: clean up; `SystemEvent.Reopen`: open the window again | `VultiMacApp.swift` 42 to 50 and 129 |
| 23 | There is no idle lock. `ui.idle_ms()` against 15 minutes on a timer while unlocked; every 30 seconds is enough. Group D's `keeps_open` (`screens/d_agent.blood` 279) holds it off, and nothing calls it yet | `AutoLock.swift` 8, `AppModel.swift` 2164 to 2183 |
| 219 | `ui.system_appearance()` before the first window, `SystemEvent.Appearance` into `.Look`, `motion()` into the `WindowSpec`; `VULTI_DARK` goes | |
| 45 to 48, 55 | Add, Sort and Show are drawn by the app: `popup_menu` | |
| 53 | A row's right-click menu: share, decoy, Move to for a file or note | `VaultViews.swift` 450 to 454 |
| 17, 126, 133 | An image comes only from the stand-in `drop.png`: `accept_pictures` and `accept_files` | `EmergencyViews.swift` 376 to 382, `RootView.swift` 118 |
| 127 | Dragging the key's picture out, in two places: `drag_picture` | `EmergencyViews.swift` 262 and 557 |

## Group B: items, codes, files, notes, folders

| Row | Not joined | Swift |
|---|---|---|
| 104 | `accept_files` over the whole window. On the scan screens the first file is read as an image instead (group A's) | `RootView.swift` 118 to 135 |
| 112 | Rename and Delete are icons on the row: a right-click menu | `VaultViews.swift` 816 to 819 |
| 114 | Move to is a sheet: a `submenu` with the present folder disabled. Dragging: `carry`, `.ItemOver`, `.ItemDropped` | 824 to 836; 840 to 883 |
| 83 | `SystemEvent.OpenLink` for otpauth. It holds a secret: not in a log, a description or a script's output. One that comes before the vault is open is kept until then | `VultiMacApp.swift` 109 |
| 91 | The date field: `date_field`, as soon as it is on `vulti/ui-all`. Keep the stand-in where `ui.date_field_size()` is `.None` | `ItemViews.swift` 404 to 440 |
| 105 | The photo from an iPhone: the shell's responder, and `role(.ImportFromDevice, ..)` once the Mac has shown that macOS fills the item | `PhotoViews.swift` 49 to 76 |
| 107 to 110 | The note editor in a slot, `focus_surface` while it is being written in. Its chords belong to that view, not to `v.key` | `NoteEditor.swift` 1391 |

## Group C: devices, sharing, backup, import

| Row | Not joined | Swift |
|---|---|---|
| 104, 116 | A file opened with Vulti or dropped on its Dock icon: `SystemEvent.OpenFile`, also while locked | `VultiMacApp.swift` 109 |

Its file panels go through `app.host`, which is right.

## Group D: agents, browser, settings, help

| Row | Not joined | Swift |
|---|---|---|
| 176 | `status_item("key.horizontal", ..)` while the agent is on: "SSH agent is on" as a disabled item, Open Vulti, Quit Vulti | `VultiMacApp.swift` 66 to 82 |
| 216 | `help_menu` with Vulti Help on Command-?, and its window: 640 by 760, at least 480 by 520 | 58 to 64, 85 to 91 |
| 217 | Docs, Privacy, Terms: `app.host.Now.Site` | `HelpViews.swift` 1028 to 1039 |
| | `screens/d_agent.blood` 375: three buttons stand in for a pop-up button: `popup_menu` | |

## Not the system part's

One copy of the app at a time (`VultiMacApp.swift` 17 to 33), and locking when the Mac sleeps, its screen locks or another account is switched to
(`VultiMacApp.swift` 173): the shell session's, but group A has to join them.
