#!/usr/bin/env python3
"""Whether a short text is wiped with its field. Linux, as root or the program's own user. About 40 seconds.
  pasted.py <vulti-ui, built with --release> <folder walk.sh made>
A new login gets a name and a password with `pastefile`, is saved or given up, the vault is locked, and the whole process is searched for each text, in UTF-8 and UTF-16.
Test values only; prints counts and places, never what lies there.
Ends with 1 if a password is there after Lock, or is not in exactly one place before it."""
import os, re, shutil, signal, subprocess, sys, tempfile, time
from pathlib import Path
app, base = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve() / "wrong"
OPEN = "wait\tlocked\t8\npress\tUnlock\nwait\tkeyopen\t3\ndrop\tpicture.png\nwait\temergencyopen\t20\ntype\tVault name\tblood test one\npress\tOpen\nwait\tunlocked\t10\n"
PASTE = "nav\tadd\ntype\t#0\telm.example\npastefile\t#1\tpasted-name\npastefile\t#2\tpasted-password\n"
LOCK, HOLD = "sleep\t1\npress\tLock\nwait\tlocked\t5\n", "hold\t4\nend\n"
# Written so that neither this file nor the search has them whole.
FIND = {"name": "mira@" + "post.example", "password": "Quill-7? " + "heron gate"}

def places(pid):
    out = {k: [] for k in FIND}
    with open(f"/proc/{pid}/mem", "rb", 0) as mem:
        for line in open(f"/proc/{pid}/maps"):
            m = re.match(r"([0-9a-f]+)-([0-9a-f]+) (r\S+) \S+ \S+ \S+\s*(.*)", line)
            if not m or "[v" in m[4] or "w" not in m[3]: continue
            a, b = int(m[1], 16), int(m[2], 16)
            try: mem.seek(a); d = mem.read(b - a)
            except OSError: continue
            for k, v in FIND.items():
                for w in (v.encode(), v.encode("utf-16-le")):
                    at = d.find(w)
                    while at >= 0: out[k].append(f"{m[4] or 'mapped'} {a + at:x}"); at = d.find(w, at + 1)
    return out

def run(name, script):
    with tempfile.TemporaryDirectory(prefix="pasted") as t:
        at = Path(t) / "v"; shutil.copytree(base, at); (at / "held").unlink(missing_ok=True)
        (Path(t) / "s.txt").write_text(OPEN + script + HOLD)
        for k, v in FIND.items(): (at / f"pasted-{k}").write_text(v)
        p = subprocess.Popen([app, "walk", at, Path(t) / "s.txt"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        end = time.time() + 60
        while not (at / "held").exists():
            if p.poll() is not None or time.time() > end: p.kill(); sys.exit(f"{name}: it did not get there\n" + p.stdout.read().decode(errors="replace")[-1500:])
            time.sleep(0.05)
        time.sleep(0.3); p.send_signal(signal.SIGSTOP); found = places(p.pid); p.send_signal(signal.SIGCONT)
        said = p.communicate()[0].decode(errors="replace"); wrong = [l for l in said.splitlines() if l.startswith("FAIL")]
        if wrong or "\nok   end" not in said: sys.exit(f"{name}: did not go as written: " + "; ".join(wrong))
    return found

bad = 0
f = run("in the form", PASTE)
print("in the form: " + ", ".join(f"{k} {len(v)}" for k, v in f.items()))
if not all(f.values()): sys.exit("the search does not find what is there")
# The field's own, and no second one. (A second one may be written over by the time of Lock, on one machine and not on another.)
if len(f["password"]) != 1: print("FAIL  in the form: the password is in more than one place"); bad = 1
for name, script in [("saved, and locked", PASTE + "press\tSave\n" + LOCK), ("given up, and locked", PASTE + "press\tCancel\n" + LOCK)]:
    f = run(name, script); left = f["password"]; bad |= bool(left)
    print(("FAIL  " if left else "ok    ") + name + ": " + ", ".join(f"{k} {len(v)}" for k, v in f.items()) + "".join("\n      " + w for w in left))
sys.exit(bad)
