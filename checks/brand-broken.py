#!/usr/bin/env python3
"""checks/brand-broken.py    does checks/brand.sh see a wrong colour? Each broken copy of what it reads must be found, by the line that names it. The red icons are made
here, of the gold ones with red and blue put otherwise. Nothing in the tree is changed. Exit 1 if one is not found."""
import shutil, struct, subprocess, sys, tempfile, zlib
from pathlib import Path

root = Path(__file__).resolve().parents[1]; sys.dont_write_bytecode = True; sys.path.insert(0, str(root / "checks"))
import brand
POPUP, SWITCH, LOOKS = "blood/ext/browser/popup.html", "mac/ui-shell/extensions/fill/fill_ext.blood", "blood/ui_app/screens/look.blood"
READ = ["checks/brand.py", brand.TONES, POPUP, SWITCH, LOOKS, *brand.FILES]
ICO, ICNS, PNG, XML, SVG = "windows/pkg/vulti.ico", "mac/ui-shell/AppIcon.icns", "blood/ext/browser/icons/icon-16.png", "android/ui_shell/res/drawable/ic_launcher_background.xml", "linux/pkg/files/icons/vultiblood.svg"


def red():
    """A PNG of one red."""
    part = lambda k, d: struct.pack(">I", len(d)) + k + d + struct.pack(">I", zlib.crc32(k + d))
    return b"\x89PNG\r\n\x1a\n" + part(b"IHDR", struct.pack(">IIBBBBB", 16, 16, 8, 2, 0, 0, 0)) + part(b"IDAT", zlib.compress((b"\0" + b"\xd0\x22\x38" * 16) * 16)) + part(b"IEND", b"")
def ico(): p = red(); return struct.pack("<HHHBBBBHHII", 0, 1, 1, 16, 16, 0, 0, 1, 32, len(p), 22) + p
def icns(): p = red(); return b"icns" + struct.pack(">I", len(p) + 16) + b"icp4" + struct.pack(">I", len(p) + 8) + p
def put(f, b): return lambda t: (t / f).write_bytes(b)
def swap(f, a, b):
    def go(t): s = (t / f).read_text(); assert a in s, (f, a); (t / f).write_text(s.replace(a, b))
    return go
def add(f, line): return lambda t: (t / f).write_text((t / f).read_text() + line)


BROKEN = [
    ("a red .ico", ICO, put(ICO, ico())), ("a red .icns", ICNS, put(ICNS, icns())), ("a red toolbar icon", PNG, put(PNG, red())),
    ("a red launcher ground", XML, swap(XML, "#FFF0C180", "#FFF23047")), ("a red in the SVG", SVG, swap(SVG, "#7d581d", "#b2122a")),
    ("an icon that is missing", PNG, lambda t: (t / PNG).unlink()), ("an icon that is not on the list", "web-demo/host/logo.png", put("web-demo/host/logo.png", red())),
    ("the gold row turned red", brand.TONES, swap(brand.TONES, "[0x7D581D", "[0xB4122A")), ("another gold in the popup than the app's", "popup", swap(POPUP, "--accent: #e9c088", "--accent: #e9c0ff")),
    ("the old red in a screen", LOOKS, add(LOOKS, "// rgb(0xB3122A)\n")), ("the old red in a style, in small letters", POPUP, add(POPUP, "<i style='color:#ff4a55'>\n")), ("the old red of a page's icon, in an address", POPUP, add(POPUP, "%23f23047\n")),
    ("the old red with its alpha", SWITCH, add(SWITCH, "// 0xFFB3122A\n")),
]
bad = 0
with tempfile.TemporaryDirectory() as d:
    def run(change=None):
        t = Path(d) / "tree"; shutil.rmtree(t, ignore_errors=True)
        for f in READ: (t / f).parent.mkdir(parents=True, exist_ok=True); shutil.copyfile(root / f, t / f)
        if change: change(t)
        r = subprocess.run([sys.executable, "-B", str(t / "checks/brand.py")], capture_output=True, text=True, cwd=t); return r.returncode, r.stdout + r.stderr
    code, said = run()
    if code: print("the whole copy: FAULTS\n" + said); bad = 1
    for what, name, change in BROKEN:
        code, said = run(change); seen = code == 1 and any(l.startswith("brand: ") and name in l for l in said.splitlines())
        print(f"{what}: {'caught' if seen else 'NOT CAUGHT ' + said[-300:]}"); bad |= not seen
sys.exit(bad)
