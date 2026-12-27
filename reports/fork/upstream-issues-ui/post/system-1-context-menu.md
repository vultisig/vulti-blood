Title: [ui] macOS: open a native context menu
Labels: enhancement

**Problem**
An app cannot open a native menu at a point, for a right-click on a row for example. A menu drawn in the window lacks the system's look and keyboard handling and ends at the window's edge. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
Declared in the `shell` closure of `ui.app.Runner`, for as long as it is open:
```
if s.menu is .Some((x, y)) { sh.popup_menu(x, y, .MenuClosed); sh.item("Copy", .Copy) }
```
A choice arrives as the item's message. The menu keeps the messages it opened with, since the state can move on while it is on screen.

**Alternatives**
An Objective-C shim over `blood_mac_nswindow`.

One way to do it is on the branch https://github.com/vultisig/blood/tree/vulti/ui-system, for reference only.

Related: #168 (right clicks), #4132 (the menu bar), #169 (status items).
