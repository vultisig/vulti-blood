"""three.py VULTI_UI TOOLS NEW_FOLDER WAY LOGINS PART [N]: three real apps with one vault, open and linked, over a slow line of this machine (wire4.c), and a judge that holds their vaults beside each other.
VULTI_UI: the app with vulti-wip/files-as-released's paced.blood and `dump` (three.patch). TOOLS: a folder with wire4 and that branch's tailcat-peer. Needs root; nothing leaves the machine. Test vaults alone.
WAY: tr by tailcat's relay, t with direct ways. CROSSING=100: ms there and back. VAULTS=FOLDER keeps the made vaults. PART:
  save   N saves in turn: how long until each of the two others shows it
  both   two write at the same moment, N times each: two new logins; one login, its password here and its notes there; its password on both; deleted here and changed there
  away   the third is away for 100 changes on the two others and returns, N times
  leave  two save at the same moment and one of them is killed within it, N times; it comes back
  quits  one presses Save and leaves the app at once, while the other's changes come in, N times; it is started again. OUT=quit or lock; SAME=1: both in one turn
         of the window; BUSY: how many changes the other makes
  files filesboth filesaway filesleave filesgone: the same with files of KB=20,90,1000 each (filesaway the first size alone, filesleave and filesgone the last)
HASTY=1: `away` does not wait for a form to end, so that a run must be found at fault.
Faults first, then the times: what, how many of how many, ms median and worst."""
import collections, ctypes, hashlib, json, os, pathlib, random, shutil, signal, statistics, subprocess, sys, time
HERE = pathlib.Path(__file__).resolve().parent; V = "blood test three"; D = "abc"; now = lambda: int(time.time() * 1000)
if os.environ.get("INSIDE") != "1":
    os.environ["INSIDE"] = "1"; os.execvp("unshare", ["unshare", "-m", "--propagation", "private", sys.executable, "-I", *sys.argv])
ui, tools, new, way, logins, part = os.path.abspath(sys.argv[1]), pathlib.Path(sys.argv[2]).absolute(), pathlib.Path(sys.argv[3]).absolute(), sys.argv[4], int(sys.argv[5]), sys.argv[6]
N = int(sys.argv[7]) if len(sys.argv) > 7 else 20; cross = float(os.environ.get("CROSSING", "100")); new.mkdir(parents=True); kids = []; faults = []; rnd = random.Random(int(os.environ.get("SEED", "1")))
def sh(*a, **k): return subprocess.run(a, check=True, capture_output=True, text=True, **k).stdout
def inside(p, c): return ["nsenter", "-t", str(p.pid), "-n", *c]
def start(c, **k): p = subprocess.Popen(c, start_new_session=True, **k); kids.append(p); return p
def stop():
    for sig in (signal.SIGTERM, signal.SIGKILL):
        for p in reversed(kids):
            if p.poll() is None:
                try: os.killpg(p.pid, sig)
                except ProcessLookupError: pass
        time.sleep(1)
def fault(t): faults.append(t); print("FAULT", t, flush=True)
def net():
    ns = [start(["unshare", "-n", "sleep", "100000"]) for _ in range(4)]; time.sleep(.3)
    w = start([str(tools / "wire4"), str(int(cross * 500)), str(int(cross * 250)), *(f"/proc/{p.pid}/ns/net" for p in ns)], stdout=open(new / "wire.log", "w"))
    while "up" not in (new / "wire.log").read_text(): time.sleep(.05); assert w.poll() is None, "the wire"
    for p in ns: sh(*inside(p, ["ip", "link", "set", "lo", "up"]))
    k = new / "net"; k.mkdir()
    peer = start(inside(ns[3], [str(tools / "tailcat-peer"), "serve", "-file", str(k / "real.json")]), stdin=subprocess.PIPE, stdout=open(k / "peer.log", "w"), stderr=subprocess.STDOUT, env={**os.environ, "VN_RELAY_IP": "198.51.100.130", "VN_RELAY_PORT": "9443"})
    for _ in range(100):
        if (k / "real.json").exists() and (k / "real.json").stat().st_size: break
        time.sleep(.1); assert peer.poll() is None, (k / "peer.log").read_text()
    time.sleep(.2); r = json.loads((k / "real.json").read_text()); (k / "root.pem").write_text(r["derp_tls_cert"])
    (k / "area.json").write_text(json.dumps({"RegionID": 900, "RegionCode": "test", "RegionName": "Test", "Nodes": [{"Name": "900a", "RegionID": 900, "HostName": "198.51.100.130", "IPv4": "198.51.100.130", "IPv6": "none", "STUNPort": r.get("stun_port", -1), "DERPPort": r["derp_tls_port"]}]}))
    env = {x: y for x, y in os.environ.items() if x.lower() not in ("ssl_cert_file", "ssl_cert_dir", "https_proxy", "http_proxy", "all_proxy", "no_proxy")}
    return ns, {**env, "VULTI_AREA": str(k / "area.json"), "VULTI_ROOTS": str(k / "root.pem"), "VULTI_THREADS": "1", "VULTI_STAMPS": "1", "VULTI_WINDOW": "1"}
