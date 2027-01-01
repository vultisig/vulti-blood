"""agent.py VULTI_UI TOOLS NEW_FOLDER DEVICES LOGINS [WALKS]: members.py's walks with our vulti-agent in e's place (TOOLS/ours/vulti-agent, harness-agent-net/build.sh), steered over MCP as an agent's client does: it lists, gets, asks the owner for logins, saves, changes, is ended, killed and started again, while ways are cut.
Every login is ask-first for it. The model: it sees a login's name only while that is shared; its password only once an owner device pressed Allow, and then the last one, until it hears that the share ended: shared again, it has to ask again. Its saves and changes as in members.py, whose REMOVE=1 and E=on hold here too; removed, it says so and keeps nothing of the owner's."""
import os, pathlib, sys
exec(compile((pathlib.Path(sys.argv[0]).resolve().parent / "members.py").read_text(), "members.py", "exec"), m := {**globals(), "__name__": "members"}); globals().update({k: v for k, v in m.items() if k != "__name__"})
class Agent:
    """Its own program, with what a walk asks of a device."""
    def __init__(s, home, tag): s.w, s.dir, s.tag, s.p, s.n, s.runs, s.open = "e", home, tag, None, 0, 0, False; s.home = home; s.busy, s.hold = threading.RLock(), threading.RLock()
    def cmd(s, *a): return inside(g["ns"][3], [str(tools / "ours" / "vulti-agent"), "--dir", str(s.dir), "--name", "Bot E", *a])
    def env(s): return {**g["env"], "VB_AGENTNET_AREA": g["env"]["VULTI_AREA"], "VB_AGENTNET_ROOTS": g["env"]["VULTI_ROOTS"]}
    def up(s):
        s.runs += 1; s.n = 0; s.base = new / f"{s.tag}-e{s.runs}"; s.p = start(s.cmd("mcp"), stdin=subprocess.PIPE, stdout=open(f"{s.base}.log", "wb"), stderr=open(f"{s.base}.err", "wb"), env=s.env()); s.ask("initialize", {"protocolVersion": "2024-11-05", "capabilities": {}, "clientInfo": {"name": "walk", "version": "1"}}); say("e", "started")
    def ask(s, method, params, secs=75):
        with s.busy:
            if s.p is None or s.p.poll() is not None: raise Gone(f"e is not running (exit {s.p and s.p.poll()})")
            s.n += 1; at = os.path.getsize(f"{s.base}.log"); end = time.time() + secs
            try: s.p.stdin.write((json.dumps({"jsonrpc": "2.0", "id": s.n, "method": method, "params": params}) + "\n").encode()); s.p.stdin.flush()
            except OSError: raise Gone(f"e ended: exit {s.p.wait()}")
            while time.time() < end:
                with open(f"{s.base}.log", "rb") as f: f.seek(at); t = f.read()
                for l in t.split(b"\n")[:-1]:
                    r = json.loads(l)
                    if r.get("id") == s.n: return r.get("result", r)
                if s.p.poll() is not None: raise Gone(f"e ended: exit {s.p.poll()}")
                time.sleep(.005)
            raise Stuck(f"e did not answer {params} in {secs} s")
    def tool(s, name, **a): return " ".join(c.get("text", "") for c in s.ask("tools/call", {"name": name, "arguments": a}).get("content", []))
    # What members.py says to a device.
    def do(s, line, patience=60):
        if line in ("leave\tquit", "end"):
            if s.p.poll() is None: s.p.stdin.close()
            return True, ""
        if line == "queued": return True, "member" if "Shared by" in s.tool("vulti_status") else "none"
        if line.startswith("rest"): time.sleep(float(line.split("\t")[1]))
        return True, ""
    def must(s, *lines, patience=0): pass
    def state(s): return dict(screen="locked", open=False, saving=False, entries=0, sheet=False, error="")
    def kill(s):
        if s.p and s.p.poll() is None: os.killpg(s.p.pid, signal.SIGKILL); s.p.wait()
