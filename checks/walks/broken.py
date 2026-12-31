#!/usr/bin/env python3
"""Copies of the app with one thing broken in each: the walks must notice every one, or their silence means nothing.
  broken.py <a workspace of its own> <folder> [part of a name ...]      BLOOD_SRC, BLOOD_STD_STORE as build.sh wants them
A line for each: what was said first, the seconds until then, or NOT NOTICED. Exit 1 with one that was not. The whole copy is walked first: it must be quiet."""
import concurrent.futures as cf, os, re, subprocess, sys, time
from pathlib import Path
here = Path(__file__).resolve().parent; ws = Path(sys.argv[1]).resolve(); out = Path(sys.argv[2]).resolve(); want = sys.argv[3:]
SECONDS = int(os.environ.get("SECONDS_EACH", "100"))
# name, file under app/, what is there once, what comes in its place, walks by kind, a word of the fault
COPIES = [
    ("whole", None, "", "", ("1h", "2"), None),
    ("a refused write is said to have gone well", "core/stored.blood", "if !app.device.again(f, body(n.bytes)) { good = false }", "let _ = app.device.again(f, body(n.bytes))", ("1h",), ""),
    ("a save while locked is not written, and said to be", "core/inbox.blood", 'if !app.device.Disk.write("$at.bin", item) { fail app.stored.unwritten() }', "", ("1", "2"), "LOST"),
    ("Lock leaves what was typed", "state.blood", "    for t in mut s.typed { t.wipe() }\n", "", ("1",), "secret"),
    ("Lock leaves the page that was open", "state.blood", "    s.path = []\n    s.menu = 0\n    s.letter = \"\"\n", "    s.menu = 0\n    s.letter = \"\"\n", ("1",), "page"),
    ("an edit keeps the old password", "work.blood", "        e.password = vault.text.own(password)\n", "        e.password = vault.text.own(before.password)\n", ("1", "2"), "password"),
    ("opening a page changes the login", "state.blood", "            s.use_now(id)\n            s.hide()\n            s.path.push(.Entry { id })", "            s.use_now(id)\n            s.hide()\n            s.todo.push(.Retire { id: id.clone(), on: true })\n            s.path.push(.Entry { id })", ("1",), "looks"),
    ("Delete takes the wrong one", "state.blood", "s.todo.push(.Delete { id: i }); s.sheet = .None; s.up()", "let other = if s.open.contents.entries.len() > 1 && s.open.contents.entries[0].id == i { s.open.contents.entries[1].id.clone() } else { s.open.contents.entries[0].id.clone() }; s.todo.push(.Delete { id: other }); s.sheet = .None; s.up()", ("1",), "Delete was said"),
    ("a text is cut inside a character", "screens/scan.blood", "    let link = is_setup_link(t)\n", "    let link = t.len() >= 10 && t[0..10] == \"otpauth://\"\n", ("1", "2"), "TRAP"),
    # `b/04-list-stale` for main as it is now: its patch does not apply any more.
    ("the list is not made again after a save", "saves.blood", "    s.fill()\n    s.landed = true\n", "    s.landed = true\n", ("1", "2", "1h"), "the list shows"),
    # Between two people.
    ("another person is given what is not shared", "core/share.blood", "    let logins = app.shares.member_logins(", "    p.state.all = true\n    let logins = app.shares.member_logins(", ("4",), "never given"),
    ("another person's device keeps what it was given at first", "core/member.blood", "    app.quick.entries_into(STORE, p.entries, marks)?\n", "    if was.is_none() { app.quick.entries_into(STORE, p.entries, marks)? }\n", ("4",), ""),
    # A member's save that the vault may not take by itself (decision 72).
    ("a member's save that is refused is dropped", "core/share.blood", " == 1 { t.maybe.push(save) }", " == 1 { }", ("4", "4h"), "LOST"),
    ("a member's save is held untried", "core/share.blood", "is .Some(log) { t.log = log; t.held.push(save) }", "is .Some(log) { t.log = log }; t.held.push(save)", ("4", "4h"), "not shared"),
    ("a save that waits is marked as shared", "core/share.blood", "    let next = if t.ids.is_empty()", "    for e in s.open.contents.entries { if !t.held.is_empty() { t.ids.push(e.id.clone()) } }\n    let next = if t.ids.is_empty()", ("4", "4h"), "LEAK"),
    ("a member's own copy is gone as soon as it is sent", "core/member.blood", "let stays = app.device.Disk.read(\"$DIR/inbox/$n.mine\").is_some()\n", "let stays = false\n", ("4", "4h"), "LOST"),
    ("a member's save that cannot be read is thrown away", "core/member.blood", 'let b = app.device.Disk.read("$DIR/inbox/${x.1}.bin") ?? continue', 'let b = app.device.Disk.read("$DIR/inbox/${x.1}.bin") ?? { app.device.Disk.remove("$DIR/inbox/${x.1}.bin"); continue }', ("4r",), "could not be read, and is gone"),
    # What helpers are told.
    ("the browser is told whatever the person says", "core/device.blood", "s.mine = s.yes; s.yes })", "s.mine = true; true })", ("1",), "said no"),
    ("a bot is given all it asked for", "screens/d_bots.blood", "for l in a.logins { if s.system.bots.ticked.contains(l.id) { ids.push(l.id.clone()) } }", "for l in a.logins { ids.push(l.id.clone()) }", ("1",), "not ticked"),
    ("an agent's access is to more than was ticked", "screens/d_agent.blood", "for id in w.1 { app.agents.word(mut b, id) }", "for id in w.1 { app.agents.word(mut b, id) }\n                for e in s.open.contents.entries { app.agents.word(mut b, e.id) }", ("1",), "not given"),
    ("a helper's ask is dropped", "screens/d_work.blood", "                .Err(b) => give(s, a.n, move b)\n", "                .Err(b) => { let x = move b; x.zeroize() }\n", ("1",), "never answered"),
    # Between devices.
    ("what a linked device sends is not taken in", "flow.blood", "        let _ = app.call.checked(256, |mut out| mac.log.vb_mac_vault_log_apply(s.open.stored.log, s.open.stored.vault, d, mut out))?\n", "", ("2", "3"), ""),
    ("the saves of a locked device are taken and dropped", "core/auto.blood", "if c.member.is_empty() { app.session.add(s.open.stored.log, c.item[8..])? }", "if c.member.is_empty() { }", ("2", "3"), "LOST"),
    ("a change is not told to the linked device", "flow.blood", 'try { s.flow.ch.send(app.link.message("changed"))? } catch { _ => s.flow.end() }', "", ("2", "3"), "same"),
]
# Those of the screens sessions, each a patch from the top of the repository: any fault said counts.
for f in sorted((here / "broken").glob("*/*.patch")):
    # 04: above, for main as it is. 20: it shows in the memory alone, and memory.py is for that.
    if f.stem not in ("04-list-stale", "20-note-after-lock"): COPIES.append((f"{f.parent.name}/{f.stem}", f, "", "", ("1", "2", "1h"), ""))