def walk(w, home, name, script):
    (new / f"{name}.txt").write_text("\n".join(script) + "\nend\n"); (new / "x").mkdir(exist_ok=True); (new / "link").mkdir(exist_ok=True)
    return start(inside(ns[D.index(w)], [ui, "walk", str(home), str(new / f"{name}.txt")]), stdout=open(new / f"{name}.log", "wb"), stderr=subprocess.STDOUT, env={**env, "VULTI_NET": way, "VULTI_NAME": f"Mac {w.upper()}", "VULTI_XFER": str(new / "x"), "VULTI_LINK": str(new / "link")})
def rows(name): return [(l.startswith("ok"), int(l.rsplit("@", 1)[1]), l) for l in (new / f"{name}.log").read_text(errors="replace").splitlines() if l[:5] in ("ok   ", "FAIL ") and "  @" in l]
def bad(name): return [r[2][:160] for r in rows(name) if not r[0]] + [l[:200] for l in (new / f"{name}.log").read_text(errors="replace").splitlines() if "trap" in l]
def vaults():
    keep = pathlib.Path(os.environ["VAULTS"]).absolute() / f"three-{logins}" if "VAULTS" in os.environ else new / "vault"
    if not (keep / "done").exists():
        keep.mkdir(parents=True, exist_ok=True); all_ = ["wait\tunlocked\t60", f"count\t{logins}\t120", f"rest\t{8 + logins // 300}", "lock", "wait\tlocked\t20", "rest\t1"]
        S = {"a": ["wait\tlocked\t8", "press\tAdd vault", "press\tThis computer and two phones", "press\tContinue", f"type\tVault name\t{V}", f"type\tVault name again\t{V}", "press\tCreate vault", "wait\tsetup2\t20", "rest\t2", "savekey\t/x/two.png", "wait\tsetup3\t60", "rest\t1", "savekey\t/x/three.png", "wait\tunlocked\t60", "rest\t3", f"benchlogins\t{logins}"] + all_[1:],
             "b": ["wait\tlocked\t8", "waitfile\t/x/two.png\t60", "drop\t/x/two.png"] + all_, "c": ["wait\tlocked\t8", "waitfile\t/x/three.png\t90", "drop\t/x/three.png"] + all_}
        ps = [walk(w, keep / w, f"make-{w}", S[w]) for w in D]
        for p, w in zip(ps, D):
            p.wait(400)
            if bad(f"make-{w}") or p.returncode: raise SystemExit(f"three: the vault was not made: {w}, exit {p.returncode}: {bad(f'make-{w}')[:3]}")
        (keep / "done").write_text(""); shutil.rmtree(new / "x")
    for w in D: shutil.copytree(keep / w, new / w)
    return {w: new / w for w in D}
