#!/usr/bin/env python3
"""symbols.py ICONS.kt OUT       res/drawable for the names of symbols that blood/ui_app's screens draw.

The screens name Apple's symbols. On Android each is the icon that today's app has for the same thing (Material's, from its Icons.kt), or one drawn here where
it has none. A name that is missing here is drawn as the toolkit's letter or dot. The toolkit finds `lock.fill` as the drawable `symbol_lock_fill`."""
import re, sys
from pathlib import Path

kt = Path(sys.argv[1]).read_text(); out = Path(sys.argv[2]); out.mkdir(parents=True, exist_ok=True)
HAS = {m[1]: re.findall(r'"(M[^"]*)"', m[2]) for m in re.finditer(r'val (\w+) = icon\("\w+",\s*((?:"[^"]*",?\s*)+)\)', kt)}
SAME = {
    "Watch": "applewatch", "QrCode": "qrcode", "QrScan": "qrcode.viewfinder", "Add": "plus", "Back": "chevron.left", "Close": "xmark", "Search": "magnifyingglass",
    "Copy": "doc.on.doc square.on.square", "Visibility": "eye", "VisibilityOff": "eye.slash", "Inbox": "tray tray.full", "Sort": "arrow.up.arrow.down list.bullet line.3.horizontal.decrease.circle",
    "Settings": "gearshape gear", "Lock": "lock lock.fill", "CheckCircle": "checkmark.circle.fill", "Cancel": "xmark.circle.fill",
    "Alert": "exclamationmark.circle.fill exclamationmark.octagon.fill exclamationmark.shield externaldrive.badge.exclamationmark", "Chevron": "chevron.right", "Check": "checkmark",
    "File": "doc doc.text doc.fill doc.text.fill", "Key": "key key.fill key.horizontal key.horizontal.fill person.badge.key.fill key.viewfinder", "Edit": "pencil square.and.pencil", "Archive": "archivebox externaldrive",
    "OpenInNew": "arrow.up.right.square safari", "Recent": "clock clock.arrow.circlepath externaldrive.badge.timemachine", "Help": "questionmark.circle questionmark.circle.fill",
    "Gallery": "photo photo.on.rectangle.angled", "CreditCard": "creditcard", "IdCard": "person.text.rectangle", "Wifi": "wifi wifi.exclamationmark", "Note": "note.text text.quote square.text.square", "Terminal": "terminal chevron.left.forwardslash.chevron.right",
    "Download": "arrow.down tray.and.arrow.down.fill", "Folder": "folder folder.fill", "NewFolder": "folder.badge.plus", "Shuffle": "wand.and.stars arrow.clockwise exclamationmark.arrow.triangle.2.circlepath",
    "Warning": "exclamationmark.triangle exclamationmark.triangle.fill", "Phone": "iphone", "Computer": "laptopcomputer laptopcomputer.and.iphone desktopcomputer", "Delete": "trash trash.fill"}
