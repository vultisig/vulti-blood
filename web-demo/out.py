#!/usr/bin/env python3
"""The app's own page (page/app.html) as the files that are published, in a new folder.
   out.py <folder>           for a page inside another (an artifact)
   out.py --host <folder>    for a host of our own: it installs and opens without a network (host/)
app.html becomes index.html. Its own content policy is left out: where the page is published the host sends one, and puts a script of its own into the
page (for downloads) that ours would stop. The languages go as JSON (words.json, base64): the host gives a .pack to no visitor of a public link. Everything else is page/'s, byte for byte. test.cjs runs on that folder: PAGE=<folder> APP=1.
With --host the policy stays, and there are a manifest, icons and a service worker besides, which holds exactly these files."""
import base64, json, os, re, shutil, subprocess, sys, hashlib
from pathlib import Path
here = Path(__file__).resolve().parent; page = Path(os.environ.get("VB_PAGE") or here / "page"); own = "--host" in sys.argv; out = Path([a for a in sys.argv[1:] if a != "--host"][0])
subprocess.run([sys.executable, str(here / "stamp.py"), "--check"], check=True)
if out.exists() and any(out.iterdir()): sys.exit(f"{out} is not empty")
out.mkdir(parents=True, exist_ok=True)
t = (page / "app.html").read_text()
t, n = re.subn(r"<!-- Nothing but this folder's own files is ever asked for\. -->\n<meta http-equiv=\"Content-Security-Policy\"[^\n]*\n", "", t)
assert n == 1
if own:
    t = (page / "app.html").read_text()
    a = "img-src 'self' data: blob:;"; assert t.count(a) == 1
    t = t.replace(a, a + " manifest-src 'self';")
    v = re.search(r"\?v=[0-9a-f]{8}", t)[0]
    a = '<link rel="icon" href="data:,">'; assert t.count(a) == 1
    t = t.replace(a, f'<link rel="icon" href="icon.svg{v}" type="image/svg+xml">\n<link rel="apple-touch-icon" href="icon-192.png{v}">\n<link rel="manifest" href="manifest.webmanifest{v}">\n<script type="module" src="install.js{v}"></script>')
    t, k = re.subn(r"<b>Linking real devices, installing it, .*?</li>", "<b>Linking real devices</b> is not in it yet. It can be installed from the browser's own menu, and opens without a network once it was opened here.</li>", t); assert k == 1
    a = '<span id="kept" role="status"></span>'; assert t.count(a) == 1
    t = t.replace(a, a + ' <span id="offline"></span>')
(out / "index.html").write_text(t)
for f in sorted(page.iterdir()):
    if f.name not in ("index.html", "app.html"): shutil.copyfile(f, out / f.name)
if own:
    for f in ("manifest.webmanifest", "icon.svg", "icon-192.png", "icon-512.png", "install.js"): shutil.copyfile(here / "host" / f, out / f)
w = (out / "worker.js").read_text(); a = "get('words.pack')"
assert w.count(a) == 1
(out / "worker.js").write_text(w.replace(a, "get('words.json').then(b => Uint8Array.from(atob(JSON.parse(new TextDecoder().decode(b))[0]), c => c.charCodeAt(0)).buffer)"))
(out / "words.json").write_text(json.dumps([base64.b64encode((out / "words.pack").read_bytes()).decode()])); (out / "words.pack").unlink()
for f in ("NOTICE", "THIRD-PARTY-NOTICES.md"): shutil.copyfile(here.parent / f, out / (f if "." in f else f + ".txt"))
if own:
    # What a page asks for by its build it finds by its build; the page itself, the texts and the manifest's icons by their names.
    plain = {"index.html", "LICENSES.txt", "NOTICE.txt", "THIRD-PARTY-NOTICES.md"}
    files = [f.name if f.name in plain else f.name + v for f in sorted(out.iterdir())] + ["icon.svg", "icon-192.png", "icon-512.png"]
    s = (here / "host/sw.js").read_text()
    # The worker is another when any file is.
    every = hashlib.sha256(b"".join(hashlib.sha256(f.read_bytes()).digest() for f in sorted(out.iterdir()))).hexdigest()[:12]
    (out / "sw.js").write_text(s.replace("@@BUILD", f"{v[3:]} {every}").replace("['@@FILES']", json.dumps(files)))
for f in sorted(out.iterdir()): print(hashlib.sha256(f.read_bytes()).hexdigest(), f.stat().st_size, f.name)