def code(n, wait="wait\tunlocked\t60"): return ["wait\thosting\t20", "rest\t1.5", f"savekey\t/x/{n}.png", wait]
def scan(n): return [f"waitfile\t/x/{n}.png\t120", f"drop\t/x/{n}.png", "wait\tunlocked\t60"]
# A device that rests on its list locks itself and opens its camera when another shows a code (docs of the released app, "Opening the camera on the other devices"): on another page it stays.
def stays(T, w, t, back): T.at(w, t); T.add(w, "nav\tsettings"); T.at(w, back); T.add(w, "nav\tback")
def again(n): return ["shown\tLinked to Mac\t30", "press\tLinked to Mac", *code(n)]
OPEN = {"a": ["wait\tlocked\t8", "press\tUnlock", "wait\tnamefalse\t3", f"type\tVault name\t{V}", "press\tUnlock", *code("o1"), "rest\t1", *again("o2")], "b": ["wait\tlocked\t8", *scan("o1")], "c": ["wait\tlocked\t8", *scan("o2")]}
def say(what, v):
    g = sorted(x for x in v if x is not None); print(f"{way} {logins} {what}\t{len(g)} of {len(v)}\tmedian {statistics.median(g) if g else '-'}\tworst {g[-1] if g else '-'}\t{v}", flush=True)
class Table:
    """The scripts of the three by one clock. `did`: a press whose moment is counted from; `look`: when another shows it."""
    def __init__(s, opening=OPEN): s.l = {w: list(opening[w]) for w in D}; s.t0 = now() + int((float(os.environ.get("OPENING", 28)) + logins / 250) * 1000); s.press, s.want = {}, []
    def at(s, w, t): s.l[w].append(f"at\t{s.t0 + int(t * 1000)}")
    def add(s, w, *x): s.l[w] += x
    def did(s, w, key, line): s.l[w].append(line); s.press[key] = (w, len(s.l[w]) - 1)
    def look(s, w, key, what, line): s.l[w].append(line); s.want.append((w, len(s.l[w]) - 1, key, what))
    def times(s, r):
        out = collections.OrderedDict()
        for w, i, key, what in s.want:
            pw, pi = s.press[key]; p = r[pw][pi] if len(r[pw]) > pi else None; x = r[w][i] if len(r[w]) > i else None
            out.setdefault(what, []).append(x[1] - int(p[2].split("from=")[1].split()[0]) if x and x[0] and p and p[0] else None)
        for k, v in out.items(): say(k, v)
def read(f):
    """A vault as it was written out: the entries by id, and what waits for the person."""
    E, P = {}, []
    for l in f.read_text().splitlines():
        c = l.split("\t")
        if c[0] == "E": E[c[1]] = dict(zip(("host", "user", "word", "notes", "label", "deleted", "retired", "at", "past"), c[2:]))
        else: P.append(tuple(c[2:]))
    return E, sorted(P)
def judge(name, who=D):
    """All the same: every field of every entry, and what waits. The vault that the first has."""
    v = {w: read(new / f"{name}-{w}.tsv") for w in who}; first = v[who[0]]
    for w in who[1:]:
        ids = {i for i in set(first[0]) | set(v[w][0]) if first[0].get(i) != v[w][0].get(i)}
        for i in list(ids)[:4]: fault(f"{name}: {who[0]} and {w} differ: {first[0].get(i)} | {v[w][0].get(i)}")
        if first[1] != v[w][1]: fault(f"{name}: what waits differs: {first[1][:3]} | {v[w][1][:3]}")
    return first
def live(E, host): return [e for e in E.values() if e["host"] == host and e["deleted"] == "false"]
def new_login(host, word): return ["nav\tadd", f"type\t#0\t{host}", "type\t#1\tzed", f"type\t#2\t{word}"]
def edit(host, *fields): return [f"open\t{host}", "press\tEdit", *fields]
# A form stays until its save is on the disk; where another save goes before it, it waits for that: `open` refuses while one is there.
def shut(h, word): return [] if os.environ.get("HASTY") else [f"seen\t{h}\t{word}\t9"]
def finish(T, s, name, homes, late=None):
    """Runs them to the end. `late`: a device that is started only at that time."""
    for w in D: T.at(w, s); T.add(w, f"dump\t{new}/{name}-{w}.tsv")
    ps = {w: walk(w, homes[w], f"{name}-{w}", T.l[w]) for w in D if not late or w != late[0]}
    if late:
        time.sleep(max(0, (T.t0 + late[1] * 1000 - now()) / 1000)); ps[late[0]] = walk(late[0], homes[late[0]], f"{name}-{late[0]}", T.l[late[0]])
    for w, p in ps.items():
        p.wait(1200)
        if bad(f"{name}-{w}"): fault(f"{name}: {w}: {len(bad(f'{name}-{w}'))} lines did not go: {bad(f'{name}-{w}')[:3]}")
    return {w: rows(f"{name}-{w}") for w in D}
