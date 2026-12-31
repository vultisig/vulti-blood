#!/usr/bin/env python3
"""Says in the page which build it is, and names each of its files by that build, so that no browser shows one of yesterday's.
   stamp.py [commit of the app]   writes it (build.sh does); without one the commit that stands there is kept
   VB_MADE=<text>                 what the module was made with, as build.sh says it; without it what stands there is kept
   stamp.py --check               exit 1 if a file was changed since"""
import hashlib, os, re, sys, time
from pathlib import Path
# VB_PAGE: another copy of the page (a release build stamps its own, outside the checkout). SOURCE_DATE_EPOCH: the time to say, for the same bytes twice.
P = Path(os.environ.get("VB_PAGE") or Path(__file__).resolve().parent / "page")
NAMES = ["index.html", "app.html", "demo.css", "demo.js", "worker.js", "hiding.js", "helper.js", "machine.js", "link.js", "draw.js", "keep.js", "zip.js", "jobs.js", "around.js", "programs.js", "samples.js", "help.json", "words.pack", "hide.wasm", "demo.wasm"]
V, LINE = re.compile(r"\?v=[0-9a-f]*"), re.compile(r'(<p id="build">)(.*?)(</p>)')
texts = {n: (P / n).read_text() for n in NAMES if not n.endswith((".wasm", ".json", ".pack"))}
h = hashlib.sha256()
for n in NAMES:
    h.update(n.encode() + b"\0")
    h.update((P / n).read_bytes() if n not in texts else LINE.sub(r"\1\3", V.sub("?v=", texts[n])).encode())
no, old = h.hexdigest()[:8], LINE.search(texts["index.html"]).group(2)
if "--check" in sys.argv:
    ok = f"Build {no}," in old and all(v == "?v=" + no for t in texts.values() for v in V.findall(t))
    print(old, "" if ok else f"but the files are {no}: run stamp.py")
    sys.exit(0 if ok else 1)
app = sys.argv[1] if len(sys.argv) > 1 else (re.search(r"app ([0-9a-f]+)", old) or [0, "unknown"])[1]
made = os.environ.get("VB_MADE") or (re.search(r" UTC\. (Made with .*)\.$", old) or [0, ""])[1]
line = f"Build {no}, app {app}, {time.strftime('%Y-%m-%d %H:%M', time.gmtime(int(os.environ["SOURCE_DATE_EPOCH"]) if os.environ.get("SOURCE_DATE_EPOCH") else None))} UTC" + (f". {made}." if made else "")
for n, t in texts.items():
    t = V.sub("?v=" + no, t)
    (P / n).write_text(LINE.sub(lambda m: m[1] + line + m[3], t) if n.endswith(".html") else t)
print(line)
