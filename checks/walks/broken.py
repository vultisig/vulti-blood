#!/usr/bin/env python3
"""Copies of the app with one thing broken in each: the walks must notice every one, or their silence means nothing.
  broken.py <a workspace of its own> <folder> [part of a name ...]      BLOOD_SRC, BLOOD_STD_STORE as build.sh wants them
A line for each: what was said first, the seconds until then, or NOT NOTICED. Exit 1 with one that was not. The whole copy is walked first: it must be quiet."""
import concurrent.futures as cf, os, re, subprocess, sys, time
from pathlib import Path
here = Path(__file__).resolve().parent; ws = Path(sys.argv[1]).resolve(); out = Path(sys.argv[2]).resolve(); want = sys.argv[3:]
SECONDS = 100
# name, file under app/, what is there once, what comes in its place, walks by kind, a word of the fault
COPIES = [
    ("whole", None, "", "", ("1h", "2"), None),
    ("a refused write is said to have gone well", "core/stored.blood", "if !app.device.again(f, body(n.bytes)) { good = false }", "let _ = app.device.again(f, body(n.bytes))", ("1h",), ""),
    ("a save while locked is not written, and said to be", "core/inbox.blood", 'if !app.device.Disk.write("$at.bin", item) { fail app.stored.unwritten() }', "", ("1", "2"), "LOST"),
    ("Lock leaves what was typed", "state.blood", "    for t in mut s.typed { t.wipe() }\n", "", ("1",), "secret"),
    ("Lock leaves the page that was open", "state.blood", "    s.path = []\n    s.menu = 0\n    s.letter = \"\"\n", "    s.menu = 0\n    s.letter = \"\"\n", ("1",), "page"),
    ("an edit keeps the old password", "work.blood", "        e.password = vault.text.own(password)\n", "        e.password = vault.text.own(before.password)\n", ("1", "2"), "LOST"),
    ("opening a page changes the login", "state.blood", "            s.use_now(id)\n            s.hide()\n            s.path.push(.Entry { id })", "            s.use_now(id)\n            s.hide()\n            s.todo.push(.Retire { id: id.clone(), on: true })\n            s.path.push(.Entry { id })", ("1",), "looks"),
    ("Delete takes the wrong one", "state.blood", "s.todo.push(.Delete { id: i }); s.sheet = .None; s.up()", "let other = if s.open.contents.entries.len() > 1 && s.open.contents.entries[0].id == i { s.open.contents.entries[1].id.clone() } else { s.open.contents.entries[0].id.clone() }; s.todo.push(.Delete { id: other }); s.sheet = .None; s.up()", ("1",), "Delete was said"),
    ("a text is cut inside a character", "screens/scan.blood", "t.len() >= 10 && t.is_char_boundary(10) &&", "t.len() >= 10 &&", ("1", "2"), "TRAP"),
    ("a refused save starts again at once", "saves.blood", "    if fault.is_some() { s.own_uses.seen = s.open.version }\n", "", ("1h",), "rest"),
    # Between devices.
    ("what a linked device sends is not taken in", "flow.blood", "        let _ = app.call.checked(256, |mut out| mac.log.vb_mac_vault_log_apply(s.open.stored.log, s.open.stored.vault, d, mut out))?\n", "", ("2", "3"), ""),
    ("the saves of a locked device are taken and dropped", "core/auto.blood", "if c.member.is_empty() { app.session.add(s.open.stored.log, c.item[8..])? }", "if c.member.is_empty() { }", ("2", "3"), "LOST"),
    ("a change is not told to the linked device", "flow.blood", 'try { s.flow.ch.send(app.link.message("changed"))? } catch { _ => s.flow.end() }', "", ("2", "3"), "same"),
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
        since = time.time(); said = None; walks = 0
        def one(seed):
            kind = kinds[seed % len(kinds)]
            try: r = subprocess.run([app, "many", str(seed), "1", "200", kind[0]] + (["harsh"] if "h" in kind else []), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60)
            except subprocess.TimeoutExpired: return "HANG"
            t = r.stdout.decode(errors="replace"); m = re.search(r"(?m)^BEGIN\t\d+\t\d+\t(.*)$", t)
            if m: return m[1]
            return None if r.returncode in (0, 1) else "TRAP " + next((l for l in t.splitlines() if "trap" in l), "")[:150]
        with cf.ThreadPoolExecutor(os.cpu_count()) as pool:
            while time.time() - since < SECONDS and not said:
                came = list(pool.map(one, range(walks + 1, walks + 1 + os.cpu_count()))); walks += len(came); said = next((c for c in came if c), None)
        took = f"{walks} walks, {time.time() - since:.0f} s"
        if word is None: ok = not said; line = "quiet" if ok else "NOT QUIET: " + said
        else: ok = bool(said) and word in said; line = said or "NOT NOTICED"
        print(f"{'ok ' if ok else 'BAD'} {name}: {line[:170]} ({took})", flush=True); bad += not ok
    finally:
        if f: f.write_text(was)
print(f"{bad} wrong"); sys.exit(1 if bad else 0)