slow = 1 + logins / 4000
def save():
    T = Table(); s = 0
    for i in range(N):
        w = D[i % 3]; h, word = f"s{i}.example", f"Test-{i}!one"; T.at(w, s); T.add(w, *new_login(h, word)); s += .8 * slow
        for o in D:
            if o != w: T.at(o, s - .2)
        T.at(w, s); T.did(w, h, "press\tSave\t2")
        for k, o in enumerate(x for x in D if x != w): T.look(o, h, "a save, seen on the others", f"seen\t{h}\t{word}\t9")
        s += 2.4 * slow
    r = finish(T, s + 2, "save", homes); E, P = judge("save"); T.times(r)
    for i in range(N):
        if [e["word"] for e in live(E, f"s{i}.example")] != [f"Test-{i}!one"]: fault(f"save {i} is not there once: {live(E, f's{i}.example')}")
def both():
    T = Table(); kinds = ("field", "word", "gone"); s = 0
    for k in kinds: T.add("a", f"addmany\t{N}\t{k}")
    T.at("a", 6 + logins / 500) ; s = 7 + logins / 500; pairs = [("a", "b"), ("b", "c"), ("c", "a")]; plan = []
    for i in range(N):
        for kind in ("new", *kinds):
            x, y = pairs[(i + len(plan)) % 3]; z = next(w for w in D if w not in (x, y)); plan.append((kind, i, x, y)); h = f"{kind}{i}.example"; X, Y = f"Test-{kind}{i}!{x}", f"Test-{kind}{i}!{y}"
            A = {"new": new_login(f"new{i}{x}.example", X), "field": edit(h, f"type\t#2\t{X}"), "word": edit(h, f"type\t#2\t{X}"), "gone": [f"open\t{h}", "press\tDelete"]}[kind]
            B = {"new": new_login(f"new{i}{y}.example", Y), "field": edit(h, f"type\tNotes\tnote of {y} {i}"), "word": edit(h, f"type\t#2\t{Y}"), "gone": edit(h, f"type\t#2\t{Y}")}[kind]
            for w, l in ((x, A), (y, B)): T.at(w, s); T.add(w, *l)
            s += 1.1 * slow
            for w in D: T.at(w, s if w != z else s - .1)
            T.did(x, (kind, i, x), "press\tDelete\t2" if kind == "gone" else "press\tSave\t2"); T.did(y, (kind, i, y), "press\tSave\t2")
            if kind == "new":
                for o in (y, z): T.look(o, (kind, i, x), "two new at once, seen on the others", f"seen\tnew{i}{x}.example\t{X}\t9")
                T.look(x, (kind, i, y), "two new at once, seen on the others", f"seen\tnew{i}{y}.example\t{Y}\t9")
            s += 2.6 * slow
    r = finish(T, s + 6, "both", homes); E, P = judge("both"); T.times(r); tally = collections.Counter()
    for kind, i, x, y in plan:
        h = f"{kind}{i}.example"; X, Y = f"Test-{kind}{i}!{x}", f"Test-{kind}{i}!{y}"
        if kind == "new":
            for w, word in ((x, X), (y, Y)):
                if [e["word"] for e in live(E, f"new{i}{w}.example")] != [word]: fault(f"new {i}: {w}'s is not there once")
            continue
        e = live(E, h); waits = [p for p in P if p[0] == h]
        if kind == "gone": tally[f"deleted here, changed there: {'the change stands' if e else 'the deletion stands'}{', a question waits' if waits else ''}"] += 1; continue
        if len(e) != 1: fault(f"{kind} {i}: {len(e)} logins of it"); continue
        e = e[0]; words = [e["word"], *e["past"].split()]
        if kind == "field":
            if e["word"] != X or e["notes"] != f"note of {y} {i}": fault(f"field {i}: not both are there: {e}")
        else:
            if e["word"] not in (X, Y): fault(f"word {i}: neither is the password: {e}")
            if not {X, Y} <= set(words) and not waits: fault(f"word {i}: one password is nowhere: {e}")
            tally[f"one password on both: {'the other is in the history' if {X, Y} <= set(words) else 'the other waits'}"] += 1
        if f"Test-{i}!many" not in words: fault(f"{kind} {i}: the password from before is not in the history: {e}")
    for k, v in tally.items(): print(f"{way} {logins} {k}\t{v} of {N}")
