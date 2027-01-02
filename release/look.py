#!/usr/bin/env python3
"""release/look.py    what a build looks like: Vulti Blood's red, or the released app's gold where it takes that app's place under its name.

  look.py --say              red or gold: names.py's LOOK, which the name decides and nothing else
  look.py file PATH          the file a packager takes for PATH (an icon of checks/brand.py's list): PATH itself, or its gold twin under release/gold
  look.py extension FOLDER   a staged copy of blood/ext/browser: nothing when red; else the released popup's colours, its badge and its icons
  look.py make VULTI         writes release/gold from a checkout of the released app (v26.9); they are committed, so a build needs none of it. Needs Pillow

Screens take theirs from app.own_name.LOOK (blood/ui_app/screens/tones.blood). checks/brand.sh holds both sets."""
import re, shutil, struct, subprocess, sys
from pathlib import Path

root = Path(__file__).resolve().parents[1]; gold = root / "release/gold"
sys.dont_write_bytecode = True; sys.path.insert(0, str(root / "release"))
import names

MAC = "mac/ui-shell/LabRed.icns"
LAUNCHER = "android/ui_shell/res/drawable/ic_launcher_"
EXT = "blood/ext/browser/icons/icon-"
LINUX = "linux/pkg/files/"
PHONE = "ios/ui_shell/Assets.xcassets/AppIcon.appiconset/icon-1024.png"
TWINS = [MAC, PHONE, "windows/pkg/vulti.ico", LINUX + "vultiblood.png", LINUX + "icons/vultiblood.svg"] \
    + [f"{LAUNCHER}{p}.xml" for p in ("background", "foreground", "monochrome")] + [f"{LINUX}icons/vultiblood-{n}.png" for n in (16, 24, 32, 48, 64, 128, 256)] \
    + [f"{EXT}{n}.png" for n in (16, 32, 48, 128)]

# The popup's own colours, ours and the released one's (extension/popup.html of v26.9): each line is there once.
POPUP = [
    ("--bg: #fef5f6; --fg: #392628; --muted: #5a4749; --line: #e6d0d1;", "--bg: #fff8f4; --fg: #3a3125; --muted: #695d4f; --line: #e9dccb;"),
    ("--card: #f6e1e2; --field: #fffbfc;", "--card: #f7ecdf; --field: #ffffff;"),
    ("--accent: #b3122a; --on-accent: #fff7f7; --tonal: #ffb3b3; --on-tonal: #5f0a17;", "--accent: #7d581d; --on-accent: #fff8f2; --tonal: #ffdeb4; --on-tonal: #644206;"),
    ("--error: #8b1d8f;", "--error: #a73b21;"),
    ("--bg: #120809; --fg: #efd5d7; --muted: #bfa9ab; --line: #2d1f20;", "--bg: #120d08; --fg: #f3e3d1; --muted: #b7a998; --line: #2d2419;"),
    ("--card: #1e1112; --field: #190f10;", "--card: #1f1810; --field: #18120b;"),
    ("--accent: #ff4a55; --on-accent: #26000a; --tonal: #7a1020; --on-tonal: #ffdad9;", "--accent: #e9c088; --on-accent: #3f2c0a; --tonal: #4a3820; --on-tonal: #ffdeb4;"),
    ("--error: #f0a0f5;", "--error: #f97758;"),
    ("[data-vault] { --vault: #b3122a; --on-vault: #fff7f7; }", "[data-vault] { --vault: #7d581d; --on-vault: #fff8f2; }\n"
     '      [data-vault="red"] { --vault: #a93830; --on-vault: #fff8f7; }\n'
     '      body[data-vault="red"] { --bg: #fff8f7; --fg: #422d2c; --muted: #715958; --card: #fbebe9; --line: #ead6d5; --field: #ffffff; }'),
    ("[data-vault] { --vault: #ff4a55; --on-vault: #26000a; }", "[data-vault] { --vault: #e9c088; --on-vault: #563b0f; }\n"
     '        [data-vault="red"] { --vault: #eebab7; --on-vault: #78211b; }\n'
     '        body[data-vault="red"] { --bg: #160b0a; --fg: #f5e1df; --muted: #bda6a4; --card: #241514; --line: #311f1e; --field: #1d100f; }'),
    ("red actions on its paper", "gold actions on its paper"), ("Any other name is red, as a device's first vault is.", "Any other name is gold, as a device's first vault is."),
    ("where it was red. */", "where it was gold. */"),
]
WORKER = [('red: "#b3122a"', 'red: "#a93830"'), ("|| BADGE.red", "|| BADGE.gold")]


