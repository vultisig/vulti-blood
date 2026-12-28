#!/usr/bin/env python3
"""The real program opens one vault, looks at a login in every way and locks, again and again, and the vault stays as it is: its memory, handles and
threads after each part of the cycles should stay too. Linux.   cycle.py <vulti-ui> <folder walk.sh made> [cycles]"""
import os, shutil, subprocess, sys, tempfile, time
from pathlib import Path
app, made, n = os.path.abspath(sys.argv[1]), Path(sys.argv[2]), int(sys.argv[3]) if len(sys.argv) > 3 else 40
OPEN = ["press\tUnlock", "drop\tpicture.png", "wait\temergencyopen\t20", "type\tVault name\tblood test one", "press\tOpen", "wait\tunlocked\t10"]
FIRST = OPEN + ["nav\tadd", "type\t#0\tone.example", "type\t#1\tada", "type\t#2\tmade-up-lamp", "press\tSave", "nav\tback", "lock"]
AGAIN = OPEN + ["openentry\tone.example", "press\tReveal", "press\tCopy password", "press\tEdit", "press\tCancel", "nav\tback", "nav\tsettings", "nav\tback", "wheel", "lock", "hold\t1"]
with tempfile.TemporaryDirectory(prefix="cycle") as t:
    d = Path(t) / "v"; shutil.copytree(made / "wrong", d); held = d / "held"; held.unlink(missing_ok=True)
    (d / "s.txt").write_text("\n".join(FIRST + AGAIN * n) + "\n")
    p = subprocess.Popen([app, "walk", d, d / "s.txt"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT); since = time.time(); k = 0
    print("cycle\tseconds\tkB\thandles\tthreads")
    while p.poll() is None:
        time.sleep(0.01)
        if not held.exists(): continue
        k += 1   # it waits a second now, locked
        s = dict(l.split(":", 1) for l in open(f"/proc/{p.pid}/status") if ":" in l)
        if k in (1, 2, 5) or k % max(1, n // 10) == 0: print(k, round(time.time() - since), s["VmRSS"].split()[0], len(os.listdir(f"/proc/{p.pid}/fd")), s["Threads"].strip(), sep="\t", flush=True)
        held.unlink()
    said = p.communicate()[0].decode(errors="replace"); bad = [l for l in said.splitlines() if l.startswith("FAIL")]
    print(f"{k} cycles, ended with {p.returncode}, {len(bad)} lines did not go" + ("" if not bad else ": " + bad[0]))
