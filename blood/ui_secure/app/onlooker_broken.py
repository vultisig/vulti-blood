#!/usr/bin/env python3
"""Broken copies of the app, which onlooker.py must notice on one device: each is built (three minutes on 4 cores) and looked at.
  onlooker_broken.py <folder workspace.sh made> <folder devices.sh made> <new folder> [only names with this]"""
import shutil, subprocess, sys
from pathlib import Path
ws, made, to = (Path(a).resolve() for a in sys.argv[1:4]); only = "".join(sys.argv[4:5]); here = Path(__file__).resolve().parent; to.mkdir(); missed = 0
ALL = [
("no job for Get's stores when nothing changed", "jobs.blood", "            w.agent = true\n", "            if w.had == app.quick.made_of(w)? { return .Done }\n            w.agent = true\n"),
("a store that Lock ends writes nothing", "jobs.blood", "                app.stored.agent_again(); app.stored.stores_again(); app.places.even()\n                fail e\n", "                fail e\n"),
("the decoy does nothing in its place", "work.blood", "{ let _ = s.start(.Vault, .Again); return }", "{ return }"),
("the decoy leaves the agent's files", "jobs.blood", ".Again => { app.stored.agent_again(); ", ".Again => { "),
("the tags' month stays", "core/beside.blood", '            if number(m, "from") + TAGS_REACH == number(m, "seen") { m.set_num("from", now - TAGS_REACH) }\n', ""),
("Get reads its own store alone", "core/quick.blood", "    for f in [STORE, DECOY] { let _ = app.device.Disk.read(f) }\n", ""),
("the decoy reads the roster at each turn", "core/auto.blood", "    if s.sharing.auto.book_of != s.open.unlocked {", "    if true {"),
("a round leaves what it does not change", "core/stored.blood", "} else { same_again(f) }\n            continue", "}\n            continue"),
("the vault's public file is written each time", "core/places.blood", "app.device.Disk.read(name) == .Some(bytes.to_vec()) || put", "put"),
]
for n, (name, file, old, new) in enumerate(a for a in ALL if only in a[0]):
    d = to / str(n); shutil.copytree(ws, d, symlinks=True); p = d / "app" / file; s = p.read_text()
    if s.count(old) != 1: missed += 1; print(f"{name}: its place is not in {file}"); continue
    p.write_text(s.replace(old, new)); b = subprocess.run(["blood", "build", "app.main", "--release", "-o", to / f"{n}-ui"], cwd=d / "app", capture_output=True, text=True); shutil.rmtree(d)
    if b.returncode: missed += 1; print(f"{name}: does not build\n{(b.stdout + b.stderr)[-600:]}"); continue
    r = subprocess.run([sys.executable, here / "onlooker.py", to / f"{n}-ui", made, "one"], capture_output=True, text=True); last = (r.stdout.strip() or r.stderr.strip()).splitlines()[-1]
    seen = r.returncode == 1 and "tell the vault" in last; missed += not seen; print(f"{'noticed' if seen else 'NOT NOTICED'}: {name}: {last}", flush=True)
sys.exit(1 if missed else 0)