def no(why): sys.exit(f"look: {why}")


def file(rel):
    p = Path(rel); rel = str(p.resolve().relative_to(root)) if p.is_absolute() else rel
    if rel not in TWINS: no(f"{rel} has no gold twin: put it on the list in release/look.py")
    at = gold / rel if names.look() == "gold" else root / rel
    if not at.is_file(): no(f"{at} is not there")
    return at


def dressed(name, text, look=None):
    """popup.html or background.js in this build's look, or in `look`."""
    if (look or names.look()) != "gold": return text
    for was, now in {"popup.html": POPUP, "background.js": WORKER}.get(name, []):
        if text.count(was) != 1: no(f"{name}: `{was}` is there {text.count(was)} times: look at it, and mend this script")
        text = text.replace(was, now)
    return text


def extension(to):
    if names.look() != "gold": return
    for n in ("popup.html", "background.js"): (to / n).write_text(dressed(n, (to / n).read_text()))
    for n in (16, 32, 48, 128): shutil.copyfile(file(f"{EXT}{n}.png"), to / f"icons/icon-{n}.png")


def make(app):
    import io
    from PIL import Image
    def put(rel, b): (gold / rel).parent.mkdir(parents=True, exist_ok=True); (gold / rel).write_bytes(b)
    put(PHONE, (app / "apple/Phone/Assets.xcassets/AppIcon.appiconset/icon-1024.png").read_bytes())
    put(str(Path(PHONE).parent / "Contents.json"), (root / PHONE).with_name("Contents.json").read_bytes())
    put("windows/pkg/vulti.ico", (app / "desktop/packaging/windows/vulti.ico").read_bytes())
    for p in ("background", "foreground", "monochrome"): put(f"{LAUNCHER}{p}.xml", (app / f"android/vault/src/main/res/drawable/ic_launcher_{p}.xml").read_bytes())
    for n in (16, 32, 48, 128): put(f"{EXT}{n}.png", (app / f"extension/icons/icon-{n}.png").read_bytes())
    # An .icns of the ten pictures that the released app's catalogue has.
    d = app / "apple/Mac/Assets.xcassets/AppIcon.appiconset"; parts = b""
    for kind, f in (("icp4", "16x16"), ("icp5", "32x32"), ("ic07", "128x128"), ("ic08", "256x256"), ("ic09", "512x512"), ("ic11", "16x16@2x"), ("ic12", "32x32@2x"), ("ic13", "128x128@2x"), ("ic14", "256x256@2x"), ("ic10", "512x512@2x")):
        b = (d / f"icon_{f}.png").read_bytes(); parts += kind.encode() + struct.pack(">I", len(b) + 8) + b
    put(MAC, b"icns" + struct.pack(">I", len(parts) + 8) + parts)
    big = app / "desktop/src/main/resources/icon/vulti.png"; put(LINUX + "vultiblood.png", big.read_bytes()); pic = Image.open(big).convert("RGBa")
    for n in (16, 24, 32, 48, 64, 128, 256):
        o = io.BytesIO(); pic.resize((n, n), Image.LANCZOS).convert("RGBA").save(o, "PNG", optimize=True); put(f"{LINUX}icons/vultiblood-{n}.png", o.getvalue())
    # The same drawing as ours, in the colours of the released Android icon: the ground from the one to the other, the shield, and the keyhole.
    s = (root / LINUX / "icons/vultiblood.svg").read_text()
    for was, now in ((r'(<stop offset="0" stop-color=")#\w{6}', "#f0c180"), (r'(<stop offset="1" stop-color=")#\w{6}', "#7d581d"), (r'(fill=")#\w{6}(?=" fill-rule)', "#fff8f2"), (r'(fill=")#\w{6}(?=" d="M46)', "#563b0f")):
        s, k = re.subn(was, lambda m: m[1] + now, s)
        if k != 1: no("the Linux app's SVG is drawn otherwise now")
    put(LINUX + "icons/vultiblood.svg", s.encode())


if __name__ == "__main__":
    a = sys.argv[1:]
    if a == ["--say"]: print(names.look())
    elif a[:1] == ["file"] and len(a) == 2: print(file(a[1]))
    elif a[:1] == ["extension"] and len(a) == 2: extension(Path(a[1]))
    elif a[:1] == ["make"] and len(a) == 2: make(Path(a[1]))
    else: sys.exit(__doc__)
