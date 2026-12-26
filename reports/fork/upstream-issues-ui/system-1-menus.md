Title: `ui` on macOS: menus, context menus and a status item of the app's own
Labels: enhancement

**Problem**
The macOS menu bar that `ui` builds is fixed and in English. An app cannot add an item, translate a title, open a native context menu on a right-click, or put an item in the menu bar's status area. Shortcuts declared with `v.key` do not appear in the menus, where people look for them.

**Proposed behavior**
Declare menus in the `shell` closure of `ui.app.Runner`, like windows:
```
sh.menu_bar()
sh.submenu("Notes")
sh.item_with("Lock", ui.MenuItem { key: "l" }, .Lock)
sh.role(.Quit, "Beenden")          // carried out by the system, titled by the app
sh.end_menu()
sh.status_item("lock", "Notes")
sh.item("Lock", .Lock)
if s.menu is .Some((x, y)) { sh.popup_menu(x, y, .MenuClosed); sh.item("Copy", .Copy) }
```
A choice arrives as the item's message. A context menu should keep the messages it opened with, since the state can move on while it is on screen.

**Alternatives**
An Objective-C shim over `blood_mac_nswindow`. It has to add its items after the first window opens and is silently overwritten if that order changes.