def away():
    got = []
    for n in range(N):
        name = f"away{n}"; h = {w: new / name / w for w in D}; [shutil.copytree(homes[w], h[w]) for w in D]; (new / name / "x").mkdir(); shutil.rmtree(new / "x", ignore_errors=True)
        T = Table({**OPEN, "a": OPEN["a"][:OPEN["a"].index("rest\t1") + 1], "c": ["wait\tlocked\t8"]}); s = 0
        T.add("a", "addmany\t60\told"); s = 4 + logins / 500; T.at("a", s); T.at("b", s)
        # 100 on the two: 40 new, 40 changed, 20 deleted, half of each on either, side by side.
        for i in range(50):
            for w, k in (("a", 0), ("b", 1)):
                j = 2 * i + k
                T.add(w, *(new_login(f"n{j}.example", f"Test-n{j}!new") + ["press\tSave\t3", *shut(f"n{j}.example", f"Test-n{j}!new")] if i < 20 else edit(f"old{j - 40}.example", f"type\t#2\tTest-o{j - 40}!new") + ["press\tSave\t3", *shut(f"old{j - 40}.example", f"Test-o{j - 40}!new")] if i < 40 else [f"open\told{j - 40}.example", "press\tDelete", "press\tDelete\t3", f"gone\told{j - 40}.example\t9"]), "rest\t0.1")
        s += 50 * .9 * slow; T.at("a", s); T.at("b", s); stays(T, "b", s + .1, s + 15 * slow); T.at("a", s + 1); T.add("a", *again("o3")); T.add("c", *scan("o3"))
        T.add("c", f"count\t{logins + 80}\t60", "gone\told59.example\t30", "seen\tn39.example\tTest-n39!new\t30", "seen\told39.example\tTest-o39!new\t30")
        r = finish(T, s + 25 * slow, name, h, ("c", s)); E, P = judge(name)
        for j in range(40):
            if [e["word"] for e in live(E, f"n{j}.example")] != [f"Test-n{j}!new"]: fault(f"{name}: new {j} is not there once")
            e = live(E, f"old{j}.example")
            if len(e) != 1 or e[0]["word"] != f"Test-o{j}!new" or f"Test-{j}!many" not in e[0]["past"]: fault(f"{name}: changed {j}: {e}")
        for j in range(40, 60):
            if live(E, f"old{j}.example"): fault(f"{name}: {j} was deleted and is there")
        c = r["c"]; un = next((x for i, x in enumerate(c) if i > 1 and x[2].startswith("ok   wait") and "unlocked" in x[2]), None); got.append(max(x[1] for x in c[-7:-3]) - un[1] if un and all(x[0] for x in c[-7:-3]) else None)
    say("away for 100 changes: the vault open to all of it there", got)
def leave():
    kept = collections.Counter()
    for n in range(N):
        name = f"leave{n}"; h = {w: new / name / w for w in D}; [shutil.copytree(homes[w], h[w]) for w in D]; shutil.rmtree(new / "x", ignore_errors=True)
        x, y = (("b", "a"), ("c", "b"), ("b", "c"), ("c", "a"))[n % 4]; T = Table(); s = 1; at = rnd.randrange(0, 900)
        for w in (x, y):
            T.at(w, s); T.add(w, *new_login(f"l{w}.example", f"Test-l{n}!{w}")); T.at(w, s + 1.2 * slow); T.add(w, "press\tSave\t2", f"seen\tl{w}.example\tTest-l{n}!{w}\t9")
        for w in D:
            if w != x: T.at(w, s + 4 * slow)
        o = next(w for w in "bc" if w != x); stays(T, o, s + 4.1 * slow, s + 24 * slow); T.at("a", s + 4.6 * slow); T.add("a", *again("o3")); end = s + (4 + 28) * slow
        for w in D:
            if w != x: T.at(w, end); T.add(w, f"dump\t{new}/{name}-{w}.tsv")
        ps = {w: walk(w, h[w], f"{name}-{w}", T.l[w]) for w in D}
        while now() < T.t0 + int((s + 1.2 * slow) * 1000) + at: time.sleep(.001)
        os.killpg(ps[x].pid, signal.SIGKILL); ps[x].wait(); shown = any(r[0] and " seen " in r[2] for r in rows(f"{name}-{x}"))
        q = walk(x, h[x], f"{name}-{x}2", ["wait\tlocked\t8", *scan("o3"), f"at\t{T.t0 + int(end * 1000)}", f"dump\t{new}/{name}-{x}.tsv"])
        for w, p in [*((w, p) for w, p in ps.items() if w != x), (x + "2", q)]:
            p.wait(300)
            if bad(f"{name}-{w}"): fault(f"{name}: {w}: {bad(f'{name}-{w}')[:3]}")
        E, P = judge(name); there = [e["word"] for e in live(E, f"l{x}.example")] == [f"Test-l{n}!{x}"]
        if [e["word"] for e in live(E, f"l{y}.example")] != [f"Test-l{n}!{y}"]: fault(f"{name}: the save of {y}, which stayed, is not there once")
        if shown and not there: fault(f"{name}: {x} showed its save, was killed {at} ms after the press, and it is nowhere")
        kept[f"killed: {'shown' if shown else 'not shown yet'}, {'there' if there else 'not there'}"] += 1
    for k, v in kept.items(): print(f"{way} {logins} {k}\t{v} of {N}")
