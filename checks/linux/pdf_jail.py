"""The process that draws a PDF's page (linux/ui_shell/pdf_linux.c): what it draws, and what it can't do.
  /usr/bin/python3.12 pdf_jail.py      needs clang-23 (or CC), poppler-utils, Pillow. Test files alone, no network"""
import ctypes, json, os, re, shutil, subprocess as sp, sys, tempfile, threading, time
from PIL import Image, ImageDraw
HERE = os.path.dirname(os.path.abspath(__file__)); CC = os.environ.get("CC", "clang-23"); W = tempfile.mkdtemp(prefix="vpdf"); bad = 0; os.chmod(W, 0o755); H, T = W + "/home", W + "/tools"; os.mkdir(H); os.mkdir(T); open(H + "/secret", "w").write("x"); open(W + "/there", "w").write("x")
def ok(name, good, saw=""):
    global bad; bad += not good; print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True)
def cc(out, *a): sp.run([CC, "-std=gnu23", "-Wall", "-Wextra", "-O1", "-o", W + "/" + out, HERE + "/pdf_try.c", *a], check=True); return W + "/" + out
def bad_tool(n): return cc(f"tools/bad{n}", f"-DBAD={n}", f'-DVULTI_AT="{W}"', f'-DVULTI_HOME="{H}"')
def against(n, wait=3000): t = bad_tool(n); return cc(f"try{n}", "-DTRY", f'-DVULTI_PDF_PAGE="{t}"', f'-DVULTI_PDF_ABOUT="{t}"', f'-DVULTI_PDF_ALSO="{T}"', f"-DVULTI_PDF_WAIT_MS={wait}")
def page(exe, f, side=900, n=0, out=None): r = sp.run([exe, f, str(side), str(n), *([out] if out else [])], capture_output=True, text=True, timeout=60); return json.loads(r.stdout) if r.returncode == 0 else {"died": r.returncode, "err": r.stderr}
real = cc("try", "-DTRY"); colours = [(200, 30, 60), (20, 160, 90), (30, 60, 200)]; ims = []
for c in colours: im = Image.new("RGB", (1000, 1400), "white"); ImageDraw.Draw(im).rectangle((200, 300, 800, 1100), fill=c); ims.append(im)
ims[0].save(W + "/three.pdf", save_all=True, append_images=ims[1:])
for i, c in enumerate(colours):
    r = page(real, W + "/three.pdf", 1400, i, W + "/px"); im = Image.frombytes("RGB", (r["w"], r["h"]), open(W + "/px", "rb").read()) if r.get("w") else Image.new("RGB", (9, 9)); m, e = im.getpixel((im.width // 2, im.height // 2)), im.getpixel((5, 5))
    ok(f"page {i + 1} of 3, its colour in the middle and white at the edge", r.get("pages") == 3 and r["h"] == 1400 and all(abs(x - y) < 12 for x, y in zip(m, c)) and min(e) > 240, (r, m, e))
r = page(real, W + "/three.pdf", 900, 3); ok("a page past the last: none", r["w"] == 0, r)
ok("nothing is left open, no process either", r["left_open"] == 0 and r["children"] == 0, r); b = open(W + "/three.pdf", "rb").read()
for name, data in (("no PDF", os.urandom(200000)), ("empty", b""), ("cut in the middle", b[:len(b) // 2]), ("its table broken", b.replace(b"startxref", b"startxxxx").replace(b"/Pages", b"/Pagex"))):
    open(W + "/x.pdf", "wb").write(data); r = page(real, W + "/x.pdf"); ok(f"{name}: an answer, and no crash", "died" not in r and r["ms"] < 9000 and r["left_open"] == 0 and (name.startswith("cut") or r["w"] == 0), r)
lk = b"%PDF-1.4\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj\n3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 200 200]>>endobj\n4 0 obj<</Filter/Standard/V 1/R 2/O(" + b"o" * 32 + b")/U(" + b"u" * 32 + b")/P -4>>endobj\ntrailer<</Root 1 0 R/Encrypt 4 0 R/ID[(0123456789abcdef)(0123456789abcdef)]>>\n"
open(W + "/l.pdf", "wb").write(lk.replace(b"/Encrypt 4 0 R", b"")); r0 = page(real, W + "/l.pdf"); open(W + "/l.pdf", "wb").write(lk); r = page(real, W + "/l.pdf"); ok("one with a password: none, and without it the same file shows", r["w"] == 0 and r["pages"] == 0 and r0["w"] > 0, (r, r0))
huge = b"%PDF-1.4\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj\n2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj\n3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 9000000 9000000]>>endobj\ntrailer<</Root 1 0 R>>\n"; open(W + "/h.pdf", "wb").write(huge); r = page(real, W + "/h.pdf"); ok("a page of 3 km a side: as large as was asked for, or none", r.get("w", 1e9) <= 900 and r.get("h", 1e9) <= 900, r)
open(W + "/big.pdf", "wb").write(b[:-1] + b"\n%" + b"x" * (16 * (1 << 20) - len(b) - 2)); r = page(real, W + "/big.pdf"); ok("16 MB go in", "died" not in r and r["left_open"] == 0, r); print("     ", r)
seen, stop = set(), threading.Event()
def watch():
    """What any pdftoppm or pdfinfo has open while it runs."""
    while not stop.is_set():
        for p in os.listdir("/proc"):
            if not p.isdigit(): continue
            try:
                if open(f"/proc/{p}/comm").read().strip() not in ("pdftoppm", "pdfinfo"): continue
                for f in os.listdir(f"/proc/{p}/fd"):
                    seen.add(f"{f} {re.sub('[0-9]+', 'N', os.readlink(f'/proc/{p}/fd/{f}'))}")
                    if open(f"/proc/{p}/fdinfo/{f}").read().split("flags:")[1].split()[0][-1] in "12" and f not in "012": seen.add("WRITABLE " + f)
            except OSError: pass
h = threading.Thread(target=watch); h.start(); n0 = set(os.listdir("/tmp")); [page(real, W + "/three.pdf", 3000, i % 3) for i in range(12)]; stop.set(); h.join(); print("     ", sorted(seen))
ok("while it runs: its three descriptors are the socket, the pipe and /dev/null, no file is open to write", {"0 socket:[N]", "1 pipe:[N]", "2 /dev/null"} <= seen and not any(x.startswith("WRITABLE") for x in seen) and not any("/tmp" in x or "/home" in x for x in seen), sorted(seen)); ok("and /tmp is as it was", set(os.listdir("/tmp")) <= n0, set(os.listdir("/tmp")) - n0)
f = W + "/three.pdf"
for n, name in ((1, "a tool that hangs"), (5, "one that closes its end and stays")): r = page(against(n), f); ok(f"{name} is ended", r.get("w") == 0 and 2500 < r["ms"] < 7500 and r["children"] == 0 and r["left_open"] == 0, r)
for n, name in ((2, "one that floods"), (3, "one that says a size and gives less"), (4, "one that gives more than was asked for"), (6, "one that eats memory"), (8, "one that says it failed")): r = page(against(n), f); ok(f"{name}: none", r.get("w") == 0 and r["ms"] < 6500 and r["children"] == 0, r)
r = page(against(7), f, 1000, 0, W + "/said"); said = dict(x.split("=", 1) for x in open(W + "/said", "rb").read().decode().split()) if r.get("w") else {}; print("     ", said)
could = [k for k in said if k not in ("fds", "env", "as_mb", "fsize", "fonts") and not k.startswith("arg") and said[k] != "0"]; lock = [k for k in could if k in ("home", "passwd", "list_home", "parent_env", "parent_mem")]
ok("a tool that means harm: writes nothing, reaches nothing, starts nobody, looks into nobody", len(said) > 25 and not [k for k in could if k not in lock], could); ok("and reads no file of the person's (Landlock)" if not lock else "NO LANDLOCK on this kernel: it could read files, though tell nobody", len(said) > 25 and (not lock or ctypes.CDLL(None).syscall(444, 0, 0, 1) < 0), lock)
ok("it has no environment, no descriptor of ours, its limits, and arguments of ours alone", said.get("fds") == "0" and said.get("env") == "0" and said.get("as_mb") == "1024" and said.get("fsize") == "0" and [said.get(f"arg{i}") for i in range(1, 9)] == ["-q", "-f", "1", "-l", "1", "-scale-to", "1000", "-"], said)
gone = cc("trygone", "-DTRY", '-DVULTI_PDF_PAGE="/usr/bin/no-such-tool"', '-DVULTI_PDF_ABOUT="/usr/bin/no-such-tool"'); r = page(gone, f); ok("no tool: none, at once", r.get("w") == 0 and r["ms"] < 500, r)
shutil.rmtree(W, True); sys.exit(bad > 0)
