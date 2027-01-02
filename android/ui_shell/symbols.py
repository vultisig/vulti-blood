#!/usr/bin/env python3
"""symbols.py ICONS.kt OUT       res/drawable for the names of symbols that blood/ui_app's screens draw.

The screens name Apple's symbols. On Android each is the icon that today's app has for the same thing (Material's, from its Icons.kt), or one drawn here where
it has none. A name that is missing here is drawn as the toolkit's letter or dot. The toolkit finds `lock.fill` as the drawable `symbol_lock_fill`."""
import re, sys
from pathlib import Path

SAME = {
    "Watch": "applewatch", "QrCode": "qrcode", "QrScan": "qrcode.viewfinder", "Add": "plus", "Back": "chevron.left", "Close": "xmark", "Search": "magnifyingglass",
    "Copy": "doc.on.doc square.on.square", "Visibility": "eye", "VisibilityOff": "eye.slash", "Inbox": "tray tray.full", "Sort": "arrow.up.arrow.down line.3.horizontal.decrease.circle",
    "Settings": "gearshape gear", "Lock": "lock lock.fill", "CheckCircle": "checkmark.circle.fill", "Cancel": "xmark.circle.fill",
    "Alert": "exclamationmark.circle.fill exclamationmark.octagon.fill exclamationmark.shield externaldrive.badge.exclamationmark", "Chevron": "chevron.right", "Check": "checkmark",
    "File": "doc doc.text doc.fill doc.text.fill", "Key": "key key.fill key.horizontal key.horizontal.fill person.badge.key.fill key.viewfinder", "Edit": "pencil square.and.pencil", "Archive": "archivebox externaldrive",
    "OpenInNew": "arrow.up.right.square safari", "Recent": "clock clock.arrow.circlepath externaldrive.badge.timemachine", "Help": "questionmark.circle questionmark.circle.fill",
    "Gallery": "photo photo.on.rectangle.angled", "CreditCard": "creditcard", "IdCard": "person.text.rectangle", "Wifi": "wifi wifi.exclamationmark", "Note": "note.text square.text.square", "Terminal": "terminal",
    "Download": "arrow.down tray.and.arrow.down.fill", "Folder": "folder folder.fill", "NewFolder": "folder.badge.plus", "Shuffle": "wand.and.stars arrow.clockwise exclamationmark.arrow.triangle.2.circlepath",
    "Warning": "exclamationmark.triangle exclamationmark.triangle.fill", "Phone": "iphone", "Computer": "laptopcomputer laptopcomputer.and.iphone desktopcomputer", "Delete": "trash trash.fill"}
