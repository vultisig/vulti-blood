"""half.py VULTI_UI HALF a|b MODE START_MS OUT [ROUNDS] [NOTHING]: one device of a two-device TEST vault (make.py) on this machine; the other half runs on another one with
the same words but `b` for `a`. Nothing passes between the two but what the apps say to each other: both keep one timetable that begins at START_MS (ms since 1970).
So any host can take a half: a runner, a rented server, a person's machine. Linux, root (the network is cut by iptables for this app's group alone).
MODE is VULTI_NET: i iroh (always by its relay), tr tailcat by the relay alone, t tailcat with direct ways, ti both. The relays are the public ones that people get, unless
VULTI_AREA and VULTI_ROOTS say otherwise. GID: another group, for two halves on one machine in a rehearsal. OUT/<a|b>.json: the time of each event by this machine's clock; join.py puts the two together.
A round, the roles change with each: K keeps its vault open, L locks and asks. Everything but the start comes twice in it.
    start   both apps start and are opened with the picture     -> the Inbox says that the other is connected, and by which way
    save    K saves a login, then L does                        -> the other one has it
    lock    L locks and asks for a code at its browser door     -> K shows the request
    restart L's app ends and is started again, and asks at once -> the same
    frozen  K stands still for 60 s, then L asks; then L does   -> the same
    cut     K has no network for 30 s, then L asks; then L      -> the same
No log says a key, a picture or an address. It is for a few runs by hand: with the public relays, that others pay for, never in a loop.
Exit 0: this half went through its timetable (what did not come is a result, not a failure); 1: it did not; 3: NOT RUN, with the reason."""
import json, os, pathlib, signal, subprocess, sys, threading, time
ui, half, me, mode, start, out = sys.argv[1:7]; rounds = int(sys.argv[7]) if len(sys.argv) > 7 else 3; start = int(start)
ui = os.path.abspath(ui); half = pathlib.Path(half).absolute(); out = pathlib.Path(out).absolute(); out.mkdir(parents=True, exist_ok=True); GID = int(os.environ.get("GID", 47823)); V = "blood test one"; MARK = "ada@mail.example · 2FA"
other = {"a": "Mac B", "b": "Mac A"}[me]; now = lambda: int(time.time() * 1000)
# Seconds from a round's beginning. The first link has 70: two that are opened at the same moment by the relay took a minute here (2026-12-31).
OPEN, SAVES, LOCK, ASKS, RESTARTS, FROZEN, CUT, END = 2, (80, 97, 114, 131), 148, (152, 182), (216, 248), (279, 371), (463, 524), 584; ROUND = 592; FREEZE = 60; AWAY = 30; WAIT = 24; SAW = 15
assert SAVES[1] - SAVES[0] > SAW + 1 and RESTARTS[0] - ASKS[1] > WAIT + 5 and ROUND < 600   # the rented machines are held for ten minutes at most
if os.geteuid(): print("half: NOT RUN: it needs root"); sys.exit(3)
if now() > start - 3000: print(f"half: NOT RUN: {(now() - start) / 1000:.0f} s too late"); sys.exit(3)
def rule(*a, must=True):
    for t in ("iptables", "ip6tables"):
        r = subprocess.run([t, "-w", *a], capture_output=True, text=True)
        if r.returncode and must and t == "iptables": print("half: NOT RUN:", t, *a, r.stderr.strip()); sys.exit(3)
MINE = ["-m", "owner", "--gid-owner", str(GID)]; DROPS = [["OUTPUT", *MINE, "-j", "DROP"], ["INPUT", "-m", "connmark", "--mark", str(GID), "-j", "DROP"]]
rule("-t", "mangle", "-A", "OUTPUT", *MINE, "-j", "CONNMARK", "--set-mark", str(GID))
def cut(on):
    for d in DROPS: rule("-I" if on else "-D", *d)
