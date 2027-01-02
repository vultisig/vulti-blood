"""ways.py VULTI_UI TOOLS NEW_FOLDER DEVICES LOGINS [WALKS]: two or three whole apps with one vault, both libraries on, each steered by lot while the ways between them are cut, brought back and changed by lot.
VULTI_UI: the app with driver.patch, both libraries on. TOOLS: a folder with wire6 (cc -O2 wire6.c), tailcat-peer (../../net/tailcat-peer) and iroh-relay (../../net/iroh/README.md). Needs root; nothing leaves the machine. Test vaults alone. SEED=1 STEPS=60 VAULTS=FOLDER NET=ti BIG=16000 (KB, the largest file) CALM=1: no cuts. KILLS=12: killed so often, where a save is 26, and while it starts too. LONG=35,60: cuts of about so many seconds, most of them of everything. REMOVE=1, three devices: then a fourth takes
the third one's place while ways are cut, and nothing made after that may come to the third, not even sealed; PLANT=1 puts it there, and has to be found. LATEST=8: seconds that a change may take once a relay is whole again. An app with the switches as a release build has them (../../net/members/off.patch) stays on one way until that is lost: LATEST=60.
At the end all ways are back, all devices open, and each is held against a model of what was saved: every login once with its last password and those before in its history, every file byte for byte, what was deleted gone."""
import collections, hashlib, json, mmap, os, pathlib, random, re, shutil, signal, subprocess, sys, threading, time
if os.environ.get("INSIDE") != "1":
    os.environ["INSIDE"] = "1"; os.execvp("unshare", ["unshare", "-m", "--propagation", "private", sys.executable, "-I", *sys.argv])
ui, tools, new, M, logins = os.path.abspath(sys.argv[1]), pathlib.Path(sys.argv[2]).absolute(), pathlib.Path(sys.argv[3]).absolute(), int(sys.argv[4]), int(sys.argv[5]); W = int(sys.argv[6]) if len(sys.argv) > 6 else 1
D = "abc"[:M]; V = "blood test ways"; SEED = int(os.environ.get("SEED", "1")); STEPS = int(os.environ.get("STEPS", "60")); BIG = int(os.environ.get("BIG", "16000")); NET = os.environ.get("NET", "ti"); CALM = os.environ.get("CALM") == "1"; KILLS = float(os.environ.get("KILLS", ".8")); LONG = [float(x) for x in os.environ.get("LONG", "").split(",") if x]
SEAT = {"a": 0, "b": 1, "c": 2, "d": 1}; SEATS = 3; WHO = {i: w for i, w in enumerate(D)}   # each device's place on the wire, how many there are, and whose ways are cut by lot
HOSTS = [f"{n}.relay.n0.iroh.link" for n in ("use1-1", "usw1-1", "euc1-1", "aps1-1")]; kids = []; faults = []; new.mkdir(parents=True); t00 = time.time(); now = lambda: int(time.time() * 1000)
def sh(*a, **k): return subprocess.run(a, check=True, capture_output=True, text=True, **k).stdout
def inside(p, c): return ["nsenter", f"--net=/proc/{os.getpid()}/fd/{p.net}", *c]   # by a file that is held open: the number of a process may be another's by now
def start(c, **k): p = subprocess.Popen(c, start_new_session=True, **k); kids.append(p); return p
def stop():
    for sig in (signal.SIGTERM, signal.SIGKILL):
        for p in reversed(kids):
            if p.poll() is None:
                try: os.killpg(p.pid, sig)
                except ProcessLookupError: pass
        time.sleep(1)
signal.signal(signal.SIGTERM, lambda *a: sys.exit(9)); lock = threading.RLock(); diary = open(new / "diary.txt", "w")
def say(*a):
    with lock: l = f"{time.time() - t00:8.2f} " + " ".join(map(str, a)); print(l, file=diary, flush=True)
def fault(t):
    with lock: faults.append(t); say("FAULT", t); print("FAULT", t, flush=True)
