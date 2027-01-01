"""once.py VULTI_UI TOOLS NEW_FOLDER 2 LOGINS: two devices of one vault opened at the same moment, ROUNDS times, some of them 0.05 or 0.2 s apart; KILL=0.3: so often one is killed 0 to 1.5 s after that, and both are opened at once again.
Then each has one link with the other, a login saved on either comes to the other, and at the end each is there once on both."""
import os, pathlib, sys
exec(compile((pathlib.Path(sys.argv[0]).resolve().parent / "ways.py").read_text(), "ways.py", "exec"), g := {**globals(), "__name__": "ways"}); globals().update({k: v for k, v in g.items() if k != "__name__"})
g["ns"], g["env"] = g["net"](); keep = vault(); k = Walk(0, keep); a, b = k.d["a"], k.d["b"]; r = random.Random(SEED); N = int(os.environ.get("ROUNDS", "12")); KP = float(os.environ.get("KILL", "0.3")); bad = []; lat = []; doubles = 0; settled = []; kills = 0; names = []
def ready(y):
    """Everything but the last press."""
    y.must("wait\tlocked\t20"); y.must("drop\t/x/picture.png", "wait\temergencyopen\t20", "rest\t0.2"); y.do("press\tOK"); y.must("esc", "wait\temergencyopen\t1", f"type\tVault name\t{V}")
def at_once(off=0.0):
    both(lambda: ready(a), lambda: ready(b)); gate = threading.Barrier(2); t = {}
    def go(y, d): gate.wait(); time.sleep(d); y.must("press\tOpen"); t[y.w] = time.time()
    both(lambda: go(a, 0), lambda: go(b, off))
    both(lambda: a.must("wait\tunlocked\t60"), lambda: b.must("wait\tunlocked\t60"))
def links(y): return y.do("links")[1].split()[1:]
try:
    for i in range(N):
        for y in (a, b):
            if y.p is None or y.p.poll() is not None: y.up()
            elif y.state()["open"]: y.must("lock", "wait\tlocked\t20")
        time.sleep(r.random() * 3); at_once(r.choice([0, 0, 0, .05, .2])); did = ""
        if r.random() < KP:
            x = r.choice([a, b]); o = b if x is a else a; time.sleep(r.random() * 1.5); x.kill(); kills += 1; did = f"{x.w} killed, "; x.up(); o.must("lock", "wait\tlocked\t20"); at_once()
        t0 = time.time(); seen = collections.Counter(); since = None; most = 0
        while time.time() - t0 < 12:
            l = (links(a), links(b)); n = max(len(l[0]), len(l[1])); most = max(most, n); good = len(l[0]) == len(l[1]) == 1
            if good and since is None: since = time.time() - t0
            if not good: since = None
            time.sleep(.05)
        l = (links(a), links(b)); doubles += most > 1
        if since is None or len(l[0]) != 1 or len(l[1]) != 1: bad.append(f"round {i}: {did}links {l} after 12 s"); print("WRONG", bad[-1], flush=True)
        else: settled.append(since)
        for x, o in ((a, b), (b, a)):
            h = f"s{SEED}-{i}{x.w}.example"; x.must("esc", "nav\tadd", f"type\t#0\t{h}", "type\t#1\tz", f"type\t#2\tT-{i}", "press\tSave\t20"); t = time.time(); ok = o.do(f"seen\t{h}\tT-{i}\t30", 45)[0]; lat.append(time.time() - t); names.append(h)
            if not ok: bad.append(f"round {i}: {did}{h} not at {o.w} after 30 s; links {links(a)} {links(b)}"); print("WRONG", bad[-1], flush=True)
    time.sleep(2); v = {}
    for y in (a, b):
        y.do("esc"); k.dump(y, "end"); E = k.read(y.w, "end")["E"]; v[y.w] = {(x["host"], x["user"], x["word"]) for x in E.values() if x["deleted"] == "false"}; c = collections.Counter(x["host"] for x in E.values() if x["deleted"] == "false")
        for h in names:
            if c[h] != 1: bad.append(f"{y.w}: {h} is there {c[h]} times"); print("WRONG", bad[-1], flush=True)
    if v["a"] != v["b"]: bad.append(f"a and b differ {len(v['a'] ^ v['b'])}"); print("WRONG", bad[-1], flush=True)
finally: stop()
lat.sort(); settled.sort(); print(f"{N} rounds, {kills} with a kill, {doubles} times two links for a while; one link after {settled[len(settled) // 2] if settled else 0:.2f} s, at most {settled[-1] if settled else 0:.2f}; {len(names)} logins, at the other after {lat[len(lat) // 2]:.2f} s, at most {lat[-1]:.2f}; {len(bad)} wrong", flush=True); sys.exit(bool(bad))
