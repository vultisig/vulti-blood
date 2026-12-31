#!/usr/bin/env python3
"""Looks into every block for ANY 8 bytes of a password as it is given back, while the tests that search the memory run. Linux; about a minute.
  pieces.py <folder made by blood/ui_app/workspace.sh> [--release]
The tests themselves see a piece only when nothing has used its block again before they look: on Blood 0.0.27 one that is left every time failed 3 runs of 10.
Blood's own cache of blocks stays on, as in the app: without it that piece was never there. A block that waits in that cache is not looked at.
Ends with 1 for any place."""
import os, shutil, subprocess, sys, tempfile
from pathlib import Path
root = Path(__file__).resolve().parents[3]; ws = Path(sys.argv[1]).resolve(); room = Path(tempfile.mkdtemp(prefix="pieces")); so = room / "freed.so"
clang = next(c for c in ("clang-23", "clang-19", "clang-18", "clang") if shutil.which(c))
subprocess.run([clang, "-std=c2x", "-O2", "-fno-omit-frame-pointer", "-shared", "-fPIC", root / "mac/blood-ffi/freed/freed.c", "-o", so, "-ldl"], check=True)
# app.wipes_tests.secret: these 15 bytes again and again, the last one the case's. A piece may begin at any of them.
with open(room / "words", "w") as f:
    for n in range(1, 5):
        p = (b"a secret " + bytes([35, 64, 113, 87, 55, 65 + n])) * 2
        for i in range(15): f.write(f"s{n}from{i},0 {p[i:i + 8].hex()}\n")
bad = 0
for test in ("leaves no copy of a password in memory", "leave no copy in memory", "leaves none of its text in memory", "nothing of the password stays in memory"):
    out = room / test.replace(" ", "_")
    env = dict(os.environ, LD_PRELOAD=str(so), FREED_TO=str(out), FREED_ONLY=".k2-test", FREED_WORD=str(room / "words"), FREED_CACHE="1", BLOOD_KEEP_SYMS="1", BLOOD_NO_VERDICT_CACHE="1")
    r = subprocess.run(["blood", "test", "app", "-k", test, "--engine", "native", "--timeout", "300", *sys.argv[2:]], cwd=ws, env=env, capture_output=True, text=True); said = r.stdout + r.stderr
    if not Path(f"{out}.watched").exists() or "executed=1 " not in said or "failed=0" not in said: sys.exit(f"{test}: nothing was learned\n" + said[-1500:])
    places = subprocess.run([sys.executable, root / "mac/blood-ffi/freed/places.py", out], capture_output=True, text=True).stdout.splitlines()[:-1]
    print(("FAIL  " if places else "ok    ") + f"{test}: {len(places)} places")
    for l in places: print("    " + l[:400])
    bad |= bool(places)
shutil.rmtree(room); sys.exit(bad)