def quits():
    """One presses Save and leaves the app while the other's changes come in; it is started again. Is it there? OUT: quit, lock. SAME=1: both in one turn of the window."""
    kept = collections.Counter(); waited = 0; took = []; out = os.environ.get("OUT", "quit"); same = os.environ.get("SAME") == "1"
    for n in range(N):
        name = f"quits{n}"; h = {w: new / name / w for w in "ab"}; [shutil.copytree(homes[w], h[w]) for w in "ab"]; shutil.rmtree(new / "x", ignore_errors=True)
        T = Table({**OPEN, "a": OPEN["a"][:OPEN["a"].index("rest\t1") + 1]}); T.add("a", "addmany\t60\tw"); T.at("a", 3 * slow)
        for i in range(int(os.environ.get("BUSY", "24"))): T.add("a", *edit(f"w{i}.example", f"type\t#2\tTest-w{i}!new"), "press\tSave\t9", *shut(f"w{i}.example", f"Test-w{i}!new"))
        T.add("a", "nav\tback", "shown\tShow QR\t30", "press\tShow QR", *code("o3"), "seen\tw23.example\tTest-w23!new\t9", "rest\t10", f"dump\t{new}/{name}-a.tsv")
        T.at("b", 3 * slow); T.add("b", *new_login("q.example", f"Test-q{n}!b")); T.at("b", 3 * slow + .4 + rnd.random()); T.add("b", *([f"leave\t{out}\tSave"] if same else ["press\tSave\t9", f"leave\t{out}"]))
        ps = {w: walk(w, h[w], f"{name}-{w}", T.l[w]) for w in "ab"}; ps["b"].wait(300); left = rows(f"{name}-b")[-1 if out == "quit" else -2]
        x = left[2].split(); waited += int(x[2]) > 0; took.append(left[1] - int(left[2].split("from=")[1].split()[0]))
        q = walk("b", h["b"], f"{name}-b2", ["wait\tlocked\t8", *scan("o3"), "seen\tw23.example\tTest-w23!new\t30", "rest\t8", f"dump\t{new}/{name}-b.tsv"]); q.wait(300); ps["a"].wait(300)
        for w in ("a", "b", "b2"):
            if bad(f"{name}-{w}"): fault(f"{name}: {w}: {bad(f'{name}-{w}')[:3]}")
        E, P = judge(name, "ab"); there = [e["word"] for e in live(E, "q.example")] == [f"Test-q{n}!b"]; kept["there" if there else "LOST"] += 1
        if not there: fault(f"{name}: a Save was pressed, the app ended, and it is nowhere")
    print(f"{way} {logins} Save, then {out}{' in the same turn' if same else ''}: {dict(kept)} of {N}; a change waited its turn in {waited}"); say("from there to the vault being closed", took)
def made(name, kb):
    f = new / "give" / name; f.parent.mkdir(exist_ok=True); f.write_bytes(os.urandom(min(kb * 1000, 16777216))); return f
