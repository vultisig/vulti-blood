"""sync.py VULTI_UI TOOLS NEW_FOLDER WAY LOGINS PART [N]: how fast two real apps sync, from the press on one to the login on the other, over a crossing of its own on this machine.
TOOLS: a folder with tailcat-peer, iroh-relay (../iroh/README.md) and wire (cc -O2 wire.c). Needs root. Nothing leaves the machine: three network namespaces (two devices, the relays) and
between them `wire`, which keeps each packet back. CROSSING=100: ms there and back between the two, by the relay and direct alike. VAULTS=FOLDER keeps the made vaults for the next run.
WAY: tr tailcat by its relay, t tailcat with direct ways, i iroh. PART: change (save, change, delete), many (20 in a row, both at once), open (BEHIND=1,100,1000; LATE=8: the name typed, and Open pressed so many seconds later), file (KB=1000,...), make (the vault alone), first (a new device reads the code of one with all the logins), code (a code asked for by the locked one: to shown, and
from Share to there), beside (a login saved while a file goes). BESIDE=KB: with a file of that size begun half a second before, in `code` too.
Both apps wait as the window waits (blood/ui_app/paced.blood). Not in it: the display's own beat and the graphics card. One clock for both. Test vaults alone, made here.
Each line: what, how many of how many came, ms median and worst, all of them."""
import ctypes, json, os, pathlib, shutil, signal, statistics, subprocess, sys, time
HERE = pathlib.Path(__file__).resolve().parent; V = "blood test one"; HOSTS = [f"{n}.relay.n0.iroh.link" for n in ("use1-1", "usw1-1", "euc1-1", "aps1-1")]
now = lambda: int(time.time() * 1000)
if os.environ.get("INSIDE") != "1":
    os.environ["INSIDE"] = "1"; os.execvp("unshare", ["unshare", "-m", "--propagation", "private", sys.executable, "-I", *sys.argv])
ui, tools, new, way, logins, part = os.path.abspath(sys.argv[1]), pathlib.Path(sys.argv[2]).absolute(), pathlib.Path(sys.argv[3]).absolute(), sys.argv[4], int(sys.argv[5]), sys.argv[6]
LONG = int(os.environ.get("LONG", "25")); N = int(sys.argv[7]) if len(sys.argv) > 7 and sys.argv[7].isdigit() else 10; KB = [int(x) for x in os.environ.get("KB", "1000,10000,16000").split(",")]; cross = float(os.environ.get("CROSSING", "100")); new.mkdir(parents=True)
libc = ctypes.CDLL(None, use_errno=True); kids = []
def sh(*a, **k): return subprocess.run(a, check=True, capture_output=True, text=True, **k).stdout
def inside(p, c): return ["nsenter", "-t", str(p.pid), "-n", *c]
def start(c, **k): p = subprocess.Popen(c, start_new_session=True, **k); kids.append(p); return p
def stop():
    for p in reversed(kids):
        if p.poll() is None:
            try: os.killpg(p.pid, signal.SIGTERM)
            except ProcessLookupError: pass
    for p in kids:
        try: p.wait(3)
        except subprocess.TimeoutExpired: os.killpg(p.pid, signal.SIGKILL); p.wait()
