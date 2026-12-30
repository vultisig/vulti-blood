#!/usr/bin/env python3
"""The app's own page (page/app.html) as the files that are published, in a new folder.
   out.py <folder>
app.html becomes index.html. Its own content policy is left out: where the page is published the host sends one, and puts a script of its own into the
page (for downloads) that ours would stop. The languages go as JSON (words.json, base64): the host gives a .pack to no visitor of a public link. Everything else is page/'s, byte for byte. test.cjs runs on that folder: PAGE=<folder> APP=1."""
import base64, json, re, shutil, subprocess, sys, hashlib
from pathlib import Path
here = Path(__file__).resolve().parent; page = here / "page"; out = Path(sys.argv[1])
subprocess.run([sys.executable, str(here / "stamp.py"), "--check"], check=True)
if out.exists() and any(out.iterdir()): sys.exit(f"{out} is not empty")
out.mkdir(parents=True, exist_ok=True)
t = (page / "app.html").read_text()
t, n = re.subn(r"<!-- Nothing but this folder's own files is ever asked for\. -->\n<meta http-equiv=\"Content-Security-Policy\"[^\n]*\n", "", t)
assert n == 1
(out / "index.html").write_text(t)
for f in sorted(page.iterdir()):
    if f.name not in ("index.html", "app.html"): shutil.copyfile(f, out / f.name)
w = (out / "worker.js").read_text(); a = "get('words.pack')"
assert w.count(a) == 1
(out / "worker.js").write_text(w.replace(a, "get('words.json').then(b => Uint8Array.from(atob(JSON.parse(new TextDecoder().decode(b))[0]), c => c.charCodeAt(0)).buffer)"))
(out / "words.json").write_text(json.dumps([base64.b64encode((out / "words.pack").read_bytes()).decode()])); (out / "words.pack").unlink()
for f in ("NOTICE", "THIRD-PARTY-NOTICES.md"): shutil.copyfile(here.parent / f, out / (f if "." in f else f + ".txt"))
for f in sorted(out.iterdir()): print(hashlib.sha256(f.read_bytes()).hexdigest(), f.stat().st_size, f.name)