def off():
    """How far this clock is from the true time, as the system knows it: said beside the results, since one machine's times are compared with the other's."""
    try: t = subprocess.run(["chronyc", "-c", "tracking"], capture_output=True, text=True, timeout=5).stdout.split(","); return {"offset_ms": float(t[4]) * 1000, "error_ms": (float(t[10]) / 2 + float(t[11])) * 1000, "from": t[1]}
    except Exception: pass
    try: t = dict(l.strip().split(": ", 1) for l in subprocess.run(["timedatectl", "timesync-status"], capture_output=True, text=True, timeout=5).stdout.splitlines() if ": " in l); return {"offset": t["Offset"], "delay": t["Delay"], "jitter": t["Jitter"]}
    except Exception as e: return {"unknown": type(e).__name__}
events = []; lock = threading.Lock(); wrong = []
def note(k, name, ms, ok=True, said=""):
    with lock: events.append(dict(round=k, name=name, ms=ms, ok=ok, **({"said": said} if said else {})))
class App:
    """One run of the app by a script: (name or None, line) each; `name` has the moment at which that line was done."""
    def __init__(self, k, tag, steps):
        self.k, self.steps, self.log = k, steps, out / f"{me}-{k:02d}-{tag}.log"; f = out / f"{me}-{k:02d}-{tag}.txt"; f.write_text("\n".join(l for _, l in steps) + "\n")
        env = {**os.environ, "VULTI_NET": mode, "VULTI_THREADS": "1", "VULTI_STAMPS": "1", "VULTI_XFER": str(half / "kit"), "VULTI_LINK": str(out / "nobody"), "VULTI_NAME": f"Mac {me.upper()}"}
        note(k, f"{tag}.launched", now()); self.p = subprocess.Popen([ui, "walk", str(half), str(f)], stdout=open(self.log, "wb"), stderr=subprocess.STDOUT, start_new_session=True, group=GID, extra_groups=[], env=env)
    def end(self, most):
        try: self.p.wait(most)
        except subprocess.TimeoutExpired: os.killpg(self.p.pid, signal.SIGKILL); self.p.wait(); wrong.append(f"round {self.k}: the app did not end by itself")
        todo = iter(self.steps); step = None; tail = []
        for l in self.log.read_text(errors="replace").splitlines():
            if l.startswith(("ok   ", "FAIL ")):
                step = next(todo, None); ok = l.startswith("ok"); tail = []
            if step is None: continue
            tail.append(l)
            if "  @" not in l or not l.rsplit("@", 1)[1].isdigit(): continue
            ms = int(l.rsplit("@", 1)[1]); name, line = step; step = None
            if name == "way":
                w = [x for x in tail if f"{other}, Connected" in x]; note(self.k, "way", ms, bool(w), w[0].split("Connected")[1].strip(" ()") if w else "")
            elif name: note(self.k, name, ms, ok)
            elif not ok: wrong.append(f"round {self.k}: {line!r}: {l[:160]}")
        if next(todo, None): wrong.append(f"round {self.k}: the script stopped before its end, exit {self.p.returncode}")
