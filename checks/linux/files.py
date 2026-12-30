"""Files in the vault on the running Linux app: each kind added, seen, taken out again, over the limit, renamed, deleted, and there after a new start.
  /usr/bin/python3.12 files.py INSTALLED VAULT [x11|wayland]     VAULT: the folder of vault.py, of which a copy is used. Test files alone, no network"""
import os, re, shutil, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from desk import Desk; from PIL import Image, ImageDraw
APP, VAULT, HOW = sys.argv[1] + "/bin/vulti-blood", sys.argv[2], (sys.argv[3:] or ["x11"])[0]; W = tempfile.mkdtemp(prefix="vfiles"); bad = 0; MB = 1 << 20
def ok(name, good, saw=""):
    global bad; bad += not good; print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True)
shutil.copytree(VAULT, W, dirs_exist_ok=True, ignore=lambda _, f: [x for x in f if x.endswith((".sock", "-x11", "-wayland"))]); F = W + "/f"; os.mkdir(F); os.mkdir(W + "/out")
im = Image.new("RGB", (1600, 1000), (200, 30, 60)); ImageDraw.Draw(im).rectangle((400, 250, 1200, 750), fill=(20, 160, 90)); GREEN = (20, 160, 90)
im.save(F + "/photo.jpg", quality=90); im.save(F + "/scan.png"); BLUE = (30, 60, 200); two = Image.new("RGB", (1000, 1400), "white"); ImageDraw.Draw(two).rectangle((200, 300, 800, 1100), fill=BLUE); one = Image.new("RGB", (1000, 1400), "white"); ImageDraw.Draw(one).rectangle((200, 300, 800, 1100), fill=GREEN); one.save(F + "/paper.pdf", save_all=True, append_images=[two]); LINE, LAST = "zebra lantern forty-two", "umbrella harvest seventeen"; TEXT = LINE + "\n" + "more words here\n" * 300 + LAST; open(F + "/words.txt", "w").write(TEXT)
for n, size in (("thing.bin", 50000), ("just.bin", 16 * MB), ("big.bin", 16 * MB + 1)): open(f"{F}/{n}", "wb").write(os.urandom(size))
d = Desk(HOW, keep=W + "/made"); d.person(True); d.reader()
names = lambda: [n["name"] for n in d.tree()]
def says(n, t=8): return bool(d.there(n, None, t))
def green(of=GREEN):
    """How much of the screen is the picture's green."""
    s = Image.open(d.look()).convert("RGB"); return sum(c for c, p in s.getcolors(1 << 24) if all(abs(x - y) < 14 for x, y in zip(p, of)))
def begin():
    a = d.app(APP); d.there("Unlock", None, 20); time.sleep(1.5); d.tap("Unlock"); d.files(W + "/keys/picture.png"); d.tap("Choose your key"); d.tap("Vault name", t=40); d.type("blood test one"); d.tap("Open"); says("Lock", 40); d.tap("Files", role="radio button"); return a
def add(n): d.tap("Add"); d.files(f"{F}/{n}"); d.tap("File", role="menu item"); return says("Add file")
def saved(n, t=20): d.tap("Save"); return says("Export", t)
def export(n):
    to = f"{W}/out/{n}"; d.files(to); d.tap("Export"); end = time.time() + 10
    while time.time() < end and not (os.path.exists(to) and os.path.getsize(to) == os.path.getsize(f"{F}/{n}")): time.sleep(.1)
    return os.path.exists(to) and open(to, "rb").read() == open(f"{F}/{n}", "rb").read()
def left(what):
    """Files under the app's folders, and in /tmp, that have these bytes."""
    out = []
    for top in (W + "/made", "/tmp"):
        for r, _, fs in os.walk(top):
            if r.startswith((F, W + "/out")): continue
            for f in fs:
                p = os.path.join(r, f)
                try:
                    if os.path.isfile(p) and not os.path.islink(p) and what in open(p, "rb").read(): out.append(p)
                except OSError: pass
    return out
