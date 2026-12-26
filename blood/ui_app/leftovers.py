#!/usr/bin/env python3
"""What a locked app still has of its vault in memory. Linux, as root or the program's own user.

  leftovers.py <vulti-ui> <folder walk.sh made>

Opens a copy of the walk's vault with its picture, looks at a login in every way (its page, Reveal, Copy, the form),
and searches the whole process: once held open, to show that the search finds, and once after Lock. The script that works
the app never has the password in it. Prints counts and places, never what lies there. Ends with 1 if the password is
still there after Lock."""
import os, re, shutil, signal, subprocess, sys, tempfile, time
from pathlib import Path

app, base = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve() / "wrong"
OPEN = "wait\tlocked\t8\npress\tUnlock\nwait\tkeyopen\t3\ndrop\tpicture.png\nwait\temergencyopen\t20\ntype\tVault name\tblood test one\npress\tOpen\nwait\tunlocked\t10\n"
LOOK = "openentry\tamber.example\npress\tReveal\ntree\n%spress\tEdit\ntree\npress\tCancel\nnav\tback\n"
# Written so that neither this file nor the search has them in one piece.
FIND = {"password": "Test-1!" + "amber lamp", "password, 8 bytes of it": "1!am" + "ber ", "notes": "first " + "note é ✓", "username": "ada@" + "mail.example"}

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
                w, at = v.encode(), d.find(v.encode())
                while at >= 0:
                    out[k].append((m[4] or "mapped", a + at)); at = d.find(w, at + 1)
    return out

def run(name, script):
    with tempfile.TemporaryDirectory(prefix="leftovers") as t:
        at = Path(t) / "v"; shutil.copytree(made, at)
        (Path(t) / "s.txt").write_text(script)
        p = subprocess.Popen([app, "walk", at, Path(t) / "s.txt"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        end = time.time() + 60
        while not (at / "held").exists():
            if p.poll() is not None or time.time() > end: p.kill(); sys.exit(f"{name}: it did not get there\n" + p.stdout.read().decode(errors="replace")[-1500:])
            time.sleep(0.05)
        time.sleep(0.3); p.send_signal(signal.SIGSTOP); found = places(p.pid); p.send_signal(signal.SIGCONT)
        well(name, p.communicate()[0])
    print(f"{name}: " + ", ".join(f"{k} {len(v)}" for k, v in found.items()))
    return found

def well(name, out):
    bad = [l for l in out.decode(errors="replace").splitlines() if l.startswith("FAIL")]
    if bad or b"\nok   end" not in out: sys.exit(f"{name}: did not go as written: " + "; ".join(bad))

# The login is made by a run of its own, whose script has the password in it.
room = tempfile.TemporaryDirectory(prefix="leftovers"); made = Path(room.name) / "made"
shutil.copytree(base, made); (made / "held").unlink(missing_ok=True)
first = Path(room.name) / "first.txt"
first.write_text(OPEN + f"nav\tadd\ntype\t#0\twww.amber.example\ntype\t#1\t{FIND['username']}\ntype\t#2\t{FIND['password']}\ntype\t#3\t{FIND['notes']}\npress\tSave\nwaitentries\t1\t8\nend\n")
well("the login", subprocess.run([app, "walk", made, first], stdout=subprocess.PIPE, stderr=subprocess.STDOUT).stdout)

VERBOSE = len(sys.argv) > 3
COPY = "press\tCopy password\n"
missed = [k for k, v in run("open", OPEN + LOOK % COPY + "hold\t4\nend\n").items() if not v]
if missed: sys.exit("the search does not find what is there: " + ", ".join(missed))
bad = 0
for name, what in [("locked, only opened", ""), ("locked, page, Reveal, form", LOOK % ""), ("locked, and copied", LOOK % COPY)]:
    f = run(name, OPEN + what + "press\tLock\nwait\tlocked\t5\nhold\t4\nend\n")
    for k, v in f.items() if VERBOSE else []:
        for where, at in v: print(f"    {k}: {where} {at:x}")
    if f["password"] or f["password, 8 bytes of it"]: bad = 1
sys.exit(bad)