OWN = {     # on a grid of 24
    "doc.viewfinder": "M2,9V5Q2,2 5,2H9V4H5Q4,4 4,5V9ZM15,2H19Q22,2 22,5V9H20V5Q20,4 19,4H15ZM22,15V19Q22,22 19,22H15V20H19Q20,20 20,19V15ZM9,22H5Q2,22 2,19V15H4V19Q4,20 5,20H9ZM7,6H17V18H7ZM9,8V10H15V8ZM9,12V14H15V12Z",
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
    # A note's list, quote and code: Material's format_list_bulleted, format_quote and code.
    "list.bullet": "M4,10.5c-0.83,0 -1.5,0.67 -1.5,1.5s0.67,1.5 1.5,1.5 1.5,-0.67 1.5,-1.5 -0.67,-1.5 -1.5,-1.5zM4,4.5c-0.83,0 -1.5,0.67 -1.5,1.5S3.17,7.5 4,7.5 5.5,6.83 5.5,6 4.83,4.5 4,4.5zM4,16.5c-0.83,0 -1.5,0.67 -1.5,1.5s0.67,1.5 1.5,1.5 1.5,-0.67 1.5,-1.5 -0.67,-1.5 -1.5,-1.5zM7,19h14v-2H7v2zM7,13h14v-2H7v2zM7,5v2h14V5H7z",
    "text.quote": "M6,17h3l2,-4V7H5v6h3zM14,17h3l2,-4V7h-6v6h3z",
    "chevron.left.forwardslash.chevron.right": "M9.4,16.6L4.8,12l4.6,-4.6L8,6l-6,6 6,6 1.4,-1.4zM14.6,16.6l4.6,-4.6 -4.6,-4.6L16,6l6,6 -6,6 -1.4,-1.4z",
    "textformat.size": "M9,4v3h5v12h3V7h5V4H9zM3,12h3v7h3v-7h3V9H3v3z", "stop": "M6,6h12v12H6z",
    "tag": "M17.63,5.84C17.27,5.33 16.67,5 16,5L5,5.01C3.9,5.01 3,5.9 3,7v10c0,1.1 0.9,1.99 2,1.99L16,19c0.67,0 1.27,-0.33 1.63,-0.84L22,12l-4.37,-6.16z",
    "hand.raised": "M12,2C6.48,2 2,6.48 2,12s4.48,10 10,10 10,-4.48 10,-10S17.52,2 12,2zM4,12c0,-4.42 3.58,-8 8,-8 1.85,0 3.55,0.63 4.9,1.69L5.69,16.9C4.63,15.55 4,13.85 4,12zM12,20c-1.85,0 -3.55,-0.63 -4.9,-1.69L18.31,7.1C19.37,8.45 20,10.15 20,12c0,4.42 -3.58,8 -8,8z",
    "puzzlepiece.extension": "M20.5,11H19V7c0,-1.1 -0.9,-2 -2,-2h-4V3.5C13,2.12 11.88,1 10.5,1S8,2.12 8,3.5V5H4c-1.1,0 -1.99,0.9 -1.99,2v3.8H3.5c1.49,0 2.7,1.21 2.7,2.7s-1.21,2.7 -2.7,2.7H2V20c0,1.1 0.9,2 2,2h3.8v-1.5c0,-1.49 1.21,-2.7 2.7,-2.7 1.49,0 2.7,1.21 2.7,2.7V22H17c1.1,0 2,-0.9 2,-2v-4h1.5c1.38,0 2.5,-1.12 2.5,-2.5S21.88,11 20.5,11z",
    "1.circle": OWN["number.circle"], "2.circle": "M12,2a10,10 0 1,0 0,20a10,10 0 1,0 0,-20zM15,9a2,2 0 0,0 -2,-2H9v2h4v2h-2a2,2 0 0,0 -2,2v4h6v-2h-4v-2h2a2,2 0 0,0 2,-2V9z"}