OWN = {     # on a grid of 24
    "book": "M18,2H6c-1.1,0 -2,0.9 -2,2v16c0,1.1 0.9,2 2,2h12c1.1,0 2,-0.9 2,-2V4c0,-1.1 -0.9,-2 -2,-2zM6,4h5v8l-2.5,-1.5L6,12V4z",
    "tablecells": "M20,4H4c-1.1,0 -2,0.9 -2,2v12c0,1.1 0.9,2 2,2h16c1.1,0 2,-0.9 2,-2V6c0,-1.1 -0.9,-2 -2,-2zM8,18H4v-3h4v3zM8,13H4v-3h4v3zM14,18h-4v-3h4v3zM14,13h-4v-3h4v3zM20,18h-4v-3h4v3zM20,13h-4v-3h4v3z",
    "ellipsis": "M6,10a2,2 0 1,0 0,4a2,2 0 1,0 0,-4zM12,10a2,2 0 1,0 0,4a2,2 0 1,0 0,-4zM18,10a2,2 0 1,0 0,4a2,2 0 1,0 0,-4z",
    "minus": "M19,13H5v-2h14v2z", "chevron.down": "M7.41,8.59L12,13.17l4.59,-4.58L18,10l-6,6 -6,-6z", "chevron.up": "M7.41,15.41L12,10.83l4.59,4.58L18,14l-6,-6 -6,6z",
    "chevron.up.chevron.down": "M12,5.83L15.17,9l1.41,-1.41L12,3 7.41,7.59 8.83,9 12,5.83zM12,18.17L8.83,15l-1.41,1.41L12,21l4.59,-4.59L15.17,15 12,18.17z",
    "circle.fill": "M12,4a8,8 0 1,0 0,16a8,8 0 1,0 0,-16z", "square.and.arrow.up": "M11,16h2V7.83l2.59,2.58L17,9l-5,-5 -5,5 1.41,1.41L11,7.83zM5,18h14v2H5z",
    "ellipsis.circle": "M12,2a10,10 0 1,0 0,20a10,10 0 1,0 0,-20zM7,13.5a1.5,1.5 0 1,1 0,-3a1.5,1.5 0 1,1 0,3zM12,13.5a1.5,1.5 0 1,1 0,-3a1.5,1.5 0 1,1 0,3zM17,13.5a1.5,1.5 0 1,1 0,-3a1.5,1.5 0 1,1 0,3z",
    "lock.open": "M18,8h-9V6a3,3 0 0,1 5.8,-1l1.9,-0.7A5,5 0 0,0 7,6v2H6a2,2 0 0,0 -2,2v10a2,2 0 0,0 2,2h12a2,2 0 0,0 2,-2V10a2,2 0 0,0 -2,-2zM12,17a2,2 0 1,1 0,-4a2,2 0 1,1 0,4z",
    "checkmark.shield": "M12,1L3,5v6c0,5.55 3.84,10.74 9,12 5.16,-1.26 9,-6.45 9,-12V5l-9,-4zM10,17l-4,-4 1.41,-1.41L10,14.17l6.59,-6.59L18,9l-8,8z",
    "shield.lefthalf.filled": "M12,1L3,5v6c0,5.55 3.84,10.74 9,12 5.16,-1.26 9,-6.45 9,-12V5l-9,-4zM12,11.99h7c-0.53,4.12 -3.28,7.79 -7,8.94V3.18l7,3.11v5.7z",
    "person.2": "M9,12a4,4 0 1,0 0,-8a4,4 0 1,0 0,8zM9,14c-2.67,0 -8,1.34 -8,4v2h16v-2c0,-2.66 -5.33,-4 -8,-4zM16,12a4,4 0 0,0 0,-8c-0.5,0 -0.9,0.1 -1.3,0.2a6,6 0 0,1 0,7.6c0.4,0.1 0.8,0.2 1.3,0.2zM17,14.1c1.2,0.9 2,2.1 2,3.9v2h4v-2c0,-2.1 -3.2,-3.4 -6,-3.9z",
    "moon.zzz": "M12,3a9,9 0 1,0 9,9c0,-0.46 -0.04,-0.92 -0.1,-1.36a5.39,5.39 0 0,1 -4.4,2.26 5.4,5.4 0 0,1 -3.14,-9.8C12.92,3.04 12.46,3 12,3z",
    "number.circle": "M12,2a10,10 0 1,0 0,20a10,10 0 1,0 0,-20zM13,17h-2V9H9V7h4v10z"}