bad = 0; out.mkdir(parents=True, exist_ok=True)
subprocess.run([here / "build.sh", ws, out / "none", "--check"], check=True, stdout=subprocess.DEVNULL)
# The unbroken app beside each: a fault that it says of the same walk is the model's own, and no broken copy is noticed by it.
control = out / "control"
subprocess.run([here / "build.sh", ws, control, "--debug"], env=dict(os.environ, VB_MADE="1"), check=True, stdout=subprocess.DEVNULL)
def said_by(app, kinds, seed):
    kind = kinds[seed % len(kinds)]
    try: r = subprocess.run([app, "many", str(seed), "1", "200", kind[0]] + (["harsh"] if "h" in kind else []), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60)
    except subprocess.TimeoutExpired: return "HANG"
    t = r.stdout.decode(errors="replace"); m = re.search(r"(?m)^BEGIN\t\d+\t\d+\t(.*)$", t)
    if m: return m[1]
    return None if r.returncode in (0, 1) else "TRAP " + next((l for l in t.splitlines() if "trap" in l), "")[:150]
for name, file, old, new, kinds, word in COPIES:
    if want and not any(w in name for w in want): continue
    patch = file if isinstance(file, Path) else None
    if patch:
        text = patch.read_text().replace("blood/ui_app/", "app/"); files = [ws / x for x in re.findall(r"(?m)^\+\+\+ b/(\S+)", text)]; kept = {x: x.read_text() for x in files if x.exists()}
        p = subprocess.run(["patch", "-s", "-p1", "-d", ws], input=text, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if p.returncode: print(f"CANNOT BREAK   {name}: " + p.stdout.strip()[:200], flush=True); bad += 1; [x.write_text(v) for x, v in kept.items()]; continue
    f = ws / "app" / file if file and not patch else None; was = f.read_text() if f else ""
    if f and was.count(old) != 1: print(f"CANNOT BREAK   {name}: its line is there {was.count(old)} times", flush=True); bad += 1; continue
    try:
        if f: f.write_text(was.replace(old, new))
        app = out / "walker"
        b = subprocess.run([here / "build.sh", ws, app, "--debug"], env=dict(os.environ, VB_MADE="1"), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        if b.returncode: print(f"DOES NOT BUILD {name}: " + b.stdout.strip()[-400:], flush=True); bad += 1; continue
        since = time.time(); said = None; walks = 0
        def one(seed):
            a = said_by(app, kinds, seed)
            if a and word is not None and said_by(control, kinds, seed):
                print(f"    seed {seed}: the unbroken app is faulted too ({a[:80]}): not counted", flush=True); return None
            return a
        with cf.ThreadPoolExecutor(os.cpu_count()) as pool:
            while time.time() - since < SECONDS and not said:
                came = list(pool.map(one, range(walks + 1, walks + 1 + os.cpu_count()))); walks += len(came); said = next((c for c in came if c), None)
        took = f"{walks} walks, {time.time() - since:.0f} s"
        if word is None: ok = not said; line = "quiet" if ok else "NOT QUIET: " + said
        else: ok = bool(said) and word in said; line = said or "NOT NOTICED"
        print(f"{'ok ' if ok else 'BAD'} {name}: {line[:170]} ({took})", flush=True); bad += not ok
    finally:
        if f: f.write_text(was)
        if patch: [x.write_text(v) for x, v in kept.items()]
print(f"{bad} wrong"); sys.exit(1 if bad else 0)