# The help sheets draw it on every system but iOS: the shape that the desktops have for it.
OWN |= {"touchid": OWN["checkmark.shield"]}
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
# Original paths for the Login, Import and Photos menu items and the opening illustration.
OWN |= {
    "person.badge.key": (
        "M8,3a4,4 0 1,0 0,8a4,4 0 1,0 0,-8z"
        "M1,20v-2a6,6 0 0,1 6,-6h2q1.5,0 2.6,0.6A6,6 0 0,0 11.5,20Z"
        "M19.45,15H23v4h-2v-2h-1.55A4,4 0 1,1 19.45,15Z"
        "M15.6,14.4a1.6,1.6 0 1,0 0,3.2a1.6,1.6 0 1,0 0,-3.2z"
    ),
    "square.and.arrow.down": "M11,2H13V12L17,8L18.5,9.5L12,16L5.5,9.5L7,8L11,12Z"
        "M3,11H5V19H19V11H21V19Q21,21 19,21H5Q3,21 3,19Z",
    "photo.on.rectangle": (
        "M2,7H4V19H18V21H4Q2,21 2,19Z"
        "M8,3H20Q22,3 22,5V15Q22,17 20,17H8Q6,17 6,15V5Q6,3 8,3Z"
        "M8,5H20V13L16,9L12,13L10.5,11.5L8,14Z"
        "M11,6.5a1.5,1.5 0 1,0 0,3a1.5,1.5 0 1,0 0,-3z"
    ),
    "number": (
        "M9,3H11.3L10.3,8H15L16,3H18.3L17.3,8H22V10.2H16.86L16.14,13.8H21V16H15.7L14.7,21H12.4L13.4,16H8.7L7.7,21H5.4L6.4,16H2V13.8H6.84L7.56,10.2H3V8H8Z"
        "M9.86,10.2L9.14,13.8H13.84L14.56,10.2Z"
    ),
    "faceid": (
        "M2,9V6Q2,2 6,2H9V4H6Q4,4 4,6V9ZM15,2H18Q22,2 22,6V9H20V6Q20,4 18,4H15Z"
        "M22,15V18Q22,22 18,22H15V20H18Q20,20 20,18V15ZM9,22H6Q2,22 2,18V15H4V18Q4,20 6,20H9Z"
        "M7,8H9V11H7ZM15,8H17V11H15ZM11,9H13V14H10V12.5H11Z"
        "M7,15L8.4,13.8Q12,17.8 15.6,13.8L17,15Q12,21 7,15Z"
    ),
}
# Filled and outlined menu states.
OWN |= {
    "creditcard.fill": (
        "M2,6Q2,4 4,4H20Q22,4 22,6V8H2Z"
        "M2,10H22V18Q22,20 20,20H4Q2,20 2,18ZM5,14H11V16H5Z"
    ),
    "line.3.horizontal.decrease.circle.fill": (
        "M12,1A11,11 0 1,0 12,23A11,11 0 1,0 12,1Z"
        "M5,7H19V9H5ZM7,11H17V13H7ZM10,15H14V17H10Z"
    ),
    "minus.circle": "M12,1A11,11 0 1,0 12,23A11,11 0 1,0 12,1ZM12,3.2A8.8,8.8 0 1,0 12,20.8A8.8,8.8 0 1,0 12,3.2ZM6,11H18V13H6Z",
    "plus.circle": "M12,1A11,11 0 1,0 12,23A11,11 0 1,0 12,1ZM12,3.2A8.8,8.8 0 1,0 12,20.8A8.8,8.8 0 1,0 12,3.2Z"
        "M11,6H13V11H18V13H13V18H11V13H6V11H11Z",
    "number.square": (
        "M2,5Q2,2 5,2H19Q22,2 22,5V19Q22,22 19,22H5Q2,22 2,19ZM4,5V19Q4,20 5,20H19Q20,20 20,19V5Q20,4 19,4H5Q4,4 4,5Z"
        "M10,6H12L11.5,9H14L14.5,6H16.5L16,9H18V11H15.65L15.35,13H17.5V15H15L14.5,18H12.5L13,15H10.5L10,18H8L8.5,15H6V13H8.85L9.15,11H6.5V9H9.5Z"
        "M11.15,11L10.85,13H13.35L13.65,11Z"
    ),
    "tag.slash": (
        "M2,3.5L3.5,2L22,20.5L20.5,22Z"
        "M6.5,2H13L22,11L17.8,15.2L16.3,13.7L19,11L12,4H8.5Z"
        "M2,6.5L4,8.5V12L11,19L13.7,16.3L15.2,17.8L11,22L2,13Z"
    ),
}
# Menu choices returned by the factor, label, sort and kind helpers.
OWN |= {
    "message": "M12,2C5,2 1,6 1,11Q1,16 6,18L4,23L12,20C19,20 23,16 23,11S19,2 12,2Z"
        "M12,4C18,4 21,7 21,11S18,18 12,18H11L8,19L9,17Q3,15 3,11C3,7 6,4 12,4Z",
    "envelope": "M3,4H21Q23,4 23,6V18Q23,20 21,20H3Q1,20 1,18V6Q1,4 3,4Z"
        "M4,6H20L12,12ZM3,8L12,14.7L21,8V18H3Z",
    "phone": "M3,2H8L10,8L7,10Q9,15 14,17L16,14L22,16V21Q22,23 19,22C10,21 3,14 2,5Q1,2 3,2Z",
    "airplane": "M11,4Q12,-1 13,4L13.5,9L23,14V16L13.5,13L13,19L16,21V23L12,22L8,23V21L11,19L10.5,13L1,16V14L10.5,9Z",
    "bag": "M7,7C7,0 17,0 17,7H21L22,22H2L3,7ZM9,7C9,2.5 15,2.5 15,7ZM5,9H7V12H9V9H15V12H17V9H19L19.8,20H4.2Z",
    "banknote": "M1,5H23V19H1ZM3,7H21V17H3ZM12,8A4,4 0 1,0 12,16A4,4 0 1,0 12,8ZM5,11H7V13H5ZM17,11H19V13H17Z",
    "briefcase": "M2,6H8V2H16V6H22Q23,6 23,7V20Q23,21 22,21H2Q1,21 1,20V7Q1,6 2,6Z"
        "M10,4H14V6H10ZM3,8H21V11H3ZM3,13H10V15H14V13H21V19H3Z",
    "building.columns": "M1,7L12,1L23,7V9H1ZM4,10H7V18H4ZM10.5,10H13.5V18H10.5ZM17,10H20V18H17ZM2,19H22V22H2Z",
    "graduationcap": "M0.5,8L12,3L23.5,8L12,13ZM5,12L12,15L19,12V18Q12,23 5,18ZM21,11L23,10V18H21Z",
    "heart": "M12,6C7,-1 0,4 1.5,10C2,14 8,19 12,22C16,19 22,14 22.5,10C24,4 17,-1 12,6Z",
    "house": "M1,11L12,1L23,11L21.5,12.5L20,11V22H14V15H10V22H4V11L2.5,12.5ZM6,9V20H8V13H16V20H18V9L12,4Z",
    "play.rectangle": "M4,4H20Q23,4 23,7V17Q23,20 20,20H4Q1,20 1,17V7Q1,4 4,4ZM3,6H21V18H3ZM10,8L16,12L10,16Z",
    "abc": "M1,9H7V17H1V12H5V11H1ZM3,14H5V15H3ZM9,5H11V9H15V17H9ZM11,11H13V15H11ZM17,9H23V11H19V15H23V17H17Z",
    "calendar": "M2,4H6V1H8V4H16V1H18V4H22V22H2ZM4,9H20V20H4ZM6,11H9V14H6ZM11,11H14V14H11ZM6,16H9V18H6Z",
    "person": "M12,2A4.5,4.5 0 1,0 12,11A4.5,4.5 0 1,0 12,2ZM3,21C3,10 21,10 21,21Q21,22 20,22H4Q3,22 3,21Z",
    "lock.shield": "M12,1L21,4V11Q21,19 12,23Q3,19 3,11V4ZM12,3L5,5.5V11Q5,18 12,21Q19,18 19,11V5.5Z"
        "M8,10H9V9C9,5 15,5 15,9V10H16V16H8ZM11,10H13V9C13,7.5 11,7.5 11,9Z",
    "square.grid.2x2": "M2,2H11V11H2ZM4,4H9V9H4ZM13,2H22V11H13ZM15,4H20V9H15Z"
        "M2,13H11V22H2ZM4,15H9V20H4ZM13,13H22V22H13ZM15,15H20V20H15Z",
}