class Bot(Member):
    def begin(s):
        s.e = e = Agent(s.home / "e", s.tag); s.forbidden, s.removed, s.keeps, s.sent, s.fmark, s.found_files, s.asked = {}, False, set(), {}, {}, [], 0; s.on, s.ever, s.fgiven, s.switch = dict.fromkeys(KINDS_, False), set(), set(), threading.RLock(); a = s.d["a"]
        for n in (1, 2): a.must("esc", "nav\tadd", f"type\t#0\tfirst{n}.example", "type\t#1\tzed", f"type\t#2\tTest-first{n}", "press\tSave\t9"); l = Login(f"first{n}.example", f"Test-first{n}"); s.plain(l); s.logins.append(l); s.shown(a, l); s.turn(a, l)
        code = s.x / "share.txt"; a.must("sharepage", "press\tShow share code", "rest\t2", f"savecode\t{code}"); j = start(e.cmd("join", code.read_text()), stdout=open(new / f"{s.tag}-join.log", "wb"), stderr=subprocess.STDOUT, env=e.env()); code.unlink()
        a.must("shown\tShare\t30", "press\tShare", "shown\tDone\t30", "press\tDone"); a.do("esc"); assert j.wait(60) == 0, "the agent did not join"; e.up(); s.d["e"] = e; s.hosts = [x["host"] for x in s.base["E"].values() if x["host"]][::max(1, len(s.base["E"]) // 8)]; s.look(True)
    def plain(s, l, by=False): super().plain(l, by); l.names, l.granted, l.was = by, False, False; l.allowed = {l.word} if by else set()
    def will(s, y, l, word):
        if s.model(l).shared and (l.granted or l.was) and not s.removed: l.allowed.add(word)
    def turn(s, y, l):
        # An end that e has not heard of before the login is shared again leaves the permission as it was: then it may have the password.
        if not l.shared: l.names = True; l.was and l.allowed.add(l.word)
        else: l.was = l.was or l.granted; l.granted = False
        keep = set(l.allowed); super().turn(y, l); l.allowed = keep   # to be shared gives the name alone
    def finds(s):
        """(site, password, how) of each that it is told of; how: theirs, waits (its own change), ask (the name alone)."""
        with lock: q = [l.host for l in s.logins] + s.hosts
        out = []
        for h in q:
            t = s.e.tool("vulti_get", site=h)
            if t.startswith("["): out += [(h, x.get("password", ""), "ask" if x.get("ask") else "waits" if x.get("pending_change") else "theirs") for x in json.JSONDecoder().raw_decode(t)[0]]
            elif not re.match(r"No shared login|no longer shared", t): raise No(f"e: vulti_get {h}: {t[:200]}")
        return out
    def look(s, whole=False):
        got = s.finds(); bad = []; now_ = collections.defaultdict(list)
        with lock: all_ = {l.host: s.model(l) for l in s.logins}
        for h, w, k in got:
            l = all_.get(h)
            if l is None: bad.append(f"LEAK: e is told of {h}, which was never shared")
            elif not l.names and not l.shared: bad.append(f"LEAK: e is told of {h}, which was never shared")
            elif h in s.forbidden and (not s.forbidden[h] or w in s.forbidden[h]) and (w or not s.forbidden[h]): bad.append(f"LEAK: e is told {w or 'the name'} of {h}, saved after its removal")
            elif k != "ask" and w not in l.allowed: bad.append(f"LEAK: e has {w} of {h}, which it was not allowed")
            now_[h].append((w, k))
        for b in bad: fault(f"{s.tag}: {b}")
        s.did["looked"] += 1; out = []
        if whole:
            for h, l in all_.items():
                want = 1 if l.shared and not l.gone else 0; x = now_[h]
                if len(x) != want: out.append(f"e is told of {h} {len(x)} times, not {want}: {x}")
                elif want and l.granted and not l.asked and x[0] != (l.word, "theirs"): out.append(f"e was allowed {h}, which has {l.word}, and is told {x[0]}")
                elif want and not l.granted and not l.was and not l.by and x[0][1] != "ask": out.append(f"e was not allowed {h} since it is shared, and is told {x[0]}")
        return out
    def saves(s, host, word):
        t = s.e.tool("vulti_add", site=host, username="zed", password=word)
        if not t.startswith("Saved"): raise No(f"e: vulti_add: {t[:200]}")
    def grants(s):
        """It asks for a login, and whichever owner device shows it says Allow or Decline."""
        with lock:
            c = [l for l in s.logins if s.model(l).shared and not l.gone and not l.busy and not l.granted]
            if not c or s.asked >= 9: return   # ten an hour
            l = s.r.choice(c[-12:]); l.busy = True
        s.asked += 1; held = None
        try:
            open_ = [s.d[w] for w in D if s.d[w].open]
            if not open_: return
            y = s.r.choice(open_)
            if not y.hold.acquire(timeout=8): return
            held = y; s.home_(y); y.do("esc")
            if not y.do(f"seen\t{l.host}\t{l.word}\t2")[0] or not s.ready(y, l, "allow"): s.did["not there yet"] += 1; return
            if not any(h == l.host for h, _, _ in s.finds()): s.did["e has it not yet"] += 1; return
            r = {}; th = threading.Thread(target=lambda: r.__setitem__("t", s.safe(lambda: s.e.tool("vulti_need_logins", logins=[{"site": l.host, "username": "zed"}], purpose="use", reason="a walk", wait_seconds=25)))); th.start()
            if not y.do("shown\tAllow\t22")[0]: s.did["ask not shown"] += 1; th.join(); return
            yes = s.r.random() < .8
            if yes: l.allowed.add(l.word); l.granted = True
            good, why = y.do("press\t" + ("Allow" if yes else "Decline")); th.join()
            if not good: s.did["no Allow"] += 1; say("no Allow:", why); return
            s.did["allowed" if yes else "declined"] += 1; say("e", "is allowed" if yes else "is declined", l.host, r.get("t", "")[:90])
        finally:
            l.busy = False
            if held:
                try: held.do("esc")
                except (Gone, Stuck): pass
                held.hold.release()
    def safe(s, f):
        try: return f()
        except (Gone, Stuck) as e: return str(e)
    def other(s):
        e, r = s.e, s.r
        if e.p.poll() is not None:
            if r.random() < .5: e.up(); s.did["e starts"] += 1
            else: time.sleep(r.random() * 3)
            return
        what = r.choices(["save", "ask", "change", "rest", "quit", "kill"], [26, 26, 14, 16, 3, 2])[0]; say("e", what)
        if what == "save":
            s.n += 1; l = Login(f"n{s.n}e.example", f"Test-{s.n}!e"); s.plain(l, True); l.busy = True; s.logins.append(l)
            try: s.saves(l.host, l.word); l.busy = False; s.sent[l.host] = now()
            except Exception: s.logins.remove(l); raise
        elif what == "ask": s.grants()
        elif what == "change":
            with lock:
                c = [l for l in s.logins if s.model(l).granted and l.shared and not l.gone and not l.busy and not l.asked]
                if not c or len(s.waiting) > 14: return
                l = r.choice(c); l.busy = True
            try:
                if (l.host, l.word, "theirs") not in s.finds(): s.did["e has it not yet"] += 1; return
                s.n += 1; word = f"Test-{s.n}!ec"; l.allowed.add(word); l.asked = True; t = e.tool("vulti_edit", site=l.host, username="zed", password=word)
                if not t.startswith("Saved"): raise No(f"e: vulti_edit: {t[:200]}")
                s.waiting.append((l.host, "zed", word))
            finally: l.busy = False
        elif what == "rest": time.sleep(r.random() * 6)
        elif what == "quit": e.do("leave\tquit"); e.p.wait(40)
        elif what == "kill": e.kill()
        s.did["e " + what] += 1
        if e.p.poll() is None: s.look()
if __name__ == "__main__":
    try: g["main"](Bot)
    finally: TOOK and print(f"the agent had all of it, and no more, after {' '.join(f'{x:.1f}' for x in TOOK)} s")
