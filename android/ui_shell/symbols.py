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
    "File": "doc doc.text doc.fill doc.text.fill", "Key": "key key.fill key.horizontal key.horizontal.fill person.badge.key.fill", "Edit": "pencil square.and.pencil", "Archive": "archivebox externaldrive",
    "OpenInNew": "arrow.up.right.square safari", "Recent": "clock clock.arrow.circlepath externaldrive.badge.timemachine", "Help": "questionmark.circle questionmark.circle.fill",
    "Gallery": "photo photo.on.rectangle.angled", "CreditCard": "creditcard", "IdCard": "person.text.rectangle", "Wifi": "wifi wifi.exclamationmark", "Note": "note.text text.quote", "Terminal": "terminal chevron.left.forwardslash.chevron.right",
    "Download": "arrow.down tray.and.arrow.down.fill", "Folder": "folder folder.fill", "NewFolder": "folder.badge.plus", "Shuffle": "wand.and.stars arrow.clockwise exclamationmark.arrow.triangle.2.circlepath",
    "Warning": "exclamationmark.triangle exclamationmark.triangle.fill", "Phone": "iphone", "Computer": "laptopcomputer laptopcomputer.and.iphone desktopcomputer", "Delete": "trash trash.fill"}
OWN = {     # on a grid of 24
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