# Payment networks use the same letter marks on all three non-Apple hosts.
TILE = "M6,2H18Q22,2 22,6V18Q22,22 18,22H6Q2,22 2,18V6Q2,2 6,2Z"
LETTER_D = "M7.5,6H11.5C19.5,6 19.5,18 11.5,18H7.5ZM10,8.4V15.6H11.5C16.1,15.6 16.1,8.4 11.5,8.4Z"
OWN.update({
    "v.square.fill": TILE + "M5.5,6H8.4L12,15L15.6,6H18.5L13.5,18H10.5Z",
    "m.square.fill": TILE + "M5.5,18V6H8.3L12,12L15.7,6H18.5V18H16V10.2L12.6,15.7H11.4L8,10.2V18Z",
    "a.square.fill": TILE + "M5.5,18L10.6,6H13.4L18.5,18H15.7L14.7,15.4H9.3L8.3,18ZM10.2,13.2H13.8L12,8.8Z",
    "d.square.fill": TILE + LETTER_D,
    "d.circle.fill": "M12,1.5A10.5,10.5 0 1,0 12,22.5A10.5,10.5 0 1,0 12,1.5Z" + LETTER_D,
    "u.square.fill": TILE + "M6.6,6H9.2V13C9.2,17 14.8,17 14.8,13V6H17.4V13C17.4,20 6.6,20 6.6,13Z",
    "j.square.fill": TILE + "M9,6H16.5V13.6C16.5,19.8 7,20 7,13.8H9.6C9.6,16.9 13.9,16.9 13.9,13.5V8.4H9Z",
    "externaldrive.fill": "M5,4H19L23,14H1ZM1,15.5H23V19Q23,21 21,21H3Q1,21 1,19Z"
        "M16,17H18V19H16ZM19.5,17H21V19H19.5Z",
    "photo.fill": "M4,3H20Q22,3 22,5V19Q22,21 20,21H4Q2,21 2,19V5Q2,3 4,3Z"
        "M4,18L8.5,12L11.5,15L15.5,9L20,18ZM7,6A2,2 0 1,0 7,10A2,2 0 1,0 7,6Z",
    "printer.fill": "M6,2H18V6H6ZM4,7H20Q22,7 22,9V17H19V13H5V17H2V9Q2,7 4,7Z"
        "M17,9H20V11H17ZM6,14H18V22H6ZM8,16H16V17.3H8ZM8,19H14V20.3H8Z",
    "person.2.slash": "M1,3L2.5,1.5L23,22L21.5,23.5ZM6,3.2C10,0.8 14,4 11.5,8.7Z"
        "M4.7,9L8,12.3C6,12.3 4.7,10.8 4.7,9ZM1,20Q1,13.6 8,13.6H9.3L15.7,20Z"
        "M16.8,4A3,3 0 1,0 16.8,10A3,3 0 1,0 16.8,4ZM15.5,12.7Q23,11.7 23,19.3Z",
    "theatermasks": "M1,4Q6,6.5 11,4V11Q11,16 6,18Q1,16 1,11Z"
        "M2.5,6Q6,7.6 9.5,6V11Q9.5,14.6 6,16.3Q2.5,14.6 2.5,11Z"
        "M3.3,8.5L5.3,9V10.3H3.3ZM6.7,9L8.7,8.5V10.3H6.7ZM3.7,11.7Q6,13.3 8.3,11.7Q6,16.5 3.7,11.7Z"
        "M12.5,7Q17.8,9.5 23,7V14Q23,19 17.8,21Q12.5,19 12.5,14Z"
        "M14,9Q17.8,10.6 21.5,9V14Q21.5,17.6 17.8,19.3Q14,17.6 14,14Z"
        "M15,11.6H17V13L15,13.6ZM18.5,11.6H20.5V13.6L18.5,13ZM15.5,17.3Q17.8,12 20,17.3Q17.8,15.4 15.5,17.3Z",
    "theatermasks.fill": "M1,4Q6,6.5 11,4V11Q11,16 6,18Q1,16 1,11Z"
        "M2.5,8L5,8.6V10H2.5ZM7,8.6L9.5,8V10H7ZM3,12Q6,14 9,12Q6,18 3,12Z"
        "M12.5,7Q17.8,9.5 23,7V14Q23,19 17.8,21Q12.5,19 12.5,14Z"
        "M14,11.5H16.5V13L14,13.6ZM19,11.5H21.5V13.6L19,13ZM14.8,18Q17.8,12.5 20.8,18Q17.8,16 14.8,18Z",
})

