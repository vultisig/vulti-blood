#!/usr/bin/env python3
"""The watch app in the Blood apps' red, logo and screen (the owner: "use a red logo for the blood apps, not gold, with red UI style").

    red.py put ROOT APP RES     the red launcher icon of ROOT/android/ui_shell into RES, a resource folder that the build lays over the app's own; and
                                in APP, the build's own copy of the released app, its six colours and the version's text, in one file
    red.py look FILE.apk        no gold left in the package and the red there, or it ends with 1

The six are the Blood app's dark ones (blood/ui_app/screens/look.blood). The shield on the watch's first screen takes the first or the fourth."""
import subprocess, sys, zipfile
from pathlib import Path
SCREEN = "android/watch/src/main/java/com/vulti/watch/WatchActivity.kt"
COLOURS = [("Gold", 0xE9C088, 0xFF4A55), ("OnGold", 0x563B0F, 0x26000A), ("Ink", 0xF3E3D1, 0xEFD5D7), ("Soft", 0xB7A998, 0xB39C9E), ("Raised", 0x2D2419, 0x251617),
           ("Bad", 0xF97758, 0xF0A0F5)]                       # an error is not the red of all else, as in the Blood app
ICON = [0xF23047, 0xB31229, 0xFFF7F7]
WAS = [0xF0C180, 0x7D581D, 0x563B0F, 0xFFF8F2]                # the released icon's gold, and its shield
def no(s): sys.exit(f"red: {s}")
# Under the released name the watch app is the released one, its gold and its icon: then only the version's text is ours.
GOLD = subprocess.run([sys.executable, "-B", str(Path(__file__).resolve().parents[1] / "release/look.py"), "--say"], capture_output=True, text=True, check=True).stdout.strip() == "gold"
if sys.argv[1] == "put":
    root, app, res = map(Path, sys.argv[2:]); (res / "drawable").mkdir(parents=True)
    for part in ("background", "foreground", "monochrome"):
        n = f"ic_launcher_{part}.xml"
        if not (app / "android/watch/src/main/res/drawable" / n).is_file(): no(f"the released watch app has no {n}: its icon is made otherwise")
        (res / "drawable" / n).write_bytes((app / "android/watch/src/main/res/drawable" / n if GOLD else root / "android/ui_shell/res/drawable" / n).read_bytes())
    s = (app / SCREEN).read_text()
    for name, was, now in COLOURS:
        a = f"private val {name} = Color(0xFF{was:06X})\n"
        if s.count(a) != 1: no(f"{name} is not where it was in the released app")
        if not GOLD: s = s.replace(a, f"private val {name} = Color(0xFF{now:06X})\n")
    if s.count("Color(0x") != len(COLOURS): no("the screen has a colour more")
    # The version as every Blood app says it, without the whole number that the system counts by (decision 103).
    a, b = '"${BuildConfig.VERSION_NAME} (${BuildConfig.VERSION_CODE % 1_000_000_000})"', "BuildConfig.VERSION_NAME"
    if s.count(a) != 1: no("the version is not said where it was")
    (app / SCREEN).write_text(s.replace(a, b))
else:
    z = zipfile.ZipFile(sys.argv[2]); at = lambda c: (0xFF000000 | c).to_bytes(4, "little")       # in compiled resources and in dex alike
    res = b"".join(z.read(n) for n in z.namelist() if n.startswith("res/") and n.endswith(".xml")); dex = b"".join(z.read(n) for n in z.namelist() if n.endswith(".dex"))
    if GOLD: ICON, WAS, COLOURS = WAS, ICON[:2], [(name, now, was) for name, was, now in COLOURS]
    for c in ICON:
        if at(c) not in res: no(f"the icon's #{c:06X} is not in the package")
    for c in WAS:
        if at(c) in res: no(f"the released icon's #{c:06X} is in the package")
    for name, was, now in COLOURS:
        if at(now) not in dex: no(f"the screen's #{now:06X} is not in the package")
        if at(was) in dex: no(f"the released screen's #{was:06X} ({name}) is in the package")
    print("red: the icon and the screen are the released app's gold, no red in the package" if GOLD else "red: the icon and the screen are red, no gold in the package")