def net():
    """The places, the wire, tailcat's relay and iroh's four; what the apps' environment gets."""
    ns = [start(["unshare", "-n", "sleep", "100000"]) for _ in "abr"]; time.sleep(.3)
    log = open(new / "wire.log", "w"); w = start([str(tools / "wire"), str(int(cross * 500)), str(int(cross * 250)), *(f"/proc/{p.pid}/ns/net" for p in ns)], stdout=log)
    while "up" not in (new / "wire.log").read_text(): time.sleep(.05); assert w.poll() is None, "the wire"
    global wire; wire = w
    for p in ns: sh(*inside(p, ["ip", "link", "set", "lo", "up"]))
    for i in range(4): sh(*inside(ns[2], ["ip", "addr", "add", f"198.51.100.{131 + i}/32", "dev", "wire0"]))
    k = new / "net"; k.mkdir()
    peer = start(inside(ns[2], [str(tools / "tailcat-peer"), "serve", "-file", str(k / "real.json")]), stdin=subprocess.PIPE, stdout=open(k / "peer.log", "w"), stderr=subprocess.STDOUT, env={**os.environ, "VN_RELAY_IP": "198.51.100.130", "VN_RELAY_PORT": "9443"})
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
    # One relay is up: of four just as far away a device would take another home at each start, and two that both moved while apart do not meet (reports/net/ways.md).
    for i, h in list(enumerate(HOSTS))[:1]:
        (k / f"relay{i}.toml").write_text(f'enable_relay = true\nhttp_bind_addr = "198.51.100.{131 + i}:80"\nenable_metrics = false\nenable_quic_addr_discovery = false\nrelay_urls = ["https://{h}./"]\n[tls]\nhttps_bind_addr = "198.51.100.{131 + i}:443"\nhostname = "relay"\ncert_mode = "Manual"\nmanual_cert_path = "{k}/cert.pem"\nmanual_key_path = "{k}/key.pem"\nprod_tls = false\n')
        start(inside(ns[2], [str(tools / "iroh-relay"), "--config-path", str(k / f"relay{i}.toml")]), stdout=open(k / f"relay{i}.log", "w"), stderr=subprocess.STDOUT)
    time.sleep(.6); assert all(p.poll() is None for p in kids), "a relay did not start"
    env = {x: y for x, y in os.environ.items() if x.lower() not in ("ssl_cert_file", "ssl_cert_dir", "https_proxy", "http_proxy", "all_proxy", "no_proxy")}
    return ns, {**env, "VULTI_AREA": str(k / "area.json"), "VULTI_ROOTS": str(k / "root.pem"), "VULTI_THREADS": "1", "VULTI_STAMPS": "1", "VULTI_WINDOW": "1"}
def walk(ns, env, w, home, name, script, mode=way, **more):
    (new / f"{name}.txt").write_text(script)
    return start(inside(ns["ab".index(w)], [ui, "walk", str(home), str(new / f"{name}.txt")]), stdout=open(new / f"{name}.log", "wb"), stderr=subprocess.STDOUT,
                 env={**env, **({"VULTI_NET": mode} if mode else {}), "VULTI_NAME": f"Mac {w.upper()}", "VULTI_XFER": str(more.get("x", home / "kit")), "VULTI_LINK": str(new / "link")})
def rows(name): return [(l.startswith("ok"), l.split()[1] if len(l.split()) > 1 else "", int(l.rsplit("@", 1)[1]), l) for l in (new / f"{name}.log").read_text(errors="replace").splitlines() if l[:5] in ("ok   ", "FAIL ") and "  @" in l]
def vaults(ns, env):
    """Two devices of one vault with `logins` logins, made over this very network, by both libraries, so that each knows where the other is. Kept in VAULTS, if that is said."""
    keep = pathlib.Path(os.environ["VAULTS"]).absolute() / str(logins) if "VAULTS" in os.environ else new / "vault"
    if (keep / "done").exists():
        for w in "ab": shutil.copytree(keep / w, new / w)
        (new / "link").mkdir(exist_ok=True); return new / "a", new / "b"
    v = keep; x = v / "x"; x.mkdir(parents=True); (new / "link").mkdir(); a, b = v / "a", v / "b"
    A = f"wait\tlocked\t8\npress\tAdd vault\npress\tThis computer, a phone\npress\tContinue\ntype\tVault name\t{V}\ntype\tVault name again\t{V}\npress\tCreate vault\nwait\tshowqr\t15\nrest\t0.3\nsavekey\t/x/pic.png\nwait\temergencyformtrue\t60\nshown\tMake an emergency key\t5\npress\tMake key\nwait\tpicturemadeon,emergencypicture\t9\nshown\tMade on Mac B\t100\nshown\tCheck key\t20\nsavekey\t/x/picture.png\npress\tCheck key\ndrop\t/x/picture.png\nwait\tfinished\t30\nshown\tYour vault is ready\t5\npress\tDone\nwait\tunlocked\t5\nrest\t1\nbenchlogins\t{logins}\ncount\t{logins}\t60\nrest\t{8 + logins // 300}\nlock\nwait\tlocked\t9\nrest\t1\nend\n"
    B = f"wait\tlocked\t8\nwaitfile\t/x/pic.png\t30\ndrop\t/x/pic.png\nwait\temergencyformtrue\t60\npress\tMake key\nwait\temergencypicture\t9\npress\tCoast picture 2\nshown\tWaiting for every device to get this picture\t100\nshown\tCheck key\t60\nshown\tChecked on Mac A\t60\npress\tDone\nwait\tunlocked\t5\ncount\t{logins}\t120\nrest\t5\nlock\nwait\tlocked\t9\nrest\t1\nend\n"
    ps = [walk(ns, env, "a", a, "make-a", A, "ti", x=x), walk(ns, env, "b", b, "make-b", B, "ti", x=x)]
    for p, n in zip(ps, ("make-a", "make-b")):
        p.wait(280); bad = [r[3] for r in rows(n) if not r[0]]
        if bad or p.returncode: raise SystemExit(f"sync: the vault was not made: {n}, exit {p.returncode}: {bad[:3]}")
    # One was there first: the first sync, from the vault being ready on both to all of it on the second.
    ra, rb = rows("make-a"), rows("make-b"); t = next(r[2] for r, q in zip(ra[1:], ra) if r[1] == "benchlogins"); print(f"     made: {logins} logins on one, all on the other {next(r[2] for r in rb if r[1] == 'count') - t} ms after they were saved there", flush=True)
    for h in (a, b): (h / "kit").mkdir(exist_ok=True); shutil.copy(x / "picture.png", h / "kit")
    (v / "done").write_text(""); return vaults(ns, env) if "VAULTS" in os.environ else (a, b)