OWN |= {"lock.open.fill": OWN["lock.open"], "person.2.fill": OWN["person.2"], "chevron.down.square.fill": OWN["chevron.down"], "externaldrive.badge.checkmark": OWN["checkmark.shield"]}
OWN |= {    # Material's own, of those that today's app has no use for
    "camera": "M12,8.8a3.2,3.2 0 1,0 0,6.4a3.2,3.2 0 1,0 0,-6.4zM9,2L7.17,4H4C2.9,4 2,4.9 2,6v12c0,1.1 0.9,2 2,2h16c1.1,0 2,-0.9 2,-2V6c0,-1.1 -0.9,-2 -2,-2h-3.17L15,2H9zM12,17c-2.76,0 -5,-2.24 -5,-5s2.24,-5 5,-5 5,2.24 5,5 -2.24,5 -5,5z",
    "keyboard": "M20,5H4c-1.1,0 -1.99,0.9 -1.99,2L2,17c0,1.1 0.9,2 2,2h16c1.1,0 2,-0.9 2,-2V7c0,-1.1 -0.9,-2 -2,-2zM11,8h2v2h-2V8zM11,11h2v2h-2v-2zM8,8h2v2H8V8zM8,11h2v2H8v-2zM7,13H5v-2h2v2zM7,10H5V8h2v2zM16,17H8v-2h8v2zM16,13h-2v-2h2v2zM16,10h-2V8h2v2zM19,13h-2v-2h2v2zM19,10h-2V8h2v2z",
    "bold": "M15.6,10.79c0.97,-0.67 1.65,-1.77 1.65,-2.79 0,-2.26 -1.75,-4 -4,-4H7v14h7.04c2.09,0 3.71,-1.7 3.71,-3.79 0,-1.52 -0.86,-2.82 -2.15,-3.42zM10,6.5h3c0.83,0 1.5,0.67 1.5,1.5s-0.67,1.5 -1.5,1.5h-3v-3zM13.5,15.5H10v-3h3.5c0.83,0 1.5,0.67 1.5,1.5s-0.67,1.5 -1.5,1.5z",
    "italic": "M10,4v3h2.21l-3.42,8H6v3h8v-3h-2.21l3.42,-8H18V4z", "strikethrough": "M10,19h4v-3h-4v3zM5,4v3h5v3h4V7h5V4H5zM3,14h18v-2H3v2z",
    "link": "M3.9,12c0,-1.71 1.39,-3.1 3.1,-3.1h4V7H7c-2.76,0 -5,2.24 -5,5s2.24,5 5,5h4v-1.9H7c-1.71,0 -3.1,-1.39 -3.1,-3.1zM8,13h8v-2H8v2zM17,7h-4v1.9h4c1.71,0 3.1,1.39 3.1,3.1s-1.39,3.1 -3.1,3.1h-4V17h4c2.76,0 5,-2.24 5,-5s-2.24,-5 -5,-5z",
    "list.number": "M2,17h2v0.5H3v1h1v0.5H2v1h3v-4H2v1zM3,8h1V4H2v1h1v3zM2,11h1.8L2,13.1v0.9h3v-1H3.2L5,10.9V10H2v1zM7,5v2h14V5H7zM7,19h14v-2H7v2zM7,13h14v-2H7v2z",
    "checklist": "M22,7h-9v2h9V7zM22,15h-9v2h9V15zM5.54,11L2,7.46l1.41,-1.41l2.12,2.12l4.24,-4.24l1.41,1.41L5.54,11zM5.54,19L2,15.46l1.41,-1.41l2.12,2.12l4.24,-4.24l1.41,1.41L5.54,19z",
    "textformat.size": "M9,4v3h5v12h3V7h5V4H9zM3,12h3v7h3v-7h3V9H3v3z", "stop": "M6,6h12v12H6z",
    "tag": "M17.63,5.84C17.27,5.33 16.67,5 16,5L5,5.01C3.9,5.01 3,5.9 3,7v10c0,1.1 0.9,1.99 2,1.99L16,19c0.67,0 1.27,-0.33 1.63,-0.84L22,12l-4.37,-6.16z",
    "hand.raised": "M12,2C6.48,2 2,6.48 2,12s4.48,10 10,10 10,-4.48 10,-10S17.52,2 12,2zM4,12c0,-4.42 3.58,-8 8,-8 1.85,0 3.55,0.63 4.9,1.69L5.69,16.9C4.63,15.55 4,13.85 4,12zM12,20c-1.85,0 -3.55,-0.63 -4.9,-1.69L18.31,7.1C19.37,8.45 20,10.15 20,12c0,4.42 -3.58,8 -8,8z",
    "puzzlepiece.extension": "M20.5,11H19V7c0,-1.1 -0.9,-2 -2,-2h-4V3.5C13,2.12 11.88,1 10.5,1S8,2.12 8,3.5V5H4c-1.1,0 -1.99,0.9 -1.99,2v3.8H3.5c1.49,0 2.7,1.21 2.7,2.7s-1.21,2.7 -2.7,2.7H2V20c0,1.1 0.9,2 2,2h3.8v-1.5c0,-1.49 1.21,-2.7 2.7,-2.7 1.49,0 2.7,1.21 2.7,2.7V22H17c1.1,0 2,-0.9 2,-2v-4h1.5c1.38,0 2.5,-1.12 2.5,-2.5S21.88,11 20.5,11z",
    "1.circle": OWN["number.circle"], "2.circle": "M12,2a10,10 0 1,0 0,20a10,10 0 1,0 0,-20zM15,9a2,2 0 0,0 -2,-2H9v2h4v2h-2a2,2 0 0,0 -2,2v4h6v-2h-4v-2h2a2,2 0 0,0 2,-2V9z"}