def net():
    global cut
    ns = [start(["unshare", "-n", "sleep", "1000000"]) for _ in range(SEATS + 1)]; time.sleep(.3)
    for p in ns: assert p.poll() is None; p.net = os.open(f"/proc/{p.pid}/ns/net", os.O_RDONLY)
    assert len({os.fstat(p.net).st_ino for p in ns} | {os.stat("/proc/self/ns/net").st_ino}) == len(ns) + 1, "each has a network of its own"
    f = open(new / "cut", "wb"); f.write(bytes(64)); f.close()
    cut = mmap.mmap(os.open(new / "cut", os.O_RDWR), 64)
    w = start([str(tools / "wire6"), "50000", "25000", *(f"/proc/{p.pid}/ns/net" for p in ns), str(new / "cut")], stdout=open(new / "wire.log", "w"))
    while "up" not in (new / "wire.log").read_text(): time.sleep(.05); assert w.poll() is None, "the wire"
    for p in ns: sh(*inside(p, ["ip", "link", "set", "lo", "up"])); sh(*inside(p, ["sh", "-c", "echo 1 > /proc/sys/net/ipv4/conf/all/promote_secondaries; echo 1 > /proc/sys/net/ipv4/conf/wire0/promote_secondaries"]))
    for i in range(4): sh(*inside(ns[SEATS], ["ip", "addr", "add", f"198.51.100.{131 + i}/32", "dev", "wire0"]))
    k = new / "net"; k.mkdir()
    peer = start(inside(ns[SEATS], [str(tools / "tailcat-peer"), "serve", "-file", str(k / "real.json")]), stdin=subprocess.PIPE, stdout=open(k / "peer.log", "w"), stderr=subprocess.STDOUT, env={**os.environ, "VN_RELAY_IP": "198.51.100.130", "VN_RELAY_PORT": "9443"})
    for _ in range(100):
        if (k / "real.json").exists() and (k / "real.json").stat().st_size: break
        time.sleep(.1); assert peer.poll() is None, (k / "peer.log").read_text()
    time.sleep(.2); r = json.loads((k / "real.json").read_text()); (k / "root.pem").write_text(r["derp_tls_cert"])
    (k / "area.json").write_text(json.dumps({"RegionID": 900, "RegionCode": "test", "RegionName": "Test", "Nodes": [{"Name": "900a", "RegionID": 900, "HostName": "198.51.100.130", "IPv4": "198.51.100.130", "IPv6": "none", "STUNPort": r.get("stun_port", -1), "DERPPort": r["derp_tls_port"]}]}))
    (k / "hosts").write_text("127.0.0.1 localhost\n" + "".join(f"198.51.100.{131 + i} {h} {h}.\n" for i, h in enumerate(HOSTS))); q = lambda *a: sh("openssl", *a, cwd=k)
    q("req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256", "-nodes", "-days", "2", "-subj", "/CN=a root of this test", "-addext", "basicConstraints=critical,CA:TRUE", "-keyout", "ca.key", "-out", "ca.pem")
    q("req", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256", "-nodes", "-subj", "/CN=relay", "-keyout", "key.pem", "-out", "csr")
    (k / "ext").write_text("subjectAltName=" + ",".join("DNS:" + h for h in HOSTS) + "\nextendedKeyUsage=serverAuth\n"); q("x509", "-req", "-in", "csr", "-CA", "ca.pem", "-CAkey", "ca.key", "-CAcreateserial", "-days", "2", "-extfile", "ext", "-out", "cert.pem")
    (k / "roots").write_text(pathlib.Path("/etc/ssl/certs/ca-certificates.crt").read_text() + (k / "ca.pem").read_text())
    for a, b in (("hosts", "/etc/hosts"), ("roots", "/etc/ssl/certs/ca-certificates.crt")): sh("mount", "--bind", str(k / a), b)
    (k / "relay0.toml").write_text(f'enable_relay = true\nhttp_bind_addr = "198.51.100.131:80"\nenable_metrics = false\nenable_quic_addr_discovery = false\nrelay_urls = ["https://{HOSTS[0]}./"]\n[tls]\nhttps_bind_addr = "198.51.100.131:443"\nhostname = "{HOSTS[0]}"\ncert_mode = "Manual"\nmanual_cert_path = "{k}/cert.pem"\nmanual_key_path = "{k}/key.pem"\n')
    start(inside(ns[SEATS], [str(tools / "iroh-relay"), "--config-path", str(k / "relay0.toml")]), stdout=open(k / "relay0.log", "w"), stderr=subprocess.STDOUT); time.sleep(.6)
    assert all(p.poll() is None for p in kids), "a relay did not start: " + (k / "relay0.log").read_text()[-500:]
    env = {x: y for x, y in os.environ.items() if x.lower() not in ("ssl_cert_file", "ssl_cert_dir", "https_proxy", "http_proxy", "all_proxy", "no_proxy")}
    return ns, {**env, "VULTI_AREA": str(k / "area.json"), "VULTI_ROOTS": str(k / "root.pem"), "VULTI_THREADS": "1", "VULTI_STAMPS": "1", "VULTI_WINDOW": "1"}
class Dev:
    """One app, asked line by line. `do` gives whether it went well and what was said."""
    def __init__(s, w, home, tag): s.w, s.home, s.tag, s.p, s.n, s.open, s.life = w, home, tag, None, 0, False, 0; s.busy, s.hold = threading.RLock(), threading.RLock()
    def up(s):
        with s.busy: s.up_()
    def up_(s):
        s.life += 1; s.n = 0; s.base = new / f"{s.tag}-{s.w}{s.life}"; (s.base.with_suffix(".cmd")).write_text(""); s.base.with_suffix(".txt").write_text(f"follow\t{s.base}.cmd\n"); x = new / "x" / s.tag; x.mkdir(parents=True, exist_ok=True); (new / "link").mkdir(exist_ok=True)
        s.p = start(inside(ns[SEAT[s.w]], [ui, "walk", str(s.home), f"{s.base}.txt"]), stdout=open(f"{s.base}.log", "wb"), stderr=subprocess.STDOUT, env={**env, "VULTI_NET": NET, "VULTI_NAME": f"Mac {s.w.upper()}", "VULTI_XFER": str(x), "VULTI_LINK": str(new / "link")}); s.open = False; say(s.w, "started")
    def do(s, line, patience=60):
        with s.busy:
            if s.p is None or s.p.poll() is not None: raise Gone(f"{s.w} is not running (exit {s.p and s.p.poll()})")
            s.n += 1; mark = f"#{s.n}".encode(); at = os.path.getsize(f"{s.base}.log")
            with open(f"{s.base}.cmd", "a") as f: f.write(line + "\n")
            end = time.time() + patience
            while True:
                b = open(f"{s.base}.log", "rb"); b.seek(at); t = b.read(); b.close()
                if mark in t.split(b"\n"): break
                if s.p.poll() is not None: raise Gone(f"{s.w} ended within {line!r}: exit {s.p.poll()}: {t[-300:]!r}")
                if time.time() > end: raise Stuck(f"{s.w} did not answer {line!r} in {patience} s")
                time.sleep(.01)
            t = t[:t.index(mark)].decode(errors="replace").split("\n"); k = [i for i, l in enumerate(t) if l[:5] in ("ok   ", "FAIL ")]
            r = " / ".join(l.strip() if i else l for i, l in enumerate(l for l in t[k[-1]:] if l and not l.startswith("[vulti]"))) if k else ""; return r.startswith("ok"), r[5:].rsplit("  @", 1)[0].strip()
    def must(s, *lines, patience=90):
        for l in lines:
            good, said = s.do(l, patience)
            if not good: raise No(f"{s.w}: {l!r}: {said}")
    def state(s):
        k = s.do("is")[1].split(None, 7); s.open = k[2] == "open" if len(k) > 2 else False; return dict(screen=k[1], open=k[2] == "open", saving=k[3] == "saving", entries=int(k[4]), sheet=k[5] == "sheet", error=k[6] if len(k) > 6 else "")
    def kill(s):
        if s.p and s.p.poll() is None: os.killpg(s.p.pid, signal.SIGKILL); s.p.wait()
        s.open = False
class No(Exception): pass
class Gone(Exception): pass
class Stuck(Exception): pass
def both(*jobs):
    """Side by side; the first that fails is raised."""
    bad = []
    def run(j):
        try: j()
        except Exception as e: bad.append(e)
    ts = [threading.Thread(target=run, args=(j,)) for j in jobs]; [t.start() for t in ts]; [t.join() for t in ts]
    if bad: raise bad[0]
def vault():
    keep = (pathlib.Path(os.environ["VAULTS"]).absolute() if "VAULTS" in os.environ else new) / f"ways-{M}-{logins}"
    if (keep / "done").exists(): return keep
    shutil.rmtree(keep, ignore_errors=True); keep.mkdir(parents=True); d = {w: Dev(w, keep / w, "make") for w in D}; [x.up() for x in d.values()]; x = new / "x" / "make"; a = d["a"]; named = [f"type\tVault name\t{V}", f"type\tVault name again\t{V}", "press\tCreate vault"]
    if M == 3:
        a.must("wait\tlocked\t9", "press\tAdd vault", "press\tThis computer and two phones", "press\tContinue", *named, "wait\tsetup2\t20", "rest\t2", "savekey\t/x/two.png")
        d["b"].must("wait\tlocked\t8", "waitfile\t/x/two.png\t60", "drop\t/x/two.png"); a.must("wait\tsetup3\t60", "rest\t1", "savekey\t/x/three.png"); d["c"].must("wait\tlocked\t8", "waitfile\t/x/three.png\t60", "drop\t/x/three.png")
        both(*(lambda y=y: y.must("wait\tunlocked\t60") for y in d.values()))
    else:
        a.must("wait\tlocked\t8", "press\tAdd vault", "press\tThis computer, a phone", "press\tContinue", *named, "wait\tshowqr\t15", "rest\t0.3", "savekey\t/x/pic.png"); b = d["b"]; b.must("wait\tlocked\t8", "waitfile\t/x/pic.png\t30", "drop\t/x/pic.png")
        src = (SYNC := open(pathlib.Path(sys.argv[0]).resolve().parents[2] / "net/two/sync.py").read()); take = lambda n: [l for l in eval(next(y for y in src.splitlines() if y.startswith(f"    {n} = f\"")).split("=", 1)[1].strip(), {"V": V, "logins": logins}).split("\n") if l and l != "end"]
        A, B = take("A"), take("B"); ia = A.index("savekey\t/x/pic.png"); ib = B.index("drop\t/x/pic.png"); both(lambda: a.must(*A[ia + 1:], patience=200), lambda: b.must(*B[ib + 1:], patience=200))
        for y in d.values(): (y.home / "kit").mkdir(exist_ok=True); shutil.copy(x / "picture.png", y.home / "kit")
    if M == 3: a.must("rest\t3", f"benchlogins\t{logins}", patience=200); both(*(lambda y=y: y.must(f"count\t{logins}\t120", patience=130) for y in d.values()))
    for y in d.values(): y.must("rest\t12")
    for y in d.values(): y.must("lock", "wait\tlocked\t20", "rest\t1", "end"); y.p.wait(30)
    (keep / "done").write_text(""); print("the vault is made", flush=True); return keep
ALL = collections.defaultdict(list)
M2FA = "ada@mail.example · 2FA"; CODE = {"code": {"type": "add-code", "host": "www.amber.example", "username": "ada@mail.example", "text": "otpauth://totp/amber.example:ada?secret=JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP&issuer=amber.example"}, "query": {"type": "query", "host": "www.amber.example"}, "used": {"type": "used", "host": "www.amber.example", "username": "ada@mail.example"}}
ip = {w: 2 + 32 * i for w, i in SEAT.items()}; serial = 0
class Login:
    def __init__(s, host, word): s.host, s.word, s.past, s.gone, s.busy = host, word, [], False, False
class Walk:
    def __init__(s, k, keep):
        s.r = random.Random(f"{SEED}-{k}"); s.tag = f"w{SEED}x{k}"; s.home = new / s.tag; s.home.mkdir(); s.did = collections.Counter(); s.logins, s.files, s.calm = [], [], True; s.stop = False; s.last = time.time(); s.n = 0
        for w in D: shutil.copytree(keep / w, s.home / w)
        s.who = D; s.d = {w: Dev(w, s.home / w, s.tag) for w in D}; x = new / "x" / s.tag; x.mkdir(parents=True, exist_ok=True); s.x = x
        if M == 2: shutil.copy(s.home / "a" / "kit" / "picture.png", x)
        for n, j in CODE.items(): (x / f"{n}.json").write_text(json.dumps(j))
        s.base = None; s.waiting = []; s.opening = threading.RLock(); s.asking = threading.Lock(); s.late = []; s.net = []
    # ---- one and another device
    def unlock(s, w):
        y = s.d[w]
        if y.p is None or y.p.poll() is not None: y.up()
        with s.opening:
            st = y.state()
            if st["open"]: return True
            try:
                s.home_(y); y.must("wait\tlocked\t9")
                if M == 2: y.must("drop\t/x/picture.png", "wait\temergencyopen\t20", "rest\t0.2", "esc", "wait\temergencyopen\t1", f"type\tVault name\t{V}", "press\tOpen", "wait\tunlocked\t60")
                else:
                    hosts = [h for h in D if h != w and s.d[h].p and s.d[h].p.poll() is None and s.d[h].open]; s.n += 1; pic = f"code{s.n}.png"
                    if hosts:
                        h = s.d[s.r.choice(hosts)]
                        if not h.hold.acquire(timeout=5): return False
                        others = [s.d[x] for x in hosts if s.d[x] is not h and s.d[x].hold.acquire(timeout=3)]
                        try:
                            if not h.state()["open"]: return False
                            # One that rests on its list would lock itself when a code is shown (a rule of the released app).
                            for z in others: z.do("esc"); z.do("nav\tsettings")
                            h.must("linkbutton", "wait\thosting\t20", "rest\t1.2", f"savekey\t/x/{pic}"); y.must(f"drop\t/x/{pic}"); both(lambda: y.must("wait\tunlocked\t45"), lambda: h.must("wait\tunlocked\t45"))
                        finally:
                            h.hold.release()
                            for z in others:
                                try: z.do("nav\tback")
                                except (Gone, Stuck): pass
                                z.hold.release()
                    else:
                        o = next((h for h in D if h != w and s.d[h].p and s.d[h].p.poll() is None), None)
                        if o is None: o = next(h for h in D if h != w); s.d[o].up()
                        h = s.d[o]
                        if not h.hold.acquire(timeout=5): return False
                        try:
                            s.home_(h); h.must("wait\tlocked\t9", "press\tUnlock", "wait\tnamefalse\t5", f"type\tVault name\t{V}", "press\tUnlock", "wait\thosting\t20", "rest\t1.2", f"savekey\t/x/{pic}"); y.must(f"drop\t/x/{pic}"); both(lambda: y.must("wait\tunlocked\t45"), lambda: h.must("wait\tunlocked\t45")); h.state()
                        finally: h.hold.release()
                y.state(); y.fails = 0; s.did["unlock"] += 1; say(w, "unlocked"); return True
            except No as e:
                say(w, "did not unlock:", e); s.did["unlock failed"] += 1
                for z in s.d.values():
                    if z.p and z.p.poll() is None:
                        if z is y or z.hold.acquire(timeout=5):
                            try: s.home_(z); z.state()
                            except (Gone, Stuck): pass
                            z is y or z.hold.release()
                y.fails = getattr(y, "fails", 0) + 1
                if not s.calm_for(25) or y.fails < 3: return False
                fault(f"{s.tag}: {w} does not unlock though every way was whole for 25 s: {e}"); return False
    def home_(s, y):
        """Back to the locked home, as a person would, by the button that is there."""
        for _ in range(4):
            y.do("esc"); k = y.state()
            if k["screen"] in ("locked", "unlocked") and not k["sheet"]: return
            if not any(y.do("press\t" + b)[0] for b in ("Cancel", "OK", "Done", "Close", "Back", "Try again")): break
        k = y.state()
        if k["screen"] not in ("locked", "unlocked"): say(y.w, "no way home from", k, y.do("tree")[1][:600])
    leave = home_
    def calm_for(s, t): return s.calm and time.time() - s.last > t
    def closed(s, y): return not y.state()["open"]
    def form_gone(s, y): y.do("wait\tunlocked\t5")
    def act(s, w):
        y = s.d[w]; r = s.r; up = y.p is not None and y.p.poll() is None
        if not up:
            if r.random() < .5:
                y.up(); s.did["start"] += 1
                while KILLS > 1 and r.random() < .3: time.sleep(r.random() * 1.2); y.kill(); s.did["killed at a start"] += 1; y.up()
            else: time.sleep(r.random() * 3)
            return
        st = y.state()
        if not st["open"]:
            if r.random() < .35 and M >= 2 and s.code_ready: s.ask(w); return
            if r.random() < .2: time.sleep(r.random() * 6); return
            s.unlock(w); return
        if st["screen"] != "unlocked" or st["sheet"]: s.home_(y)
        y.do("esc")
        what = r.choices(["save", "edit", "delete", "file", "unfile", "rest", "lock", "quit", "kill"], [26, 24, 8, 12, 4, 10, 2, 1.5, KILLS])[0]; say(w, what)
        if what == "save":
            s.n += 1; l = Login(f"n{s.n}{w}.example", f"Test-{s.n}!{w}"); l.busy = True; s.logins.append(l); s.will(y, l, l.word)
            try: y.must("nav\tadd", f"type\t#0\t{l.host}", "type\t#1\tzed", f"type\t#2\t{l.word}", "press\tSave\t20")
            except No: s.logins.remove(l); raise
            s.shown(y, l); l.busy = False
        elif what in ("edit", "delete"):
            with lock:
                c = [l for l in s.logins if not l.gone and not l.busy]
                if not c: return
                l = r.choice(c[-12:]); l.busy = True
            try:
                if not y.do(f"seen\t{l.host}\t{l.word}\t{r.choice([0, 0, 2, 8])}")[0]: s.did["not there yet"] += 1; return
                if not s.ready(y, l, what): s.did["not ready"] += 1; return
                if what == "edit":
                    s.n += 1; word = f"Test-{s.n}!{w}e"; s.will(y, l, word); y.must(f"open\t{l.host}", "press\tEdit", f"type\t#2\t{word}", "press\tSave\t20"); l.past.append(l.word); l.word = word; s.shown(y, l)
                else:
                    y.must(f"open\t{l.host}", "press\tDelete", "press\tDelete\t5"); l.gone = True; y.must(f"gone\t{l.host}\t30")
            finally: l.busy = False
        elif what == "file":
            s.n += 1; kb = int(min(BIG, 20 * 2 ** (r.random() ** 1.6 * 9.7))); f = s.x / f"f{s.n}{w}.bin"; f.write_bytes(os.urandom(min(kb * 1000, 16777216))); x = [f, False, True]; s.files.append(x); s.files_will(y, f)
            try: y.must(f"give\t{f}", "shown\tAdd file\t20", "press\tSave\t20")
            except No: s.files.remove(x); raise
            if not y.do(f"isfile\t{f.name}\t60", 90)[0] and not y.state()["open"]: s.files.remove(x); return   # locked meanwhile, as it showed another device's code: the form is gone
            if not y.do(f"isfile\t{f.name}\t1")[0]: fault(f"{s.tag}: {w}: {f.name}: Save was pressed and after 60 s it is not there: {y.state()} {y.do('tree')[1][:700]}"); y.must("press\tSave\t3", f"isfile\t{f.name}\t60")
            x[2] = False; say(w, "file", f.name, kb, "KB")
        elif what == "unfile":
            with lock:
                c = [f for f in s.files if not f[1] and not f[2]]
                if not c: return
                f = r.choice(c); f[2] = True
            try:
                if not y.do(f"isfile\t{f[0].name}\t{r.choice([0, 3])}")[0] or not s.files_ready(y, f): s.did["not there yet"] += 1; return
                y.must(f"openfile\t{f[0].name}", "press\tDelete", "press\tDelete\t5"); f[1] = True; y.must(f"nofile\t{f[0].name}\t30")
            finally: f[2] = False
        elif what == "rest": y.do(f"rest\t{r.random() * 8:.2f}")
        elif what == "lock":
            y.must("lock", "wait\tlocked\t20"); y.state()
        elif what == "quit":
            y.do("leave\tquit"); y.p.wait(40); y.open = False
            if y.p.returncode not in (0, 6): fault(f"{s.tag}: {w} ended with {y.p.returncode} at a quit")
        elif what == "kill": y.kill()
        s.did[what] += 1
    # What a walk with another person in it adds (members.py).
    def ready(s, y, l, what): return True
    def will(s, y, l, word): pass
    def files_will(s, y, f): pass
    def files_ready(s, y, f): return True
    def begin(s): pass
    def lives(s): return D
    def shown(s, y, l):
        good, said = y.do(f"seen\t{l.host}\t{l.word}\t30")
        if not good:
            st = y.state()
            if st["open"]: fault(f"{s.tag}: {y.w}: {l.host}: Save was pressed and after 30 s it is not shown: {st}")
    def ask(s, w):
        """A locked device asks an open one for a code. One at a time: of two that ask, the sheet is the other's."""
        y = s.d[w]; o = [h for h in D if h != w and s.d[h].open]
        if not o or not s.asking.acquire(blocking=False): return
        h = s.d[s.r.choice(o)]
        if not h.hold.acquire(timeout=5): s.asking.release(); return
        try:
            s.home_(h)
            if h.state()["screen"] != "unlocked": return
            whole = s.calm_for(25); t = time.time(); y.do("browser\t/x/query.json"); y.do("browser\t/x/used.json")
            if not h.do(f"shown\t{M2FA}\t30")[0]:
                s.did["ask not shown"] += 1; say(w, "asks for a code:", h.w, "does not show it in 30 s")
                if whole and s.calm and h.state()["open"]: fault(f"{s.tag}: {w} asked for a code and {h.w} did not show it in 30 s though every way was whole")
                return
            s.late.append(("ask", time.time() - t, s.calm)); good, why, till = False, "no button that says Share and no more", time.time() + 3   # `press` takes "Shared" too, on a login's page, and that ends its sharing
            while not good and time.time() < till: good = bool(re.search(r"AXButton Share(?: /|\s*$)", h.do("tree")[1])); good or time.sleep(.05)
            if good: good, why = h.do("press\tShare\t3")
            if not good: s.did["no Share"] += 1; say(w, "asks", h.w, "and there is no Share:", why, h.do("tree")[1][:400]); return
            t = time.time(); good = y.do("coded\t30")[0]; took = time.time() - t; s.did["code" if good else "code not come"] += 1; say(w, "code from", h.w, good, f"{took:.2f} s")
            if good: s.late.append(("code", took, s.calm))
            elif whole and s.calm: fault(f"{s.tag}: {h.w} pressed Share and {w} had no code in 30 s though every way was whole")
        finally:
            try: h.do("esc")
            except (Gone, Stuck): pass
            h.hold.release(); s.asking.release()
    # ---- the network
    def chaos(s):
        """What is cut, for how long, by lot; now and then all is whole for a while."""
        r = random.Random(f"net{SEED}{s.tag}"); live = []; global serial
        def put(i, k, v):
            if cut[16 * i + k] != v: cut[16 * i + k] = v; s.net.append((now(), i, k, v))
        while not s.stop:
            t = time.time()
            for x in [x for x in live if x[0] < t]: live.remove(x); [put(i, k, 0) for i, k in x[1]]; say("  net: back:", x[2])
            s.last = s.last if s.calm == (not live) else t; s.calm = not live
            if len(live) < 3 and r.random() < .10:
                i = r.choice(list(WHO)); w = WHO[i]; all_ = r.random() < .35; who = list(WHO) if all_ else [i]; name = "all" if all_ else w
                kind = r.choices(["tailcat's relay", "iroh's relay", "both relays", "udp", "offline", "loss", "slow", "address", "pair"], [5, 5, 4, 5, 14 if LONG else 3, 3, 2, 4, 2])[0]; long = r.choice(LONG or [.3, 1, 3, 8, 20, 45]) * (.5 + r.random())
                if kind == "address":
                    serial += 1; old = ip[w]; ip[w] = 32 * i + 3 + serial % 27; p = ns[i]; a = ["ip", "addr"]
                    try:
                        gap = r.choice([0, 0, 2]); add = lambda: sh(*inside(p, a + ["add", f"198.51.100.{ip[w]}/24", "dev", "wire0"])); rem = lambda: sh(*inside(p, a + ["del", f"198.51.100.{old}/24", "dev", "wire0"]))
                        if gap: rem(); time.sleep(gap); add()
                        else: add(); rem()
                        for z in [["ip", "link", "set", "wire0", "up"]]: sh(*inside(p, z))
                        there = re.findall(r"inet ([0-9.]+)/", sh(*inside(p, a + ["show", "dev", "wire0"])))
                        if there != [f"198.51.100.{ip[w]}"]: fault(f"the rig: {w} has the addresses {there}, and should have .{ip[w]} alone")
                    except subprocess.CalledProcessError as e: fault(f"the rig: {e.stderr}")
                    s.net.append((now(), i, "address", 1)); s.last = time.time(); say(f"  net: {w} has another address, .{ip[w]}"); s.did["net address"] += 1; continue
                keys = {"tailcat's relay": [1], "iroh's relay": [2], "both relays": [1, 2], "udp": [3], "offline": [0], "loss": [7], "slow": [8], "pair": [(4, 5, 6, 9)[r.choice([j for j in WHO if j != i])]]}[kind]
                if any((j, k) in x[1] for x in live for j in who for k in keys): continue
                for j in who:
                    for k in keys: put(j, k, {7: 12, 8: 15}.get(k, 1))
                live.append((time.time() + long, [(j, k) for j in who for k in keys], f"{kind} of {name}")); s.calm = False; s.last = time.time(); s.did["net " + kind] += 1; say(f"  net: {kind} of {name} for {long:.1f} s")
            time.sleep(.5)
        for i in WHO:
            for k in range(16): put(i, k, 0)
        s.calm = True; s.last = time.time()
    # ---- the whole
    def run(s):
        t0 = time.time(); [y.up() for y in s.d.values()]; s.code_ready = False
        for w in D:
            for _ in range(3):
                if s.unlock(w): break
        y = s.d["a"]; y.must("nav\tadd", "type\t#0\twww.amber.example", "type\t#1\tada@mail.example", "type\t#2\tTest-1!amber", "press\tSave\t9", "seen\tamber.example\tTest-1!amber\t20"); y.do("browser\t/x/code.json"); s.code_ready = True
        for z in s.d.values(): z.do("seen\tamber.example\tTest-1!amber\t20")
        y.do("rest\t1"); s.dump(y, "base"); s.base = s.read("a", "base")
        s.begin(); c = None if CALM else threading.Thread(target=s.chaos); c and c.start()
        def life(w):
            for _ in range(STEPS):
                try:
                    with s.d[w].hold: s.act(w)
                except No as e: s.did["not done"] += 1; say(w, "not done:", e)
                except (Gone, Stuck) as e:
                    # One that quit, or was killed here, while another wanted its help.
                    if any(x in str(e) for x in ("(exit 0)", "(exit 6)", "(exit -9)", "exit -9:")): say(w, e); continue
                    fault(f"{s.tag}: {e}"); s.d[w].kill()
                except Exception as e: fault(f"{s.tag}: the script, {w}: {e!r}")
                time.sleep(s.r.random() * .8)
        ts = [threading.Thread(target=life, args=(w,)) for w in s.lives()]; [t.start() for t in ts]; [t.join() for t in ts]; s.stop = True; c and c.join()
        for i in range(64): cut[i] = 0
        say("all ways are whole; the end"); t1 = time.time(); s.last = t1; s.end(); print(f"{s.tag}: {len(s.logins)} logins, {len(s.files)} files, {time.time() - t0:.0f} s, the same after {s.took:.1f} s; {dict(sorted(s.did.items()))}; " + "; ".join(f"{k} {'whole' if c else 'cut'} " + " ".join(f"{x[1]:.1f}" for x in s.late if x[0] == k and x[2] == c) for k in ("ask", "code") for c in (True, False)), flush=True)
        s.goners = {l.host for l in s.logins if l.gone} | {f[0].name for f in s.files if f[1]}; s.mine = {l.host for l in s.logins} | {f[0].name for f in s.files}; json.dump(s.net, open(new / f"{s.tag}-net.json", "w")); s.times()
        if os.environ.get("REMOVE") == "1" and s.ok: s.removal()
        for y in s.d.values():
            try: y.do("end", 20); y.p.wait(30)
            except Exception: y.kill()
    def removal(s):
        """A fourth device takes the place of c, while ways are cut; c is open, locked or off meanwhile. What is saved after that may not come to c, not even sealed."""
        r = s.r; a, b, c = (s.d[w] for w in "abc"); how = r.choice(["open", "locked", "off"]); say("c is removed;", how); s.blobs = set(os.listdir(a.home / "blobs")) if (a.home / "blobs").is_dir() else set(); s.did["removed " + how] += 1; d = Dev("d", s.home / "d", s.tag); s.d["d"] = d; d.up()
        if how == "locked": c.must("lock", "wait\tlocked\t20")
        if how == "off": c.do("leave\tquit"); c.p.wait(40)
        b.must("lock", "wait\tlocked\t20"); s.stop = False; chaos = None if CALM else threading.Thread(target=s.chaos); chaos and chaos.start(); done = False
        for go in range(6):
            o, n = f"other{go}.png", f"new{go}.png"
            try:
                if not a.state()["open"]: fault(f"{s.tag}: a is not open for the removal: {a.state()} {a.do('tree')[1][:300]}"); break
                a.must("nav\tsettings", "press\tDevices and activity", "press\tAdd device", "press\tDevice. ", "wait\tshowqr\t9", "expect\tScan with your other device\t9", "rest\t1", f"savekey\t/x/{o}"); b.must(f"drop\t/x/{o}")
                a.must("expect\tNow scan with the new device\t40", "rest\t.5", f"savekey\t/x/{n}"); d.must(f"drop\t/x/{n}"); both(*(lambda y=y: y.must("wait\tunlocked\t60") for y in (a, b, d))); done = True; break
            except No as e:
                say("the removal did not go:", e, "|", a.do("tree")[1][:200]); s.did["removal again"] += 1
                for y in (a, b, d): s.home_(y); y.state()
                time.sleep(4)
                if not a.open: s.who = "ab"; s.unlock_ab(a, b)
                if b.open: b.do("lock"); b.state()
        if not done: s.stop = True; chaos and chaos.join(); fault(f"{s.tag}: the removal did not go in six tries"); return
        say("removed"); ids = lambda y, *f: {i for n in f for q in [y.home / "main" / n] if q.exists() and q.stat().st_size for m in [json.loads(q.read_bytes())] for i in list(m["records"]) + list(m["retired"])}
        before = ids(a, "main.log"); s.who = "abd"; new_files = []
        if how == "off" and r.random() < .5: c.up()
        for k in range(8):
            y = r.choice([a, b, d]); s.n += 1
            try:
                if r.random() < .7: l = Login(f"n{s.n}{y.w}.example", f"Test-{s.n}!{y.w}"); y.must("esc", "nav\tadd", f"type\t#0\t{l.host}", "type\t#1\tzed", f"type\t#2\t{l.word}", "press\tSave\t20"); s.logins.append(l); s.shown(y, l)
                else: f = File(s.x / f"f{s.n}{y.w}.bin"); f.write_bytes(os.urandom(40000)); y.must("esc", f"give\t{f}", "press\tSave\t20"); s.files.append([f, False, False]); y.must(f"isfile\t{f.name}\t60")
            except No as e: say("after the removal:", e)
            time.sleep(r.random() * 3)
        s.stop = True; chaos and chaos.join()
        if c.p.poll() is not None: c.up()
        time.sleep(15); end = time.time() + 120; bad = ["not looked"]
        while bad and time.time() < end:
            try: [(s.d[w].do("esc"), s.dump(s.d[w], "end")) for w in s.who]; bad = s.wrong({w: s.read(w, "end") for w in s.who})
            except No as e: bad = [str(e)]
            time.sleep(1)
        for x in bad[:8]: fault(f"{s.tag}: after the removal: {x}")
        for y in (a, b, d): y.must("lock", "wait\tlocked\t20")
        if os.environ.get("PLANT") == "1": shutil.copy(a.home / "main/main.log", c.home / "main/main.log")   # the judge has to see this
        time.sleep(3); fresh = ids(a, "main.log") - before; had = ids(c, "main.log", "inbox.log"); got = fresh & had; say("new records", len(fresh), "on c of them", len(got))
        if not fresh: fault(f"{s.tag}: the script: nothing new after the removal")
        if got: fault(f"{s.tag}: c was removed ({how}) and has {len(got)} of {len(fresh)} records made after that")
        mine = lambda y: set(os.listdir(y.home / "blobs")) if (y.home / "blobs").is_dir() else set(); x = (mine(a) - s.blobs) & mine(c)
        if x: fault(f"{s.tag}: c was removed ({how}) and has {len(x)} files added after that")
    def unlock_ab(s, a, b):
        pic = f"ab{s.n}{time.time():.0f}.png"
        for y in (a, b): s.home_(y)
        if b.state()["open"]: b.must("lock", "wait\tlocked\t20")
        try: a.must("press\tUnlock", "wait\tnamefalse\t5", f"type\tVault name\t{V}", "press\tUnlock", "wait\thosting\t20", "rest\t1.2", f"savekey\t/x/{pic}"); b.must(f"drop\t/x/{pic}"); both(lambda: a.must("wait\tunlocked\t45"), lambda: b.must("wait\tunlocked\t45"))
        except No as e: say("a and b did not open:", e)
        a.state(); b.state()
    def times(s):
        """When each thing that one device showed was shown by each other that was open, by what was cut meanwhile. From the apps' own words."""
        ev, opens, born = collections.defaultdict(list), collections.defaultdict(list), collections.defaultdict(list)
        for w in s.d:
            for f in sorted(new.glob(f"{s.tag}-{w}[0-9]*.log"), key=lambda f: int(re.search(r"(\d+)\.log", f.name).group(1))):
                t, op = 0, None
                for l in open(f, errors="replace"):
                    g = re.search(r"(?:@| )(\d{13})\s*$", l)
                    if g: t = int(g.group(1))
                    if g and op is None: op = 0; born[w].append(t)
                    if l.startswith("@@ "):
                        c = l.split()
                        if c[1] == "open" and len(c) == 3: op = t
                        elif c[1] == "shut" and len(c) == 3: op and opens[w].append((op, t)); op = 0
                        else: ev[w].append((t, c[1], c[2] if len(c) > 3 else ""))
                if op: opens[w].append((op, t))
        first = {}
        for w in ev:
            for t, k, v in ev[w]:
                if (k, v) not in first or t < first[k, v][0]: first[k, v] = (t, w)
        later = collections.defaultdict(list); [later[k].append(t) for (k, v), (t, w) in first.items()]; idx = {w: i for i, w in enumerate("abc")}
        def state(t, i, k): r = 0; [r := v for (x, j, q, v) in s.net if x <= t and (j, q) == (i, k)]; return r
        def whole(i, j, a, b, ks):
            """No cut of `ks` on either, and no loss, from a to b."""
            return all(not state(a, x, k) for x in (i, j) for k in ks) and not any(a < t <= b and x in (i, j) and q in ks and v for t, x, q, v in s.net)
        out = collections.defaultdict(list)
        for (k, v), (t, w) in sorted(first.items(), key=lambda x: x[1]):
            if k not in s.mine or w not in idx: continue
            for o in s.d:
                if o == w or o not in idx: continue
                inn = next(((a, b) for a, b in opens[o] if a <= t - 6000 and b > t), None); mine = next(((a, b) for a, b in opens[w] if a <= t and b > t), None)
                if not inn or not mine or not any(a <= t - 6000 for a, b in opens[w] if a <= t < b): continue
                came = next((x for x, k2, v2 in ev[o] if (k2, v2) == (k, v) and x >= t), None); end = min(inn[1], mine[1]); newer = [x for x in later[k] if x > t]
                if came is None or came > end:
                    if newer and min(newer) < end: continue
                    # A login that was deleted before it came goes without a word.
                    if k in s.goners: continue
                    came, there = end, False
                else: there = True
                i, j = idx[w], idx[o]; a, b = t - 6000, came; ad = any(x in (i, j) and q == "address" and a < tt <= b for tt, x, q, v2 in s.net); pair = {i: 4 + j, j: 4 + i}
                alls = [0, 1, 2, 3, 7, 8, 4, 5, 6]; rt, ri = (whole(i, j, a, b, [0, q, 7]) and not ad for q in (1, 2))
                kind = "all whole" if whole(i, j, a, b, alls) and not ad else "one relay whole throughout" if rt or ri else "no relay whole throughout"
                if not there and came - t < 8000: continue
                # From the moment on from which one relay was whole for both until it came.
                back = []
                for q in (1, 2):
                    if any(state(came, x, k2) for x in (i, j) for k2 in (0, q, 7)): continue
                    back.append(max([t] + [tt for tt, x, q2, v2 in s.net if t < tt <= came and x in (i, j) and q2 in (0, q, 7, "address")]))
                if back: d = (came - min(back)) / 1000; out["counted from a relay whole again"].append((d, there, k, w, o, t))
                out[kind].append(((came - t) / 1000, there, k, w, o, t))
        for kind, x in out.items(): ALL[kind] += x
        late = float(os.environ.get("LATEST", "8"))
        for kind, most in (("all whole", min(late, 5) if late <= 8 else late), ("one relay whole throughout", late), ("counted from a relay whole again", late)):
            for d, there, k, w, o, t in out.get(kind, []):
                if d > most: fault(f"{s.tag}: {k} of {w} {'came to' if there else 'had not come to'} {o} after {d:.1f} s, {kind}; at {t}")
    def dump(s, y, n): y.must(f"dump\t{new}/{s.tag}-{y.w}-{n}.tsv")
    def read(s, w, n):
        E, F, P, L = {}, [], [], 0
        for l in (new / f"{s.tag}-{w}-{n}.tsv").read_text().splitlines():
            c = l.split("\t")
            if c[0] == "E": E[c[1]] = dict(zip(("host", "user", "word", "notes", "label", "deleted", "retired", "at", "past"), c[2:]))
            elif c[0] == "F": F.append(tuple(c[2:]))
            elif c[0] == "L": L += 1
            else: P.append(tuple(c[1:]))
        return dict(E=E, F=sorted(F), P=sorted(P), L=L)
    def wrong(s, v):
        """What is not as the model has it, or not the same on two devices; none: all is well."""
        out = []; one = v[s.who[0]]
        for w in s.who[1:]:
            for i in set(one["E"]) | set(v[w]["E"]):
                if one["E"].get(i) != v[w]["E"].get(i): out.append(f"{s.who[0]} and {w} differ: {one['E'].get(i)} | {v[w]['E'].get(i)}")
            for k in "FP":
                if one[k] != v[w][k]: out.append(f"{s.who[0]} and {w} differ in {k}: {sorted(set(one[k]) ^ set(v[w][k]))[:4]}")
        want = {l.host: l for l in s.logins}; files = {f[0].name: f for f in s.files}
        for w in s.who:
            live = collections.defaultdict(list); [live[e["host"]].append(e) for i, e in v[w]["E"].items() if e["deleted"] == "false" and e["host"]]
            for h, l in want.items():
                g = live.get(h, [])
                if l.gone:
                    if g: out.append(f"{w}: {h} was deleted and is there")
                elif len(g) != 1: out.append(f"{w}: {h} is there {len(g)} times")
                elif g[0]["word"] != l.word: out.append(f"{w}: {h} has {g[0]['word']}, not {l.word}")
                elif not set(l.past) <= set(g[0]["past"].split()): out.append(f"{w}: {h}: of the passwords before, {sorted(set(l.past) - set(g[0]['past'].split()))} are not in its history")
            for i, e in s.base["E"].items():
                if v[w]["E"].get(i, {}).get("word") != e["word"]: out.append(f"{w}: {e['host']} from before is {v[w]['E'].get(i)}")
            known = set(want) | {e["host"] for e in s.base["E"].values()}
            for h in live:
                if h not in known: out.append(f"{w}: {h} is nobody's")
            got = collections.defaultdict(list); [got[f[0]].append(f) for f in v[w]["F"]]
            for n, f in files.items():
                g = got.get(n, [])
                if f[1]:
                    if g: out.append(f"{w}: {n} was deleted and is there")
                elif len(g) != 1: out.append(f"{w}: {n} is there {len(g)} times")
                elif g[0][3] != f.__getitem__(0).sha: out.append(f"{w}: {n} of {f[0].stat().st_size} bytes: {'not here yet' if g[0][3] == '-' else 'OTHER BYTES'}")
            if sorted(x[1:] for x in v[w]["P"]) != sorted(s.waiting): out.append(f"{w}: waits for the person: {[x[1:] for x in v[w]['P']][:4]}, and should: {s.waiting[:4]}")
            if v[w]["L"]: out.append(f"{w}: {v[w]['L']} files that nothing names")
        return out
    def end(s):
        for w in s.who:
            for _ in range(5):
                try:
                    if s.unlock(w): break
                except (Gone, Stuck) as e: fault(f"{s.tag}: at the end: {e}"); s.d[w].kill()
                time.sleep(3)
            else: fault(f"{s.tag}: {w} does not open at the end")
        for f in s.files: f[0] = File(f[0])
        from_ = time.time(); bad = ["not looked"]
        while time.time() - from_ < 180 and bad:
            try:
                for w in s.who:
                    if not s.d[w].state()["open"]: s.unlock(w)
                    s.d[w].do("esc")
                    s.dump(s.d[w], "end")
                bad = s.wrong({w: s.read(w, "end") for w in s.who})
            except No as e: bad = [str(e)]
            if bad: time.sleep(1)
        s.took = time.time() - from_
        s.ok = not bad
        for b in bad[:12]: fault(f"{s.tag}: 180 s after all ways were whole: {b}")
        # What is the same has to stay it.
        if not bad:
            time.sleep(6); [s.dump(s.d[w], "end") for w in s.who]; bad = s.wrong({w: s.read(w, "end") for w in s.who}); [fault(f"{s.tag}: and 6 s later: {b}") for b in bad[:6]]
class File(type(pathlib.Path())):
    @property
    def sha(s): return hashlib.sha256(s.read_bytes()).hexdigest()
def main(walk):
    global ns, env, keep
    try:
        ns, env = net(); keep = vault()
        for k in range(W): walk(k, keep).run()
    finally: stop()
    for k, x in ALL.items():
        d = sorted(y[0] for y in x); q = lambda p: d[min(len(d) - 1, int(len(d) * p))]; print(f"shown on the others, {k}: {len(d)}, s: median {q(.5):.2f}, 9 of 10 {q(.9):.2f}, 99 of 100 {q(.99):.2f}, worst {d[-1]:.2f}; not come {sum(not y[1] for y in x)}")
    print("wire:", (new / "wire.log").read_text().splitlines()[-1]); print(f"{len(faults)} faults"); sys.exit(bool(faults))
if __name__ == "__main__": main(Walk)