OPEN = f"wait\tlocked\t8\ndrop\t/x/picture.png\nwait\temergencyopen\t20\ntype\tVault name\t{V}\n" + (f"rest\t{LATE}\n" if (LATE := os.environ.get("LATE", "")) else "") + "press\tOpen\nwait\tunlocked\t30\n"
def say(what, v, n):
    g = sorted(x for x in v if x is not None); print(f"{what}\t{len(g)} of {n}\tmedian {statistics.median(g) if g else '-'}\tworst {g[-1] if g else '-'}\t{v}", flush=True)
def pair(ns, env, homes, lines, name):
    t = {}; ps = [walk(ns, env, w, h, f"{name}-{w}", OPEN + "\n".join(lines[w]) + "\nend\n") for w, h in zip("ab", homes)]
    for p, w in zip(ps, "ab"): p.wait(1500); t[w] = rows(f"{name}-{w}")
    return t
class Table:
    """Two scripts that keep one timetable: `press` at a time, `sees` from before it."""
    def __init__(self, t0): self.t0 = t0; self.l = {"a": [], "b": []}; self.want = []; self.press = {}
    def at(self, w, s): self.l[w].append(f"at\t{self.t0 + int(s * 1000)}")
    def add(self, w, *x): self.l[w] += x
    def began(self, w, what): self.press.setdefault(what, []).append((w, len(self.l[w]) - 1))
    def look(self, w, line, what, s): self.l[w].append(line); self.want.append((w, len(self.l[w]) - 1, what, self.t0 + int(s * 1000)))
    def result(self, r, n):
        out = {}; skip = OPEN.count("\n"); seen = {}
        # From the press itself, which may have waited for its button.
        def start(what, t):
            k = what.split(" (")[0]; i = seen.setdefault(what, 0); seen[what] += 1
            if k not in self.press: return t
            w, at = self.press[k][i]; x = r[w][skip + at] if len(r[w]) > skip + at else None
            return int(x[3].split("from=")[1].split()[0]) if x and x[0] else None
        for w, i, what, t in self.want: x = r[w][skip + i] if len(r[w]) > skip + i else None; t = start(what, t); out.setdefault(what, []).append(x[2] - t if x and x[0] and t else None)
        for k, v in out.items(): say(f"{way} {logins} {k}", v, len(v))
        bad = [x[3] for w in "ab" for x in r[w] if not x[0]]
        if bad: print("     wrong:", len(bad), bad[:3])
