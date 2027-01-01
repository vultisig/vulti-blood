#!/usr/bin/env python3
"""checks/brand-broken.py    does checks/brand.sh see a wrong colour, in Vulti Blood's red set and in the released name's gold one? Each broken copy of what it reads
must be found, by the line that names it. Nothing in the tree is changed. Exit 1 if one is not found."""
import importlib.util, shutil, subprocess, sys, tempfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]; sys.path.insert(0, str(root / "checks"))
import brand, look
POPUP = "blood/ext/browser/popup.html"
<<<<<<< HEAD
READ = ["checks/brand.py", "release/look.py", "release/names.py", "release/released.py", "release/released-names", "release/file_names.py", "release/lib.sh", brand.INK, brand.TONES, POPUP, *brand.FILES, *("release/gold/" + f for f in look.TWINS)]
=======
READ = ["checks/brand.py", "release/look.py", "release/names.py", "release/released.py", "release/released-names", "release/lib.sh", brand.INK, brand.TONES, POPUP, *brand.FILES, *("release/gold/" + f for f in look.TWINS)]
>>>>>>> 2a6823050 (A finished package looks as its name says: red for Vulti Blood, gold for Vulti)


def swap(f, a, b): t = f.read_text(); assert t.count(a), (f, a); f.write_text(t.replace(a, b))
def over(t, a, b): shutil.copyfile(t / a, t / b)
G = "release/gold/"; ICO, PNG, XML = "windows/pkg/vulti.ico", "blood/ext/browser/icons/icon-16.png", "android/ui_shell/res/drawable/ic_launcher_background.xml"
BROKEN = [
    ("a gold .ico among the red", ICO, lambda t: over(t, G + ICO, ICO)), ("a red .ico among the gold", G + ICO, lambda t: over(t, ICO, G + ICO)),
    ("a gold toolbar icon among the red", PNG, lambda t: over(t, G + PNG, PNG)), ("a red toolbar icon among the gold", G + PNG, lambda t: over(t, PNG, G + PNG)),
    ("a gold launcher ground among the red", XML, lambda t: over(t, G + XML, XML)), ("a red launcher ground among the gold", G + XML, lambda t: over(t, XML, G + XML)),
    ("a red .icns among the gold", G + look.MAC, lambda t: over(t, look.MAC, G + look.MAC)), ("a gold icon that is missing", G + look.PHONE, lambda t: (t / (G + look.PHONE)).unlink()),
    ("the app's own red turned gold", brand.INK, lambda t: swap(t / brand.INK, "primary: rgb(0xB3122A)", "primary: rgb(0x7D581D)")),
    ("the gold row turned red", brand.TONES, lambda t: swap(t / brand.TONES, "[0x7D581D", "[0xB3122A")),
    ("another gold in the popup than the app's", "popup, gold", lambda t: swap(t / "release/look.py", "--accent: #e9c088", "--accent: #e9c0ff")),
    ("a look that is always red", "look()", lambda t: swap(t / "release/names.py", 'return "gold" if', 'return "red" if')),
    ("a look that is gold in a test build", "look()", lambda t: swap(t / "release/names.py", 'os.environ.get("VB_KIND", "test") == "release" and "yes" in', '"yes" in')),
]
bad = 0
with tempfile.TemporaryDirectory() as d:
    def run(change=None):
        t = Path(d) / "tree"; shutil.rmtree(t, ignore_errors=True)
        for f in READ: (t / f).parent.mkdir(parents=True, exist_ok=True); shutil.copyfile(root / f, t / f)
        if change: change(t)
        r = subprocess.run([sys.executable, "-B", str(t / "checks/brand.py")], capture_output=True, text=True); return r.returncode, r.stdout + r.stderr
    code, said = run()
    if code: print("the whole copy: FAULTS\n" + said); bad = 1
    for what, name, change in BROKEN:
        code, said = run(change)
        seen = code == 1 and any(l.startswith("brand: ") and name in l for l in said.splitlines())
        print(f"{what}: {'caught' if seen else 'NOT CAUGHT ' + said[-300:]}"); bad |= not seen
sys.exit(bad)
