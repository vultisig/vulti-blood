"""A vault of three made again and again, on three desktops of this computer in one closed network: each device lists each other one once, and goes on doing so.
  /usr/bin/python3.12 links_once.py INSTALLED [TIMES] [x11|wayland]     Several beside each other (a busy computer) find more than one alone."""
import os, shutil, subprocess as sp, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import people
from people import One
APP, TIMES, HOW, NAME = sys.argv[1] + "/bin/vulti-blood", int((sys.argv[2:] or [1])[0]), (sys.argv[3:] or ["x11"])[0], "trio test one"
def line(d): return next((x for x in d.names() if x.startswith("Linked to")), "")
def round_(n):
    W = tempfile.mkdtemp(prefix="vonce"); One.all.clear(); One.net = None; A, B, C = all_ = [One(HOW, f"{W}/{h}", h, APP) for h in ("anna-pc", "bert-pc", "cleo-pc")]
    try:
        for d in all_: d.tap("Continue", t=25); time.sleep(.4)
        A.tap("Add vault"); A.pick("This computer and two phones"); A.tap("Continue"); A.tap("Vault name"); A.type(NAME); A.tap("Vault name again"); A.type(NAME); A.tap("Create vault")
        A.has("Step 1 of 3, tester@anna-pc, Joined", wait=20); B.tap("Scan"); B.scan(A); A.has("Step 2 of 3, tester@bert-pc, Joined", wait=30); C.tap("Scan"); C.scan(A)
        for d in all_: d.has("Filling in browsers", wait=40); d.home()
        t0 = time.time(); quiet = None; seen = []
        # Each other one once, for 8 s without a change.
        while time.time() < t0 + 60 and not (quiet and time.time() > quiet + 8):
            now = [line(d).split(", Synced")[0] for d in all_]
            if not seen or now != seen[-1][1]: seen.append((round(time.time() - t0, 1), now))
            good = all(sorted(x for x in ("anna", "bert", "cleo") for _ in range(l.count(f"@{x}-pc"))) == sorted({"anna", "bert", "cleo"} - {d.host[:4]}) for d, l in zip(all_, now))
            quiet = (quiet or time.time()) if good else None; time.sleep(.5)
        people.ok(57, f"time {n}: each lists the two others, each once", bool(quiet), seen)
        if len(seen) > 1: print("     ", seen, flush=True)
    except Exception as e: people.ok("-", f"time {n} ran to its end", False, repr(e)[:300])
    finally:
        for d in reversed(all_): d.it.terminate(); d.it.wait(); d.close()
        shutil.rmtree(W, True)
for n in range(1, TIMES + 1): round_(n)
people.end()
