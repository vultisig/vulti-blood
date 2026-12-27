#!/usr/bin/env python3
"""Looks into every block the whole app frees while a script works it, for each secret of the walk's vault (freed.c, freed.py). Linux.
  walk_freed.py <vulti-ui, built with --symbols> <folder walk.sh made>      from a checkout with walk.patch applied
The script opens the vault, shows, copies, edits and saves each kind of item, asks as the browser does, locks, and asks again; it holds no secret itself.
A place in `walk.Walk` is this walk's own. Names (user name, file name, a note's title) are counted, and are freed as they are: known. So is a text file's preview (file_peek, `wrapped`): open. Ends with 1 for any other."""
import json, os, re, shutil, subprocess, sys, tempfile
from pathlib import Path
here = Path(__file__).absolute().parent.parent; app, base = (Path(a).resolve() for a in sys.argv[1:3])
room = Path(tempfile.mkdtemp(prefix="walkfreed")); so = room / "freed.so"
subprocess.run([shutil.which("clang-23") or "clang", "-std=c2x", "-O2", "-fno-omit-frame-pointer", "-shared", "-fPIC", here / "freed.c", "-o", so, "-ldl"], check=True)
src = (here.parent / "ui_app/leftovers.py").read_text(); argv, sys.argv = sys.argv, ["leftovers.py", str(app), str(base)]
g = {}; exec(src[:src.index("VERBOSE =")], g); sys.argv = argv  # the words, and a vault that has them
ask = lambda *n: "".join(f"browser\t{k}.json\n" for k in n)
note = "press\tFiles\npress\tslow heron\nsleep\t1\nread\npress\tLink\nsleep\t1\nread\n"
script = room / "s.txt"
script.write_text(g["OPEN"] + g["LOOK"] % "press\tCopy password\n" + "press\tFiles\npress\tquiet-ledger\nsleep\t1\nnav\tback\npress\tPasswords\n" + g["SAVED"] + ask("query", "find") + note
    + "lock\nwait\tlocked\t5\n" + ask("query", "find", "save", "code", "edit") + "end\n")
bad = 0
for k, v in g["FIND"].items():
    if "8 bytes" in k: continue
    d = room / "v"; shutil.rmtree(d, ignore_errors=True); shutil.copytree(g["made"], d)
    for n, a in g["ASKS"].items(): (d / f"{n}.json").write_text(json.dumps({**a, **({"username": "bob"} if n in ("edit", "code") else {})}))  # SAVED has renamed it
    for f in room.glob("out*"): f.unlink()
    w = "".join("%02x" % (b ^ 0x5A) for b in v.encode("latin-1" if k == "its bytes" else "utf-8"))
    # Twelve in a row: six are in the app's own words too.
    env = dict(os.environ, FREED_PIECE="12" if len(v) >= 12 else "8", FREED_ONLY=app.name, FREED_TO=str(room / "out"), FREED_WORD=w, LD_PRELOAD=str(so))
    said = subprocess.run([app, "walk", d, script], env=env, capture_output=True, text=True).stdout
    if "FAIL" in said or "\nok   end" not in said: sys.exit(f"{k}: did not go as written\n" + "\n".join(l for l in said.splitlines() if l.startswith("FAIL")))
    if not (room / "out.watched").exists(): sys.exit(f"{k}: nobody looked")
    found = subprocess.run([sys.executable, here / "freed.py", room / "out"], capture_output=True, text=True).stdout
    places = [p for p in re.split(r"(?m)^UTF-", found)[1:] if "walk.Walk" not in p.split("\n")[1]]
    known = k in ("username", "file name", "a note's text", "file")
    print(f"{k}: {len(places)} places" + (" (known)" if known and places else ""))
    if places and not known:
        bad = 1
        for p in places: print("    " + " < ".join(re.sub(r"_[0-9a-f]{12,}$", "", l.strip()) for l in p.split("\n")[1:6]))
shutil.rmtree(room); sys.exit(bad)