# Vulti's mark, on a grid of 100: VultiMark of the app's Screens.kt, its keyhole cut out.
MARK = "M50,10L84,22L84,46C84,68 70,84 50,92C30,84 16,68 16,46L16,22zM50,40a8,8 0 0,0 -4.6,14.55L43.5,68L56.5,68L54.6,54.55A8,8 0 0,0 50,40z"

def catalog():
    """Each Blood symbol and the local icon or paths supplying it."""
    for icon, names in SAME.items():
        for name in names.split():
            yield name, 24, icon
    for name, path in OWN.items():
        yield name, 24, [path]
    yield "lock.shield.fill", 100, [MARK]


def put(out, name, size, paths):
    body = "\n".join(f'    <path android:fillColor="#FF000000" android:fillType="evenOdd" android:pathData="{p}"/>' for p in paths)
    (out / f"symbol_{name.replace('.', '_')}.xml").write_text(f'<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="24dp" android:height="24dp"\n'
        f'    android:viewportWidth="{size}" android:viewportHeight="{size}">\n{body}\n</vector>\n')


if __name__ == "__main__":
    kt = Path(sys.argv[1]).read_text(); out = Path(sys.argv[2]); out.mkdir(parents=True, exist_ok=True)
    HAS = {m[1]: re.findall(r'"(M[^"]*)"', m[2]) for m in re.finditer(r'val (\w+) = icon\("\w+",\s*((?:"[^"]*",?\s*)+)\)', kt)}
    for name, size, source in catalog():
        put(out, name, size, HAS[source] if isinstance(source, str) else source)
    print(len(list(out.glob("symbol_*.xml"))), "symbols")
