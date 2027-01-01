"""killed.py PROGRAMS [--torn] [--parts=4]      a login is changed and saved, and the app is ended by Windows (TerminateProcess) in the middle of that save, once at each of its steps on the
disk (kill.exe): before a file is made, synced, renamed, deleted or given its times, and after half of each write. After each: the next start opens the vault, the two other logins are
as they were, and the changed one is whole, as it was or as it was to be. --torn cuts the slots short after the kill, and the check must then fail. Test words alone.
A program that is ended, not a PC that loses its power: what the disk's own cache does is not tried. On Linux with WINE_BY=the script that starts Wine."""
import os, pathlib, shutil, subprocess, sys, tempfile, threading, time
flags = [a for a in sys.argv[1:] if a.startswith("--")]; p = pathlib.Path([a for a in sys.argv[1:] if a not in flags][0]).resolve(); parts = next((int(f[8:]) for f in flags if f.startswith("--parts=")), 4)
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent; t = pathlib.Path(tempfile.mkdtemp()).resolve(); by = [os.environ["WINE_BY"]] if "WINE_BY" in os.environ else []
def path(x): return ("Z:" if by else "") + str(x)
def run(*a):
    with tempfile.TemporaryFile() as f:   # a file, no pipe: under Wine the first program leaves servers that would hold it open
        subprocess.run([*by, str(a[0]), *map(str, a[1:])], stdout=f, stderr=subprocess.STDOUT, timeout=300); f.seek(0); return f.read().decode("utf-8", "replace").replace("\r", "")
def walk(v, lines, by_step=None, name="s.txt"):
    (v / name).write_text("".join(l + "\n" for l in lines + ["end"]), encoding="utf-8", newline="\n"); more = [] if by_step is None else [p / "kill.exe", by_step, path(v)]
    return run(*more, p / "vulti.exe", "walk", path(v), path(v / name))
OPEN = ["wait\tlocked\t8", "press\tUnlock", "wait\tkeyopen\t3", "drop\tpicture.png", "wait\temergencyopen\t20", "type\tVault name\tblood test one", "press\tOpen", "wait\tunlocked\t10"]
KEEP = [("birch.example", "bob", "Birch pass 5!"), ("localhost", "ada@mail.example", "Test-1!amber lamp")]
def new(h, u, w): return ["nav\tadd", f"type\t#0\t{h}", f"type\t#1\t{u}", f"type\t#2\t{w}", "press\tSave", "waitquick\t10"]
def tells_so(t): return "Your last change may not be saved" in t or "Could not save the vault" in t   # the second until 4446
def cedar(i): return f"cy{i}", f"cedar {i} " + "x" * (40 * (i % 5))
lock = threading.Lock(); good = bad = old_n = new_n = tells = 0
def check(ok, said):
    global good, bad
    with lock: good += bool(ok); bad += not ok; print("ok  " if ok else "FAIL", said, flush=True)
def save(v, i, step):
    """Another name and password of cedar's; the program is ended at the save's step. The steps that it came to, and the last line."""
    u, w = cedar(i); said = walk(v, OPEN + ["openentry\tcedar.example", "press\tEdit", f"type\t#1\t{u}", f"type\t#2\t{w}", "hold\t0", "press\tSave", "waitquick\t10", "state"], step); (v / "held").unlink(missing_ok=True)
    return [l for l in said.splitlines() if l.split(" ")[0].isdigit() and len(l.split(" ")) > 2], said
made = t / "made"; made.mkdir(); run(p / "vulti.exe", "plain", path(made / "42-totp.png")); said = run(p / "vulti.exe", "walk", path(made), path(root / "blood/ui_app/scripts/create.txt"))
said += walk(made, OPEN + [l for k in KEEP for l in new(*k)] + new("cedar.example", *cedar(0)) + ["waitentries\t3\t8", "press\tLock", "wait\tlocked\t5"]); check("FAIL" not in said and "ok   waitentries 3" in said, "a vault with three logins")
v = t / "whole"; shutil.copytree(made, v); steps, said = save(v, 1, 0); kinds = [s.split(" ")[1] for s in steps]
check("FAIL" not in said and "ended 0" in said and "rename" in kinds, f"a save here is {len(steps)} steps: " + ", ".join(f"{kinds.count(k)} {k}" for k in sorted(set(kinds))))
if not steps: print(said[-3000:])
most = 1 if "--torn" in flags else len(steps)
def part(k):
    global old_n, new_n, tells
    v = t / f"part{k}"; shutil.copytree(made, v); was = 0
    for i in range(k + 1, most + 1, parts):
        try:
            got, said = save(v, i, i); last = got[-1].split(" ", 1)[1] if got else "-"
            if f"killed at {i}" not in said:
                fine = "ended 0" in said and "FAIL" not in said and len(got) < i; check(fine, f"step {i}: this save had only {len(got)}" + ("" if fine else "\n" + said[-1500:]))
                if not fine: return
                was = i; continue
            if "--torn" in flags:
                for s in (v / "slots").iterdir(): os.truncate(s, s.stat().st_size // 2)
            look = OPEN + ["waitentries\t3\t8"] + [f"compare\t{h}\t{u}\t{w}\t" for h, u, w in KEEP] + [f"compare\tcedar.example\t{u}\t{w}\t" for u, w in (cedar(was), cedar(i))]
            # At once every third time. Else, and then as well, after six seconds: what is younger than five may be another program's and stays; older, it goes at the start, which says so once.
            seen = [walk(v, look)] if i % 3 == 0 else []; time.sleep(6); told = tells_so(walk(v, ["sleep\t1", "state"])); seen.append(walk(v, look))
            if "press Unlock  not there" in seen[0] and tells_so(seen[0]): seen = seen[1:]   # this start was slow, and was the one that said it
            states = []
            for after in seen:
                c = [l[:4] == "ok  " for l in after.splitlines() if " compare " in l]; states.append("ok   wait unlocked" in after and "ok   waitentries 3" in after and len(c) == 4 and c[0] and c[1] and c[2] != c[3] and c[2:])
            whole = all(states) and states[0] == states[-1]; left = [f.name for f in v.rglob("*") if ".blood-tmp-" in f.name]; whole = whole and not left
            check(whole, f"ended at step {i}, {last}: " + (("the new one" if c[3] else "the old one") if whole else f"{states} {left}\n" + seen[-1][-1500:]) + (", and the next start says it" if told else ""))
            if not whole: return
            with lock: new_n += c[3]; old_n += c[2]; tells += told
            if c[3]: was = i
        except Exception as e: check(False, f"step {i}: {e!r}"[:600]); return
all_ = [threading.Thread(target=part, args=(k,)) for k in range(parts)]; [x.start() for x in all_]; [x.join() for x in all_]
"--torn" in flags or check(old_n and new_n, f"both sides of a save were met: {old_n} times the login as it was, {new_n} times as it was to be; {tells} times the next start said that the last change may not be saved")
shutil.rmtree(t, True); print(f"{good} good, {bad} bad"); sys.exit(bad > 0)