def give(f): return [f"give\t{f}"]
SAVE = ["press\tSave\t9"]
def whole(f, s=90): return f"whole\t{f.name}\t{f.stat().st_size}\t{s}"
def files_of(name, w):
    """What a vault says of its files: name to (size, folder, hash of what is in it or "-"), and what lies on the disk that nothing names."""
    got, left = {}, 0
    for l in (new / f"{name}-{w}.tsv").read_text().splitlines():
        c = l.split("\t")
        if c[0] == "F": got.setdefault(c[2], []).append(tuple(c[3:]))
        if c[0] == "L": left += 1
    return got, left
def judge_files(name, fs, gone=(), who=D):
    """Each of `fs` is on each of `who` once, byte for byte; none of `gone` is, nor lies on a disk."""
    judge(name, who)
    for w in who:
        got, left = files_of(name, w)
        for f in fs:
            b = f.read_bytes(); want = [(str(len(b)), "", hashlib.sha256(b).hexdigest())]
            if got.get(f.name) != want: fault(f"{name}: {w}: {f.name} of {len(b)} bytes: {[(x[0], x[1], x[2][:8]) for x in got.get(f.name, [])] or 'no entry'}")
        for f in gone:
            if f.name in got: fault(f"{name}: {w}: {f.name} was deleted and is there")
        if left: fault(f"{name}: {w}: {left} files lie on the disk that nothing names")
KB = [int(x) for x in os.environ.get("KB", "20,90,1000").split(",")]; each = lambda kb: (3 + kb / 400) * slow
def files():
    """N files of each size in turn, each from another device: how long until each of the two others has it whole."""
    T = Table(); s = 0; fs = []
    for kb in KB:
        for i in range(N):
            w = D[i % 3]; f = made(f"f{kb}-{i}.bin", kb); fs.append(f); T.at(w, s); T.add(w, *give(f)); s += .8 * slow
            for o in D:
                if o != w: T.at(o, s - .2)
            T.at(w, s); T.did(w, f.name, *SAVE)
            for o in D:
                if o != w: T.look(o, f.name, f"a file of {kb} KB, whole on the others", whole(f))
            s += each(kb)
    r = finish(T, s + 3, "files", homes); judge_files("files", fs); T.times(r)
def filesboth():
    """Two add a file at the same moment, N times: each whole on the two others."""
    T = Table(); s = 0; fs = []
    for kb in KB:
        for i in range(N):
            x, y = (("a", "b"), ("b", "c"), ("c", "a"))[i % 3]; z = next(w for w in D if w not in (x, y)); F = {w: made(f"b{kb}-{i}{w}.bin", kb) for w in (x, y)}; fs += F.values()
            for w in (x, y): T.at(w, s); T.add(w, *give(F[w]))
            s += .8 * slow
            for w in (x, y): T.at(w, s); T.did(w, F[w].name, *SAVE)
            for w, all_ in ((x, [y]), (y, [x]), (z, [x, y])):
                for o in all_: T.look(w, F[o].name, f"two files of {kb} KB at once, whole on the others", whole(F[o]))
            s += each(2 * kb) + 1
    r = finish(T, s + 3, "filesboth", homes); judge_files("filesboth", fs); T.times(r)
def filesaway():
    """The third is away while each of the two others adds ten files of KB; it returns, N times."""
    got = []; kb = KB[0]
    for n in range(N):
        name = f"filesaway{n}"; h = {w: new / name / w for w in D}; [shutil.copytree(homes[w], h[w]) for w in D]; shutil.rmtree(new / "x", ignore_errors=True); fs = []
        T = Table({**OPEN, "a": OPEN["a"][:OPEN["a"].index("rest\t1") + 1], "c": ["wait\tlocked\t8"]}); s = 1
        for i in range(10):
            for w in "ab": f = made(f"{name}-{w}{i}.bin", kb); fs.append(f); T.at(w, s); T.add(w, *give(f), *SAVE, f"isfile\t{f.name}\t9")
            s += 1.5 * slow
        s += each(kb * 5); stays(T, "b", s, s + 15 * slow); T.at("a", s + 1); T.add("a", "nav\tback", *again("o3")); T.add("c", *scan("o3"), *(whole(f) for f in fs))
        r = finish(T, s + 30 * slow + each(20 * kb), name, h, ("c", s)); judge_files(name, fs)
        c = r["c"]; un = next((x for i, x in enumerate(c) if i > 1 and x[2].startswith("ok   wait") and "unlocked" in x[2]), None); w = [x for x in c if " whole " in x[2]]
        got.append(max(x[1] for x in w) - un[1] if un and len(w) == 20 and all(x[0] for x in w) else None)
    say(f"away for 20 files of {kb} KB: the vault open to all of them whole", got)