def form(host, word): return ["nav\tadd", f"type\t#0\t{host}", "type\t#1\tzed", f"type\t#2\t{word}"]
try:
    ns, env = net(); a, b = vaults(ns, env); base = 6 + logins / 1000 * 1.5; slow = 1 + logins / 5000
    if part == "change":
        T = Table(now() + int(base * 1000)); s = 0
        for i in range(N):
            w, o = ("ab", "ba")[i % 2]; h = f"s{i}.example"
            for what, lines, look in (("save", form(h, f"Test-{i}!one"), f"seen\t{h}\tTest-{i}!one\t9"), ("change", [f"open\t{h}", "press\tEdit", f"type\t#2\tTest-{i}!two"], f"seen\t{h}\tTest-{i}!two\t9"), ("delete", [f"open\t{h}", "press\tDelete"], f"gone\t{h}\t9")):
                T.at(w, s); T.add(w, *lines); s += .55 * slow; T.at(w, s); T.add(w, "press\tDelete\t2" if what == "delete" else "press\tSave\t2"); T.began(w, what); T.at(o, s - .2 * slow); T.look(o, look, what, s); T.look(w, look, what + " (here)", s); s += 1.05 * slow
        for w in "ab": T.at(w, s + 1)
        T.result(pair(ns, env, (a, b), T.l, "change"), N)
    elif part == "many":
        T = Table(now() + int(base * 1000)); s = 0; k = max(1, N // 5)
        for r in range(k):
            T.at("a", s); T.add("a", *form(f"m{r}x0.example", "Test-many!1"))
            for i in range(20):
                if i: T.add("a", *form(f"m{r}x{i}.example", "Test-many!1"))
                # Saved before the next is typed: the form stays while another save is on its way, and what is typed over it is lost.
                T.add("a", "press\tSave\t5")
                if not i: T.began("a", "20 in a row, from the first Save to the last there")
                T.add("a", f"seen\tm{r}x{i}.example\tTest-many!1\t5")
            T.at("b", s - .3); T.look("b", f"count\t{logins + 20 * (r + 1)}\t40", "20 in a row, from the first Save to the last there", s); s += 14 * slow
        for r in range(N):
            for w in "ab": T.at(w, s); T.add(w, *form(f"{w}{r}both.example", f"Test-both!{w}")); T.at(w, s + 2 * slow); T.add(w, "press\tSave\t5")
            s += 2 * slow
            for w, o in ("ab", "ba"): T.look(w, f"seen\t{o}{r}both.example\tTest-both!{o}\t9", "both at once, the other's here", s); T.add(w, f"seen\t{w}{r}both.example\tTest-both!{w}\t9")
            s += 2.5 * slow
        for w in "ab": T.at(w, s + 1)
        T.result(pair(ns, env, (a, b), T.l, "many"), N)
    elif part == "open":
        for more in [int(x) for x in os.environ.get("BEHIND", "1,100,1000").split(",")]:
            got, front = [], []
            for i in range(N):
                d = new / f"o{more}-{i}"; d.mkdir(); [shutil.copytree(h, d / h.name) for h in (a, b)]; n = logins + more
                pa = walk(ns, env, "a", d / "a", f"o{more}-{i}-a", OPEN + f"addmany\t{more}\tnew\ncount\t{n}\t20\nrest\t{LONG + 65}\nend\n"); z = time.time() + 60
                while not any(r[1] == "count" for r in rows(f"o{more}-{i}-a")) and time.time() < z: time.sleep(.1)
                time.sleep(1 + n / 2500)
                pb = walk(ns, env, "b", d / "b", f"o{more}-{i}-b", OPEN + f"count\t{n}\t{LONG}\nend\n"); pb.wait(LONG + 35); os.killpg(pa.pid, signal.SIGTERM); pa.wait(); r = rows(f"o{more}-{i}-b")
                k = [x[1] for x in r].index("count"); u, z = r[k - 1], r[k]; got.append(z[2] - u[2] if z and z[0] else None); shutil.rmtree(d)
            say(f"{way} {logins} opened, {more} behind: list there to in step", got, N)
    elif part == "edit":
        # Both open and at rest; then A changes BEHIND logins that both have, in one. OTHER=another app for A. Bytes at the wire are those of `bytes`.
        for more in [int(x) for x in os.environ.get("BEHIND", "500").split(",")]:
            got = []
            for i in range(N):
                d = new / f"e{more}-{i}"; d.mkdir(); [shutil.copytree(h, d / h.name) for h in (a, b)]; mine = ui; ui = os.environ.get("OTHER", ui)
                pa = walk(ns, env, "a", d / "a", f"e{more}-{i}-a", OPEN + f"rest\t20\nchangemany\t{more}\tMany-1!changed\nrest\t{LONG + 30}\nend\n"); ui = mine
                pb = walk(ns, env, "b", d / "b", f"e{more}-{i}-b", OPEN + f"changed\t{more}\t{LONG + 20}\nrest\t5\nend\n"); pb.wait(LONG + 90); os.killpg(pa.pid, signal.SIGTERM); pa.wait()
                f = [r[2] for r in rows(f"e{more}-{i}-a") if r[1] == "changemany"]; z = [r for r in rows(f"e{more}-{i}-b") if r[1] == "changed"]
                got.append(z[0][2] - f[0] if f and z and z[0][0] else None); print("     ", z[0][3] if z else "nothing"); shutil.rmtree(d)
            say(f"{way} {logins} open on both, {more} changed in one: change to all of it there", got, N)
    elif part in ("code", "beside"):
        T = Table(now() + int(base * 1000)); s = 0; beside = int(os.environ.get("BESIDE", "0")); M = "ada@mail.example · 2FA"
        def file(i, s):
            if beside: f = new / f"b{i}.bin"; f.write_bytes(os.urandom(min(beside * 1000, 1 << 24))); T.at("a", s - .9); T.add("a", f"give\t{f}", "press\tSave\t3")
        said = f", beside a file of {beside} KB" if beside else ""
        if part == "beside":
            for i in range(N): file(i, s + 1); T.at("a", s + .9); T.add("a", *form(f"n{i}.example", f"Test-{i}!n")); T.at("a", s + 1.2); T.add("a", "press\tSave\t2"); T.began("a", "a login" + said); T.at("b", s + .5); T.look("b", f"seen\tn{i}.example\tTest-{i}!n\t15", "a login" + said, s); s += float(os.environ.get("EACH", "6"))
        else:
            for w in "ab":
                k = new / w / "kit"
                for n, j in (("code", {"type": "add-code", "host": "www.amber.example", "username": "ada@mail.example", "text": "otpauth://totp/amber.example:ada?secret=JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP&issuer=amber.example"}), ("query", {"type": "query", "host": "www.amber.example"}), ("used", {"type": "used", "host": "www.amber.example", "username": "ada@mail.example"})): (k / f"{n}.json").write_text(json.dumps(j))
            T.at("a", s); T.add("a", *form("www.amber.example", "Test-1!amber"), "type\t#1\tada@mail.example", "press\tSave\t2", "rest\t1", "browser\t/x/code.json"); T.at("b", s + 5); T.add("b", "lock", "wait\tlocked\t5"); s += 9
            for i in range(N):
                file(i, s); T.at("b", s); T.add("b", "browser\t/x/query.json", "browser\t/x/used.json"); T.at("a", s - .05) if beside else T.at("a", s - .3); T.look("a", f"shown\t{M}\t9", "a code: asked to shown" + said, s)
                T.add("a", "press\tShare\t3"); T.began("a", "a code: Share to there" + said); T.look("b", "coded\t9", "a code: Share to there" + said, s); T.add("a", "press\tDone\t12"); s += float(os.environ.get("EACH", "9.5"))
        for w in "ab": T.at(w, s + 1)
        T.result(pair(ns, env, (a, b), T.l, part), N)
    elif part == "ask":
        # A locked device asks for a code, as a person does; the other is open at its list and at rest. REST=5: seconds. FROM=lock: it was open before and was locked, AFTER=2,5: so many seconds after the unlock, in turn; else it began locked.
        after = [float(x) for x in os.environ.get("AFTER", "2").split(",")]
        door = os.environ.get("BY", "") == "browser"; away = float(os.environ.get("AWAY", "0")); back = []; rest = float(os.environ.get("REST", "5")); lock = os.environ.get("FROM", "") == "lock"; M = "ada@mail.example · 2FA"; got, there = [], []
        k = a / "kit" / "code.json"; k.write_text(json.dumps({"type": "add-code", "host": "www.amber.example", "username": "ada@mail.example", "text": "otpauth://totp/amber.example:ada?secret=JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP&issuer=amber.example"}))
        for h in (a, b):
            for n, j in (("query", {"type": "query", "host": "www.amber.example"}), ("used", {"type": "used", "host": "www.amber.example", "username": "ada@mail.example"})): (h / "kit" / f"{n}.json").write_text(json.dumps(j))
        pa = walk(ns, env, "a", a, "set-a", OPEN + "\n".join(form("www.amber.example", "Test-1!amber") + ["type\t#1\tada@mail.example", "press\tSave\t2", "rest\t1", "browser\t/x/code.json", "rest\t8", "lock", "wait\tlocked\t9", "rest\t1", "end"]) + "\n")
        pb = walk(ns, env, "b", b, "set-b", OPEN + "seen\twww.amber.example\tTest-1!amber\t15\nrest\t6\nlock\nwait\tlocked\t9\nrest\t1\nend\n"); pa.wait(90); pb.wait(90)
        for i in range(N):
            d = new / f"k{i}"; d.mkdir(); [shutil.copytree(h, d / h.name) for h in (a, b)]
            pa = walk(ns, env, "a", d / "a", f"k{i}-a", OPEN + f"shown\t{M}\t{rest + 75 + away + max(after)}\npress\tShare\t3\nrest\t20\nend\n")
            pb = walk(ns, env, "b", d / "b", f"k{i}-b", (OPEN + f"rest\t{after[i % len(after)]}\nlock\n" if lock else "") + f"wait\tlocked\t8\nrest\t{rest + (0 if lock else 3)}\n" + ("browser\t/x/query.json\nbrowser\t/x/used.json\n" if door else "type\tSite, App or File\twww.amber.example\npress\tGet\t3\n") + ("coded\t75\n" if door else "") + f"rest\t{75 + away}\nend\n")
            stopped = woke = 0; born = time.time(); z = time.time() + rest + 80 + away + max(after)
            while time.time() < z:
                r = rows(f"k{i}-a"); q = rows(f"k{i}-b")
                if any(x[1] == "shown" for x in r) or pb.poll() is not None: break
                time.sleep(.2)
                if away and not stopped and time.time() > born + rest: os.killpg(pa.pid, signal.SIGSTOP); stopped = time.time(); dead = subprocess.run(inside(ns[0], ["ss", "-K", "-tuna"]), capture_output=True, text=True) if os.environ.get("DEAD") else None
                if away and stopped and time.time() > stopped + 3 + away and not woke: woke = now(); dead and subprocess.run(inside(ns[0], ["ss", "-K", "-tuna"]), capture_output=True); os.killpg(pa.pid, signal.SIGCONT)
            time.sleep(3 if door else 1); q = rows(f"k{i}-b"); r = rows(f"k{i}-a"); p = [x for x in q if x[1] == "browser"][-1:] if door else [x for x in q if x[1] == "press"]; c = [x for x in r if x[1] == "shown" and x[0]]
            if not (p and p[-1][0]): print("     the script:", [x[3] for x in q][-4:], flush=True)
            got.append(c[0][2] - int(p[-1][3].split("from=")[1].split()[0]) if c and p and p[-1][0] and "from=" in p[-1][3] else c[0][2] - p[-1][2] if door and c and p else None)
            if woke and c: print(f"     after it woke: {c[0][2] - woke}", flush=True)
            if door:
                t = [x for x in q if x[1] == "coded" and x[0]]; u = [x for x in r if x[1] == "press" and "from=" in x[3]]; back.append(t[0][2] - int(u[-1][3].split("from=")[1].split()[0]) if t and u else None)
            for x in (pa, pb):
                if x.poll() is None: os.killpg(x.pid, signal.SIGTERM); x.wait()
            shutil.rmtree(d); print(f"     {i}{f', locked {after[i % len(after)]:g} s after the unlock' if lock else ''}: {got[-1]}", flush=True)
        say(f"{way} a locked device asks, {'locked just before' if lock else 'begun locked'}, at rest for {rest:g} s{', by the browser' if door else ''}{f', the other away for {away:g} s more' if away else ''}: to the card on the other", got, N)
        if door: say(f"{way} Share to the code at the browser", back, N)
    elif part == "cut":
        # Everything away for CUT=30,36,45 s, at once for all ways, after both were at rest; a save, or a locked device's ask for a code, 3 s before it is back (WHAT=save or ask: that alone). From its being back to the other device.
        for what in os.environ.get("WHAT", "save,ask").split(","):
            M = "ada@mail.example · 2FA"
            if what == "ask":
                (a / "kit" / "code.json").write_text(json.dumps({"type": "add-code", "host": "www.amber.example", "username": "ada@mail.example", "text": "otpauth://totp/amber.example:ada?secret=JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP&issuer=amber.example"}))
                pa = walk(ns, env, "a", a, "set-a", OPEN + "\n".join(form("www.amber.example", "Test-1!amber") + ["type\t#1\tada@mail.example", "press\tSave\t2", "rest\t1", "browser\t/x/code.json", "rest\t8", "lock", "wait\tlocked\t9", "rest\t1", "end"]) + "\n")
                pb = walk(ns, env, "b", b, "set-b", OPEN + "seen\twww.amber.example\tTest-1!amber\t15\nrest\t6\nlock\nwait\tlocked\t9\nrest\t1\nend\n"); pa.wait(90); pb.wait(90)
            for cut in [float(x) for x in os.environ.get("CUT", "30,36,45").split(",")]:
                got = []
                for i in range(N):
                    d = new / f"{what}{cut:g}-{i}"; d.mkdir(); [shutil.copytree(h, d / h.name) for h in (a, b)]; n = f"{what}{cut:g}-{i}"
                    t0 = now() + 7000; gone = t0 + int(float(os.environ.get("REST", "12")) * 1000); back = gone + int(cut * 1000); press = back - 3000
                    if what == "save":
                        pa = walk(ns, env, "a", d / "a", n + "-a", OPEN + "\n".join([f"at\t{press - 1000}", *form("cut.example", "Test-1!cut"), f"at\t{press}", "press\tSave\t2", "rest\t80", "end"]) + "\n"); pb = walk(ns, env, "b", d / "b", n + "-b", OPEN + f"seen\tcut.example\tTest-1!cut\t{cut + 100}\nend\n"); w, k = "b", "seen"
                    else:
                        pa = walk(ns, env, "a", d / "a", n + "-a", OPEN + f"shown\t{M}\t{cut + 100}\nend\n"); pb = walk(ns, env, "b", d / "b", n + "-b", f"wait\tlocked\t8\nat\t{press}\ntype\tSite, App or File\twww.amber.example\npress\tGet\t3\nrest\t80\nend\n"); w, k = "a", "shown"
                    time.sleep(max(0, gone - now()) / 1000); wire.send_signal(signal.SIGUSR1); time.sleep(max(0, back - now()) / 1000); wire.send_signal(signal.SIGUSR1); up = now(); z = time.time() + 75; x = []
                    while time.time() < z and not x: time.sleep(.1); x = [r for r in rows(f"{n}-{w}") if r[1] == k]
                    got.append(x[0][2] - up if x and x[0][0] else None)
                    for p in (pa, pb):
                        if p.poll() is None: os.killpg(p.pid, signal.SIGTERM)
                        p.wait()
                    bad = [r[3] for u in "ab" for r in rows(f"{n}-{u}") if not r[0]]
                    if bad: print("     wrong:", bad[:3], flush=True)
                    shutil.rmtree(d)
                say(f"{way} {logins} all away for {cut:g} s, a {what} meanwhile: from its being back to there", got, N)
    elif part == "idle":
        # What a new session with nothing new costs: each pair once to be in step, then again with nothing changed: all that goes through each device's wire, and with a TRACE build its messages.
        def through(k): return [int(x) for x in (lambda f: (f[1], f[9]))(next(l for l in sh(*inside(ns[k], ["cat", "/proc/net/dev"])).splitlines() if "wire0" in l).replace(":", " ").split())]
        # CUT=1: the same after everything was away for a minute: one session more, and nobody has touched anything.
        cut = os.environ.get("CUT", "") == "1"
        for states in ("locked locked", "open locked", "open open"):
            for turn in range(N + 1):
                ps = []; was = [through(k) for k in (0, 1)]
                for w, h, st in zip("ab", (a, b), states.split()): ps.append(walk(ns, env, w, h, f"{states.replace(' ', '-')}{turn}-{w}", (OPEN if st == "open" else "wait\tlocked\t8\n") + f"rest\t{40 + (100 if cut else 0)}\nend\n"))
                if cut: time.sleep(45); wire.send_signal(signal.SIGUSR1); time.sleep(60); was = [through(k) for k in (0, 1)]; print("     back at", now(), flush=True); wire.send_signal(signal.SIGUSR1)
                for p in ps: p.wait(200)
                time.sleep(1); got = [[y - x for x, y in zip(was[k], through(k))] for k in (0, 1)]
                print(f"{way} {logins} {states}, {'first' if not turn else 'again, nothing new'}: bytes in/out a {got[0]} b {got[1]}", flush=True)
    elif part == "member":
        # B is another person's device, new, and gets one login of A's. Then A changes it N times: from Save to the package being on B.
        x = new / "x"; x.mkdir(); shutil.copy(a / "kit" / "picture.png", x); m = new / "m"; m.mkdir(); word = lambda i: f"Cedar-{i}!word"; gap = float(os.environ.get("EACH", "6"))
        own = OPEN + "\n".join(["nav\tadd", "type\t#0\tcedar.example", "type\t#1\tada", f"type\t#2\t{word(0)}", "press\tSave\t5", f"seen\tcedar.example\t{word(0)}\t9", "openentry\tcedar.example", "press\tShared", "rest\t0.3", "nav\tback", "nav\tsettings", "rest\t0.5", "press\tSharing, Off", "press\tShow share code", "rest\t2", "savekey\t/x/share.png", "wait\tshareask\t60", "press\tShare", "wait\tfinished,failed\t60", "press\tDone", "nav\tback"]) + "\n"
        got_ = "wait\tlocked\t8\nwaitfile\t/x/share.png\t60\nrest\t0.3\ndrop\t/x/share.png\nwait\tfinished,failed\t60\npress\tDone\n"; t0 = now() + int((38 + logins / 500) * 1000)
        for i in range(1, N + 1):
            t = t0 + int(i * gap * 1000); own += f"at\t{t - 900}\nnav\tback\nopen\tcedar.example\npress\tEdit\ntype\t#2\t{word(i)}\nat\t{t}\npress\tSave\t5\nseen\tcedar.example\t{word(i)}\t4\n"; got_ += f"at\t{t - 300}\ngiven\t\t{gap - 1}\n"
        pa = walk(ns, env, "a", a, "mem-a", own + "rest\t4\nend\n", x=x); pm = walk(ns, env, "b", m, "mem-m", got_ + "end\n", x=x); pa.wait(900); pm.wait(900)
        pr = [int(r[3].split("from=")[1].split()[0]) for r in rows("mem-a") if r[1] == "press" and "from=" in r[3]][-N:]; here = [r for r in rows("mem-a") if r[1] == "seen"][-N:]; g = [r for r in rows("mem-m") if r[1] == "given"]
        say(f"{way} {logins} a member: a change to the package there", [q[2] - p if q[0] else None for p, q in zip(pr, g)], N); say(f"{way} {logins} the change in the owner's own list", [q[2] - p if q[0] else None for p, q in zip(pr, here)], N)
        bad = [r[3] for n in ("mem-a", "mem-m") for r in rows(n) if not r[0]]
        if bad: print("     wrong:", len(bad), bad[:4])
    elif part == "first":
        got = []; x = new / "x"; x.mkdir(); shutil.copy(a / "kit" / "picture.png", x)
        for i in range(N):
            d = new / f"n{i}"; d.mkdir(); shutil.copytree(a, d / "a"); q = x / f"p{i}.png"
            pa = walk(ns, env, "a", d / "a", f"n{i}-a", OPEN + f"nav\tsettings\nrest\t1\npress\t{V}\nrest\t1\npress\tAdd device\nwait\tshowqr\t20\nrest\t1\nsavekey\t/x/p{i}.png\nwait\temergencyformtrue,emergencypicture,unlocked,failed\t100\nstate\nrest\t5\nend\n", x=x)
            pc = walk(ns, env, "b", d / "c", f"n{i}-c", f"wait\tlocked\t8\npress\tScan\nwaitfile\t/x/p{i}.png\t60\ndrop\t/x/p{i}.png\ncount\t{logins}\t90\nstate\nend\n", x=x)
            pc.wait(150); os.killpg(pa.pid, signal.SIGTERM); pa.wait(); r = rows(f"n{i}-c"); k = [y[1] for y in r]
            got.append(r[k.index("count")][2] - r[k.index("drop")][2] if "count" in k and r[k.index("count")][0] else None)
            if not got[-1]: print("     wrong:", [y[3] for y in r][-3:], [y[3] for y in rows(f"n{i}-a")][-3:])
        say(f"{way} {logins} a new device: its code read to all of it there", got, N)
    elif part == "file":
        for kb in KB:
            T = Table(now() + int(base * 1000)); s = 0; n = kb * 1000 if kb * 1000 <= 1 << 24 else 1 << 24; est = float(os.environ.get("EACH", 2.5 + n / 1.5e6))
            for i in range(N):
                w, o = ("ab", "ba")[i % 2]; f = new / f"f{kb}-{i}.bin"; f.write_bytes(os.urandom(n)); T.at(w, s); T.add(w, f"give\t{f}", "press\tSave\t3"); T.began(w, f"file of {n} bytes: added here to open there"); T.at(o, s - .3); T.look(o, f"whole\t{f.name}\t{n}\t{est * 2}", f"file of {n} bytes: added here to open there", s); s += est
            for w in "ab": T.at(w, s + 1)
            T.result(pair(ns, env, (a, b), T.l, f"file{kb}"), N)
finally:
    stop()
print("wire:", (new / "wire.log").read_text().splitlines()[-1])