a = begin()
try:
    for n in ("photo.jpg", "scan.png"):
        add(n); ok(f"{n}: added", saved(n), names()); time.sleep(1.5); g = green(); ok(f"{n}: its picture is on its page", g > 3000, g)
        d.tap(f"Preview of {n.split('.')[0]}"); time.sleep(2); big = green(); ok(f"{n}: and opens large", big > 1.5 * g, (g, big, names())); d.key("Escape"); time.sleep(1)
        ok(f"{n}: taken out, the same bytes", export(n)); d.tap("Back")
    add("words.txt"); saved("words.txt"); time.sleep(1); d.tap("Preview of words"); ok("words.txt: opens whole", says("Copy"), names()); time.sleep(.7); ok("words.txt: and can be read", d.see(LINE, 5) is not None, d.lines()); d.key("End"); time.sleep(.7)
    ok("words.txt: to its last line", d.see(LAST, 5) is not None, d.lines()); ok("words.txt: a reader is told what is in sight", LAST in " ".join(names()), names()); d.tap("Copy"); time.sleep(.5); ok("words.txt: copied, all of it", d.pasted() == TEXT, len(d.pasted() or "")); d.key("Escape"); time.sleep(1); ok("words.txt: taken out, the same bytes", export("words.txt")); d.tap("Back")
    add("thing.bin"); ok("thing.bin: a kind that nothing shows is kept", saved("thing.bin"), names()); ok("thing.bin: taken out, the same bytes", export("thing.bin")); d.tap("Back")
    add("paper.pdf"); saved("paper.pdf"); time.sleep(2.5); g = green(); ok("paper.pdf: its first page is on its page", g > 3000 and says("1/2", 1), (g, names())); d.tap("Preview of paper"); time.sleep(1.5); big = green(); ok("paper.pdf: and opens large", big > 1.5 * g, (g, big)); d.key("Escape"); time.sleep(1)
    d.tap("Next"); ok("paper.pdf: the second page", says("2/2") and green(BLUE) > 3000 and green() == 0, (green(BLUE), names())); d.tap("Back", role=None) if False else d.key("Left"); ok("paper.pdf: and back by the arrow key", says("1/2") and green() > 3000, names()); ok("paper.pdf: taken out, the same bytes", export("paper.pdf")); d.tap("Back")
    open(F + "/torn.pdf", "wb").write(b"%PDF-1.7\n" + os.urandom(3000)); add("torn.pdf"); saved("torn.pdf"); ok("torn.pdf: says to export it, and no more", says("No preview. Use Export"), names()); d.tap("Back")
    add("just.bin"); ok("16 MB: kept", saved("just.bin", 40), names()); ok("16 MB: taken out, the same bytes", export("just.bin")); d.tap("Back")
    form = add("big.bin"); n = names(); ok("a byte more: refused, and said", "Save" not in [x["name"] for x in d.tree() if "sensitive" in x["states"]] or not form, n); print("     ", [x for x in n if "16" in x or "large" in x.lower()]); d.key("Escape"); time.sleep(1)
    if says("Cancel", 1): d.tap("Cancel")
    d.tap("thing, BIN · 50 KB"); d.tap("Edit"); d.tap("Label"); d.key("ctrl+a"); d.type("odd thing"); d.tap("Save"); ok("renamed", says("odd thing"), names()); d.tap("Delete"); time.sleep(1); print("     ", names()); 
    if says("Delete", 1): d.tap("Delete")
    ok("deleted", says("Files") and "odd thing" not in " ".join(names()), names())
    ok("nothing decrypted lies on the disk", not left(LINE.encode()) and not left(open(F + "/photo.jpg", "rb").read()[200:900]), left(LINE.encode()))
    d.tap("Lock"); says("Unlock"); time.sleep(1); a.terminate(); a.wait(); a = begin(); time.sleep(1); n = " ".join(names()); ok("after a new start they are there, and the deleted one is not", all(x in n for x in ("photo", "scan", "words", "paper", "torn", "just")) and "odd thing" not in n, n)
    # A computer without poppler-utils: the tool's place is empty for the app alone.
    a.terminate(); a.wait(); plain = d.start; d.start = lambda *x, **k: plain("unshare", "-m", "sh", "-c", 'mount --bind /dev/null /usr/bin/pdfinfo; mount --bind /dev/null /usr/bin/pdftoppm; exec "$@"', "sh", *x, **k); a = begin(); d.start = plain
    d.tap([x for x in names() if x.startswith("paper")][0]); ok("without the tool a PDF says to export it", says("No preview. Use Export"), names()); ok("and it can be", export("paper.pdf"))
except Exception as e: d.look("/tmp/files.png"); ok("ran to its end", False, repr(e)[:900])
finally: a.terminate(); a.wait(); d.close(); shutil.rmtree(W, True)
sys.exit(bad > 0)