def filesleave():
    """One adds a file and leaves the app at some moment after: the two others have the whole of it or learn it from each other, or when it is back. N times."""
    kept = collections.Counter(); kb = KB[-1]
    for n in range(N):
        name = f"filesleave{n}"; h = {w: new / name / w for w in D}; [shutil.copytree(homes[w], h[w]) for w in D]; shutil.rmtree(new / "x", ignore_errors=True)
        x = "bc"[n % 2]; y = "cb"[n % 2]; f = made(f"{name}.bin", kb); T = Table(); s = 1; stay = rnd.random() * kb / 700
        T.at(x, s); T.add(x, *give(f)); T.at(x, s + .8 * slow); T.add(x, *SAVE, f"isfile\t{f.name}\t9", f"rest\t{stay:.2f}", "leave\tquit"); s += 1 + .8 * slow + each(kb)
        for w in ("a", y): T.at(w, s + 4); T.add(w, f"dump\t{new}/{name}-{w}0.tsv")
        s += 5; stays(T, y, s, s + 15 * slow); T.at("a", s + .5); T.add("a", *again("o3")); end = s + 20 * slow + each(kb)
        for w in ("a", y): T.add(w, whole(f)); T.at(w, end); T.add(w, f"dump\t{new}/{name}-{w}.tsv")
        ps = {w: walk(w, h[w], f"{name}-{w}", T.l[w]) for w in D}; ps[x].wait(300)
        q = walk(x, h[x], f"{name}-{x}2", ["wait\tlocked\t8", *scan("o3"), f"at\t{T.t0 + int(end * 1000)}", f"dump\t{new}/{name}-{x}.tsv"])
        for w, p in [*ps.items(), (x + "2", q)]:
            p.wait(400)
            if bad(f"{name}-{w}"): fault(f"{name}: {w}: {bad(f'{name}-{w}')[:3]}")
        judge_files(name, [f]); had = {w: files_of(name, f"{w}0")[0].get(f.name) for w in ("a", y)}; n_ = sum(1 for v in had.values() if v and v[0][2] != "-")
        if n_ == 1: fault(f"{name}: one of the two that stayed had the file whole and the other not, 4 s after")
        kept[f"while it was away: {'the file whole on both' if n_ == 2 else 'its name alone' if any(had.values()) else 'not known'}"] += 1
    for k, v in kept.items(): print(f"{way} {logins} {kb} KB, {k}\t{v} of {N}")
def filesgone():
    """A file is deleted on another device while the third still gets it, N times: gone from all, and from their disks."""
    T = Table(); s = 0; fs = []; kb = KB[-1]
    for i in range(N):
        for w in D: T.at(w, s - .3)
        x, y = (("a", "b"), ("b", "c"), ("c", "a"))[i % 3]; z = next(w for w in D if w not in (x, y)); f = made(f"g{i}.bin", kb); fs.append(f); T.at(x, s); T.add(x, *give(f)); s += .8 * slow
        T.at(x, s); T.add(x, *SAVE); T.add(y, f"isfile\t{f.name}\t9", f"rest\t{rnd.random() * kb / 400:.2f}", f"openfile\t{f.name}", "press\tDelete"); T.did(y, f.name, "press\tDelete\t3")
        for w in (x, z): T.add(w, f"isfile\t{f.name}\t9"); T.look(w, f.name, f"a file of {kb} KB deleted while it goes, gone on the others", f"nofile\t{f.name}\t20")
        s += each(kb) + 4
    r = finish(T, s + 3, "filesgone", homes); judge_files("filesgone", [], fs); T.times(r)
try:
    ns, env = net(); homes = vaults(); globals()[part]()
finally: stop()
print("wire:", (new / "wire.log").read_text().splitlines()[-1]); print(f"{len(faults)} faults"); sys.exit(bool(faults))
