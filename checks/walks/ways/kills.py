"""kills.py VULTI_UI TOOLS NEW_FOLDER 2 LOGINS: one device of ways.py's vault, alone, killed over and over. A round: a login is saved and given a second; then a save, a change or a deletion, and the app is killed 0 to MS ms after the press; or it is killed
three times while it starts, or three times while its vault opens. Then it is started and opened, and every login is held against what was saved: all that had its second is there, as it was, once, and nothing else. The one of the killed press may be there or not.
ROUNDS=20 MS=250 SEED=1 VAULTS=FOLDER PLANT=1: a login is taken from what was read, which has to be found."""
import os, pathlib, sys
exec(compile((pathlib.Path(sys.argv[0]).resolve().parent / "ways.py").read_text(), "ways.py", "exec"), g := {**globals(), "__name__": "ways"}); globals().update({k: v for k, v in g.items() if k != "__name__"})
g["ns"], g["env"] = g["net"](); keep = vault(); k = Walk(0, keep); a = k.d["a"]; r = random.Random(SEED); N = int(os.environ.get("ROUNDS", "20")); MS = float(os.environ.get("MS", "250")); n = 0; did = collections.Counter(); bad = []
def raw(y, line):
    with open(f"{y.base}.cmd", "a") as f: f.write(line + "\n")
    y.n += 1
def read():
    a.do("esc"); f = new / "d.tsv"; f.unlink(missing_ok=True); a.must(f"dump\t{f}"); E = collections.defaultdict(list)
    for l in f.read_text().split("\n"):
        c = l.split("\t")
        if c[0] == "E" and c[7] == "false": E[c[2] + "|" + c[3]].append(c[4])
    return {h: sorted(w) for h, w in E.items()}
def opens():
    for i in range(3):
        try:
            if k.unlock("a"): return True
        except (Gone, Stuck) as e: bad.append(f"{e}"[:200])
        time.sleep(1)
    return False
def save(h, w): a.must("esc", "nav\tadd", f"type\t#0\t{h}", "type\t#1\tz", f"type\t#2\t{w}", "press\tSave\t20", f"seen\t{h}\t{w}\t20")
try:
    a.up(); opens(); have = read(); size = len(have)
    for i in range(N):
        n += 1; how = r.choice(["save", "save", "save", "change", "delete", "start", "open"]); may = {}
        h1 = f"k{SEED}-{n}.example"; save(h1, f"T-{n}"); a.do("rest\t1"); have[h1 + "|z"] = [f"T-{n}"]
        ours = [h for h in have if h.startswith("k") and h.endswith("|z")]; d = r.random() * MS / 1000
        if how == "save":
            h = f"k{SEED}-{n}b.example"; a.must("esc", "nav\tadd", f"type\t#0\t{h}", "type\t#1\tz", f"type\t#2\tT-{n}b"); raw(a, "press\tSave\t20"); time.sleep(d); a.kill(); may[h + "|z"] = [None, [f"T-{n}b"]]
        elif how == "change":
            h = r.choice(ours); a.must("esc", f"open\t{h[:-2]}", "press\tEdit", f"type\t#2\tT-{n}c"); raw(a, "press\tSave\t20"); time.sleep(d); a.kill(); may[h] = [have[h], [f"T-{n}c"]]
        elif how == "delete":
            h = r.choice(ours); a.must("esc", f"open\t{h[:-2]}", "press\tDelete", "rest\t0.2"); raw(a, "press\tDelete\t5"); time.sleep(d); a.kill(); may[h] = [have[h], None]
        else: a.kill()
        did[how] += 1
        if how == "start":
            for _ in range(3): a.up(); time.sleep(r.random() * 1.2); a.kill(); did["killed at a start"] += 1
        if how == "open":
            for _ in range(3):
                a.up(); a.must("wait\tlocked\t20"); a.must("drop\t/x/picture.png", "wait\temergencyopen\t20", "rest\t0.2"); (a.do("press\tOK")[0] and did.update(["said that the last change may be lost"])); a.must("esc", "wait\temergencyopen\t1", f"type\tVault name\t{V}"); raw(a, "press\tOpen"); time.sleep(r.random() * 1.0); a.kill(); did["killed at an opening"] += 1
        a.up()
        if not opens(): bad.append(f"round {n}, {how}, {d * 1000:.0f} ms: DOES NOT OPEN: {a.state()} {a.do('tree')[1][:300]}"); print("WRONG", bad[-1], flush=True); break
        now_ = read()
        if os.environ.get("PLANT") == "1": now_.pop(next(iter(have)))
        for h in set(have) | set(now_):
            want = may.get(h, [have.get(h)])
            if now_.get(h) not in want: bad.append(f"round {n}, {how}, {d * 1000:.0f} ms: {h} is {now_.get(h)}, should be {want}"); print("WRONG", bad[-1], flush=True)
        for h in may: did["the last one is there" if now_.get(h) == may[h][1] else "the last one is not there"] += 1
        err = a.state()["error"]
        if err: did["said: " + err] += 1
        have = now_
    a.do("rest\t1"); a.kill()
finally: stop()
print(f"{n} rounds, {len(have)} sites, {dict(did)}; {len(bad)} wrong {bad[:3]}", flush=True)
sys.exit(bool(bad))