# The information, checklist and time-code marks shared with the desktop.
OWN |= {
    "info.circle": "M2,12a10,10 0 1,0 20,0a10,10 0 1,0 -20,0zM4,12a8,8 0 1,0 16,0a8,8 0 1,0 -16,0zM10.7,7.5a1.3,1.3 0 1,0 2.6,0a1.3,1.3 0 1,0 -2.6,0zM10.9,10.3h2.2v7.2h-2.2z",
    "checkmark.square.fill": "M5,2H19a3,3 0 0,1 3,3V19a3,3 0 0,1 -3,3H5a3,3 0 0,1 -3,-3V5a3,3 0 0,1 3,-3zM5.5,12l1.6,-1.6 3.3,3.3 6.5,-6.5 1.6,1.6 -8.1,8.1z",
    "clock.badge.checkmark": "M11.5,20A9,9 0 1,1 20,11.5L18,11.25A7,7 0 1,0 11.25,18zM10,5.7h2v4.9l2.6,1.6 -1.1,1.7 -3.5,-2.2zM12.8,17.8a5,5 0 1,0 10,0a5,5 0 1,0 -10,0zM14.3,17.8l1.1,-1.1 1.7,1.7 3,-3 1.1,1.1 -4.1,4.1z",
}
# Compact toolbar overflow and the light appearance of the wand.
OWN |= {
    "chevron.right.2": (
        "M3.5,5.8Q2.6,4.9 3.5,4Q4.4,3.1 5.3,4L12.4,11.1Q13.3,12 12.4,12.9L5.3,20Q4.4,20.9 3.5,20"
        "Q2.6,19.1 3.5,18.2L9.7,12Z"
        "M11.5,5.8Q10.6,4.9 11.5,4Q12.4,3.1 13.3,4L20.4,11.1Q21.3,12 20.4,12.9L13.3,20Q12.4,20.9 11.5,20"
        "Q10.6,19.1 11.5,18.2L17.7,12Z"
    ),
    "wand.and.stars.inverse": (
        "M2,18L15,5L19,9L6,22ZM12,10.5L13.5,12L16.5,9L15,7.5Z"
        "M6,2L7.2,5.8L11,7L7.2,8.2L6,12L4.8,8.2L1,7L4.8,5.8Z"
        "M18,13L19,16L22,17L19,18L18,21L17,18L14,17L17,16Z"
        "M20,1L20.8,3.2L23,4L20.8,4.8L20,7L19.2,4.8L17,4L19.2,3.2Z"
    ),
}
# The marks that the screens of 29 December name.
OWN |= {
    "minus.circle": "M12,2a10,10 0 1,0 0,20a10,10 0 1,0 0,-20zM12,4a8,8 0 1,0 0,16a8,8 0 1,0 0,-16zM7,11h10v2H7z",
    "plus.circle": "M12,2a10,10 0 1,0 0,20a10,10 0 1,0 0,-20zM12,4a8,8 0 1,0 0,16a8,8 0 1,0 0,-16zM11,7h2v4h4v2h-4v4h-2v-4H7v-2h4z",
    "line.3.horizontal.decrease.circle.fill": "M12,2a10,10 0 1,0 0,20a10,10 0 1,0 0,-20zM6,8h12v2H6zM8,11.5h8v2H8zM10,15h4v2h-4z",
    "number.square": "M3,3h18v18H3zM5,5h14v14H5zM13,17h-2V9H9V7h4z",
    "creditcard.fill": "M20,4H4c-1.11,0 -1.99,0.89 -1.99,2L2,18c0,1.11 0.89,2 2,2h16c1.11,0 2,-0.89 2,-2V6c0,-1.11 -0.89,-2 -2,-2zM2,8h20v3H2z",
    "tag.slash": "M17.63,5.84C17.27,5.33 16.67,5 16,5L5,5.01C3.9,5.01 3,5.9 3,7v10c0,1.1 0.9,1.99 2,1.99L16,19c0.67,0 1.27,-0.33 1.63,-0.84L22,12l-4.37,-6.16zM3.4,3.6L4.8,2.2L21.4,18.8L20,20.2z",
}
# Vulti's mark, on a grid of 100: VultiMark of the app's Screens.kt, its keyhole cut out.
MARK = "M50,10L84,22L84,46C84,68 70,84 50,92C30,84 16,68 16,46L16,22zM50,40a8,8 0 0,0 -4.6,14.55L43.5,68L56.5,68L54.6,54.55A8,8 0 0,0 50,40z"

def put(name, size, paths):
    body = "\n".join(f'    <path android:fillColor="#FF000000" android:fillType="evenOdd" android:pathData="{p}"/>' for p in paths)
    (out / f"symbol_{name.replace('.', '_')}.xml").write_text(f'<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="24dp" android:height="24dp"\n'
        f'    android:viewportWidth="{size}" android:viewportHeight="{size}">\n{body}\n</vector>\n')

for icon, names in SAME.items():
    for name in names.split(): put(name, 24, HAS[icon])
for name, path in OWN.items(): put(name, 24, [path])
put("lock.shield.fill", 100, [MARK])
print(len(list(out.glob("symbol_*.xml"))), "symbols")