def sleep_to(ms): time.sleep(max(0, (ms - now()) / 1000))
def shows(at, what): return [(None, f"at\t{at}"), (f"{what}.clear", f"expectnot\t{MARK}"), (f"{what}.shown", f"expect\t{MARK}\t{WAIT}"), (None, "press\tShare"), (None, "sleep\t4"), (None, "press\tDone")]
def asks(at, what): return ([(None, f"at\t{at}")] if at else []) + [(f"{what}.asks", "state"), (f"{what}.query", "browser\t/x/query.json"), (f"{what}.used", "browser\t/x/used.json")]
def saves(at, n, who): return [(None, f"at\t{at}"), (None, "nav\tadd"), (None, "sleep\t0.8"), (None, f"type\t#0\t{who}{n}.example"), (None, "type\t#1\tzed"), (f"save{n}.press", f"type\t#2\tTest-{who}{n}!x"), (f"save{n}.saved", "press\tSave")]
def sees(at, n, who): return [(None, f"at\t{at}"), (f"save{n}.seen", f"waitentry\t{who}{n}.example\tTest-{who}{n}!x\t{SAW}")]
print(f"half {me}: {mode}, {rounds} rounds from {time.strftime('%H:%M:%S', time.gmtime(start / 1000))} UTC, {ROUND * rounds / 60:.0f} minutes; the clock: {off()}", flush=True)
try:
    for k in range(rounds):
        t = start + k * ROUND * 1000; at = lambda s: t + int(s * 1000); keeps = (me == "a") == (k % 2 == 0); K, L = ("a", "b") if k % 2 == 0 else ("b", "a")
        sleep_to(t)
        first = [(None, "wait\tlocked\t8"), (None, "drop\t/x/picture.png"), (None, "wait\temergencyopen\t20"), (None, f"type\tVault name\t{V}"), (None, "press\tOpen"), ("start.open", "wait\tunlocked\t10"),
                 (None, "press\tInbox"), ("start.linked", f"expect\t{other}, Connected\t{SAVES[0] - OPEN - 8}"), ("way", "tree"), (None, "press\tDone")]
        for i, s in enumerate(SAVES):
            n = 4 * k + i; who = K if i % 2 == 0 else L; first += saves(at(s), n, who) if who == me else sees(at(s) - 300, n, who)
        after = [(f"frozen{w}", s + FREEZE + 1) for w, s in zip("KL", FROZEN)] + [(f"cut{w}", s + AWAY + 1) for w, s in zip("KL", CUT)]
        if keeps:
            all_ = [("lock1", ASKS[0]), ("lock2", ASKS[1]), ("restart1", RESTARTS[0]), ("restart2", RESTARTS[1]), *after]
            app = App(k, "open", first + sum((shows(at(s) - 300, w) for w, s in all_), []) + [(None, f"at\t{at(END)}"), (None, "press\tInbox"), ("way", "tree"), (None, "press\tDone"), (None, "lock"), (None, "end")])
        else:
            app = App(k, "open", first + [(None, f"at\t{at(LOCK)}"), (None, "lock"), (None, "wait\tlocked\t5")] + asks(at(ASKS[0]), "lock1") + asks(at(ASKS[1]), "lock2") + [(None, f"at\t{at(RESTARTS[0] - 5)}"), (None, "end")])
            for i, s in enumerate(RESTARTS):
                sleep_to(at(s - 5)); app.end(4.5); sleep_to(at(s))
                last = [(None, f"at\t{at(RESTARTS[1] - 5)}")] if i == 0 else sum((asks(at(s), w) for w, s in after), []) + [(None, f"at\t{at(END)}")]
                app = App(k, f"again{i + 1}", [(None, "wait\tlocked\t8")] + asks(None, f"restart{i + 1}") + last + [(None, "end")])
        for i in (0, 1):
            sleep_to(at(FROZEN[i]))
            if keeps == (i == 0): os.killpg(app.p.pid, signal.SIGSTOP); note(k, "stopped", now()); sleep_to(at(FROZEN[i] + FREEZE)); os.killpg(app.p.pid, signal.SIGCONT); note(k, "thawed", now())
        for i in (0, 1):
            sleep_to(at(CUT[i]))
            if keeps == (i == 0): cut(True); note(k, "cut", now()); sleep_to(at(CUT[i] + AWAY)); cut(False); note(k, "back", now())
        app.end((at(ROUND) - now()) / 1000 - 1)
        print(f"half {me}: round {k} done, {len(wrong)} steps wrong so far", flush=True)
finally:
    for d in DROPS:
        rule("-D", *d, must=False)
    rule("-t", "mangle", "-D", "OUTPUT", *MINE, "-j", "CONNMARK", "--set-mark", str(GID), must=False)
    (out / f"{me}.json").write_text(json.dumps(dict(me=me, mode=mode, rounds=rounds, start=start, clock=off(), events=events, wrong=wrong), indent=0))
for w in wrong[:12]: print("BAD  ", w)
print(f"half {me}: {'FAILED' if wrong else 'ok'}: {rounds} rounds, {len(events)} events, {len(wrong)} steps wrong"); sys.exit(bool(wrong))
