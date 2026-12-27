#!/usr/bin/env python3
"""Copies of the app with one thing broken in each: the walks must notice every one, or their silence means nothing.
  broken.py <a workspace of its own> <folder> [part of a name ...]      BLOOD_SRC, BLOOD_STD_STORE as build.sh wants them
A line for each: what was said first, the seconds until then, or NOT NOTICED. Exit 1 with one that was not. The whole copy is walked first: it must be quiet."""
import os, re, subprocess, sys, time
from pathlib import Path
here = Path(__file__).resolve().parent; ws = Path(sys.argv[1]).resolve(); out = Path(sys.argv[2]).resolve(); want = sys.argv[3:]
SECONDS = 90
# name, file under app/, what is there once, what comes in its place, walks by kind, a word of the fault
COPIES = [
    ("whole", None, "", "", ("1h", "2"), None),
    ("a refused write is said to have gone well", "core/stored.blood", "if !app.device.again(f, body(n.bytes)) { good = false }", "let _ = app.device.again(f, body(n.bytes))", ("1h",), ""),
    ("a save while locked is not written, and said to be", "core/inbox.blood", 'if !app.device.Disk.write("$at.bin", item) { fail app.stored.unwritten() }', "", ("1", "2"), "LOST"),
    ("Lock leaves what was typed", "state.blood", "    for t in mut s.typed { t.wipe() }\n", "", ("1",), "secret"),
    ("Lock does not close the vault's entries", "core/session.blood", "    o.contents.wipe()\n    o.stored.end()\n    let v = o.version + 1\n    o = Open.none()\n    o.version = v", "    o.stored.end()\n    o.unlocked = 0\n    o.index = 0", ("1",), ""),
    ("an edit keeps no past password", "work.blood", "        e = it.entry() ?? { fail app.call.Fault { tag: app.call.BROKEN, why: \"entry\" } }\n    } else {", "        e = it.entry() ?? { fail app.call.Fault { tag: app.call.BROKEN, why: \"entry\" } }\n        e.password_history = []\n    } else {", ("1", "2"), "LOST"),
    ("opening a page changes the login", "state.blood", "            s.use_now(id)\n            s.hide()\n            s.path.push(.Entry { id })", "            s.use_now(id)\n            s.hide()\n            s.todo.push(.Retire { id: id.clone(), on: true })\n            s.path.push(.Entry { id })", ("1",), "looks"),
    ("Delete takes the wrong one", "state.blood", "if s.sheet is .AskDelete { id } { let i = id.clone(); s.todo.push(.Delete { id: i })", "if s.sheet is .AskDelete { id } { let i = id.clone(); if s.open.contents.entries.len() > 1 { i = s.open.contents.entries[if s.open.contents.entries[0].id == i { 1 } else { 0 }].id.clone() }; s.todo.push(.Delete { id: i })", ("1",), ""),
    ("a text is cut inside a character", "screens/scan.blood", "t.len() >= 10 && t.is_char_boundary(10) &&", "t.len() >= 10 &&", ("1", "2"), "TRAP"),
    ("a refused save starts again at once", "saves.blood", "    if fault.is_some() { s.own_uses.seen = s.open.version }\n", "", ("1h",), "rest"),
]
bad = 0; out.mkdir(parents=True, exist_ok=True)
subprocess.run([here / "build.sh", ws, out / "none", "--check"], check=True, stdout=subprocess.DEVNULL)
for name, file, old, new, kinds, word in COPIES:
    if want and not any(w in name for w in want): continue
    f = ws / "app" / file if file else None; was = f.read_text() if f else ""
    if f and was.count(old) != 1: print(f"CANNOT BREAK   {name}: its line is there {was.count(old)} times", flush=True); bad += 1; continue
    try:
        if f: f.write_text(was.replace(old, new))
        app = out / "walker"
        b = subprocess.run([here / "build.sh", ws, app, "--debug"], env=dict(os.environ, VB_MADE="1"), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        if b.returncode: print(f"DOES NOT BUILD {name}: " + b.stdout.strip()[-400:], flush=True); bad += 1; continue
        since = time.time(); said = None; seed = 1; walks = 0
        while time.time() - since < SECONDS and not said:
            kind = kinds[walks % len(kinds)]
            try: r = subprocess.run([app, "many", str(seed), "1", "200", kind[0]] + (["harsh"] if "h" in kind else []), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60)
            except subprocess.TimeoutExpired: said = "HANG"; break
            t = r.stdout.decode(errors="replace"); walks += 1; seed += 1
            m = re.search(r"(?m)^BEGIN\t\d+\t\d+\t(.*)$", t)
            if m: said = m[1]
            elif r.returncode not in (0, 1): said = "TRAP " + next((l for l in t.splitlines() if "trap" in l), "")[:150]
        took = f"{walks} walks, {time.time() - since:.0f} s"
        if word is None: ok = not said; line = "quiet" if ok else "NOT QUIET: " + said
        else: ok = bool(said) and word in said; line = said or "NOT NOTICED"
        print(f"{'ok ' if ok else 'BAD'} {name}: {line[:170]} ({took})", flush=True); bad += not ok
    finally:
        if f: f.write_text(was)
print(f"{bad} wrong"); sys.exit(1 if bad else 0)
