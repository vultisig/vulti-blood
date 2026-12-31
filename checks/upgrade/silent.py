"""silent.py <vulti-ui> <work folder> <new folder> <first> <second> [rounds] [away SECONDS]: how long two unlocked devices of one vault need to find each other again
after every connection between them went silent. <first>, <second>: `app` (the Blood app) or a released version. Runs as move.py does, under live.sh ... with, as root.
The way is tailcat with a relay of this machine; there is no local network between them. Silent: this network's own firewall drops every connection there is at that
moment (TCP, the relay's too, and all of UDP); nothing is closed, nobody is told, and new connections go through. `away`: everything is dropped, for so many seconds.
Each round, at another moment: both are linked; silence; 4 s later each side saves a login; counted, from the silence on, until each is on the other side."""
import atexit, json, os, pathlib, random, subprocess, sys, threading, time
import segno

here = pathlib.Path(__file__).resolve().parent
app, work, at = (pathlib.Path(a).resolve() for a in sys.argv[1:4])
kinds, rounds = sys.argv[4:6], int(sys.argv[6]) if len(sys.argv) > 6 else 3
away = float(sys.argv[8]) if len(sys.argv) > 8 else 0
LONG, NAME = 400, "silent vault"
wait = [random.Random(k).randrange(0, 20) for k in range(rounds)]
real = json.load(open("real.json"))
links = [l.split(":")[0].strip() for l in open("/proc/net/dev") if ":" in l]
if links != ["lo"]:
    raise SystemExit(f"not in a network of its own (live.sh): {links}; this program drops connections")
at.mkdir(parents=True)
(at / "region.json").write_text(json.dumps({"RegionID": 900, "RegionCode": "test", "RegionName": "Test", "Nodes": [
    {"Name": "900a", "RegionID": 900, "HostName": "127.0.0.1", "IPv4": "127.0.0.1", "IPv6": "none", "STUNPort": -1, "DERPPort": real["derp_tls_port"]}]}))


def table(*a):
    subprocess.run(["iptables", "-w", *a], check=True)


def sockets(kind):
    for f in [k for k in (kind, kind + "6") if pathlib.Path("/proc/net", k).exists()]:
        for l in pathlib.Path("/proc/net", f).read_text().splitlines()[1:]:
            p = l.split()
            (a, x), (b, y) = (e.split(":") for e in p[1:3])
            yield ".".join(str(c) for c in reversed(bytes.fromhex(a[-8:]))), int(x, 16), ".".join(str(c) for c in reversed(bytes.fromhex(b[-8:]))), int(y, 16), p[3]


def silence():
    """Returns how many TCP connections and UDP ports it was."""
    if away:
        table("-I", "INPUT", "-j", "DROP")
        threading.Timer(away, table, ("-D", "INPUT", "-j", "DROP")).start()
        return "everything"
    tcp = {s[:4] for s in sockets("tcp") if s[4] == "01"}
    udp = {s[1] for s in sockets("udp")}
    for a, x, b, y in tcp:
        table("-A", "INPUT", "-p", "tcp", "-s", a, "--sport", str(x), "-d", b, "--dport", str(y), "-j", "DROP")
    table("-F", "UDP")
    for x in udp:
        table("-A", "UDP", "-p", "udp", "--dport", str(x), "-j", "DROP")
    return f"{len(tcp) // 2} TCP connections, {len(udp)} UDP ports"


table("-N", "UDP")
table("-A", "INPUT", "-p", "udp", "-j", "UDP")


def picture(name, text):
    segno.make(text, error="m").save(str(at / f"{name}.part.png"), scale=8, border=4)
    (at / f"{name}.part.png").rename(at / f"{name}.png")


def until(f, secs, what):
    end = time.time() + secs
    while time.time() < end:
        r = f()
        if r:
            return r
        time.sleep(0.02)
    raise SystemExit(f"WRONG {what}: not within {secs} s")


def word(side, k, what):
    return f"{what}-{side}-{k}.example", f"{what.title()}-{side}{k}!word"


def add(host, w):
    return ["nav\tadd", f"type\t#0\t{host}", "type\t#1\tme", f"type\t#2\t{w}", "press\tSave"]


class App:
    """Its whole script is written before it starts; `mark`, a login of the other side, starts each round."""

    def __init__(self, i, first):
        self.i, self.seen, j = i, [], 1 - i
        self.alone = first and kinds[j] == "app"
        if first:
            a = ["wait\tlocked\t8", "press\tAdd vault", "press\tThis computer, a phone", "press\tContinue", f"type\tVault name\t{NAME}", f"type\tVault name again\t{NAME}", "press\tCreate vault", "wait\tshowqr\t10", "savekey\tsetup.png", "wait\temergencyformtrue\t90",
                 "press\tSaved on my other device", "wait\tunlocked\t10", "sleep\t2", "press\tLock", "wait\tlocked\t5",
                 "press\tUnlock", "wait\tnamefalse\t3", f"type\tVault name\t{NAME}", "press\tUnlock", "wait\thosting\t10", "savekey\topen.png", "wait\tunlocked\t120"]
        else:
            a = ["wait\tlocked\t8", "press\tScan", "waitfile\tsetup.png\t60", "drop\tsetup.png", "wait\temergencyformtrue,unlocked,finished\t90", "press\tSaved on my other device", "wait\tunlocked\t10", "sleep\t2", "press\tLock", "wait\tlocked\t5",
                 "press\tScan", "waitfile\topen.png\t60", "drop\topen.png", "wait\tunlocked\t120"]
        for k in range(rounds):
            h, w = word(j, k, "mark")
            if self.alone:
                a += ["sleep\t10"] + add(*word(i, k, "mark")) + [f"sleep\t{7 + wait[k]}"] + add(*word(i, k, "late"))
            else:
                a += [f"waitentry\t{h}\t{w}\t{LONG}", "hold\t0"] + add(*word(i, k, "back")) + [f"sleep\t{6 + wait[k]}"] + add(*word(i, k, "late"))
            h, w = word(j, k, "late")
            a += [f"waitentry\t{h}\t{w}\t{LONG}", "hold\t0"]
        (at / f"{i}.script").write_text("\n".join(a + ["sleep\t3", "end"]) + "\n")
        (at / f"d{i}").mkdir()
        # A port and a kind of its own: they do not find each other on this machine's network.
        self.env = dict(os.environ, VULTI_NET="lt", VULTI_KIND=f"_vulti{i}._tcp", VULTI_PORT=str(47823 + i), VULTI_AREA=str(at / "region.json"), VULTI_ROOTS=os.environ["SSL_CERT_FILE"], VULTI_XFER=str(at), VULTI_NAME=f"Blood {i}")

    def start(self):
        self.p = subprocess.Popen([app, "walk", at / f"d{self.i}", at / f"{self.i}.script"], env=self.env, stdout=open(at / f"{self.i}.log", "wb"), stderr=subprocess.STDOUT)
        started.append(self.p)
        threading.Thread(target=self.look, daemon=True).start()

    def look(self):
        """It says its lines at its end. `hold 0` after a login that came writes a file at once: that one's times."""
        f, was = at / f"d{self.i}/held", 0
        while True:
            try:
                n = f.stat().st_mtime_ns
            except OSError:
                n = 0
            if n != was:
                was = n
                self.seen.append(n / 1e9)
            time.sleep(0.005)

    def setup(self):
        self.start()

    def join(self):
        until(lambda: (at / "setup.png").exists(), 90, "a code to scan")
        self.start()

    def host(self): pass
    def scan(self): pass
    def opened(self): pass
    def save(self, k, what): pass

    def has(self, k, what):
        """When it was there. It waits for them in this order."""
        n = k if self.alone else 2 * k + (what == "late")
        return self.seen[n] if len(self.seen) > n else None

    def end(self):
        try:
            self.p.wait(30)
        except subprocess.TimeoutExpired:
            self.p.kill()
        text = (at / f"{self.i}.log").read_text(errors="replace").splitlines()
        print("      the app:", sum(l.startswith("ok ") for l in text), "steps", [l[:200] for l in text if l.startswith("FAIL")][:3])


class Released:
    def __init__(self, i, version):
        self.i = i
        (at / f"d{i}").mkdir()
        (at / f"d{i}/region.json").write_text((at / "region.json").read_text())
        self.at = at / f"d{i}"
        self.p = subprocess.Popen([here / "run.sh", work, "serve", version, self.at], env=dict(os.environ, JNA_PATH=os.environ["GO_LIB"], HEAP="1g"), stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=open(at / f"{i}.err", "w"), text=True)
        started.append(self.p)
        self.lock = threading.Lock()
        self.ask("shipped")

    def ask(self, *a):
        with self.lock:
            self.p.stdin.write("\t".join(map(str, a)) + "\n")
            self.p.stdin.flush()
            for l in self.p.stdout:
                if l.startswith("= "):
                    if "FAILED" in l:
                        print("     released:", *a, l.strip()[:300], flush=True)
                    return l[2:].strip()
        raise SystemExit("WRONG the released version ended")

    def setup(self):
        print("      solo:", self.ask("solo", "A", NAME, 5), self.ask("addkey", "A", NAME, "setup.txt"))
        picture("setup", (self.at / "setup.txt").read_text())
        self.waits = "setup"

    def host(self):
        print("      added:", self.ask("end", "A"))
        time.sleep(2)
        self.ask("host", "A", NAME, "open.txt")
        picture("open", (self.at / "open.txt").read_text())

    def join(self):
        until(lambda: (at / "setup.png").exists(), 60, "a code to scan")
        time.sleep(0.5)
        (self.at / "setup.png").write_bytes((at / "setup.png").read_bytes())
        self.ask("scan", "A", "setup.png")
        print("      joined:", self.ask("end", "A"))
        self.ask("lock", "A")

    def scan(self):
        until(lambda: (at / "open.png").exists(), 60, "a code to scan")
        time.sleep(0.5)
        (self.at / "open.png").write_bytes((at / "open.png").read_bytes())
        self.ask("scan", "A", "open.png")

    def opened(self):
        print("      open:", self.ask("end", "A"))

    def save(self, k, what):
        h, w = word(self.i, k, what)
        self.ask("login", "A", h, "you", w)

    def has(self, k, what):
        return time.time() if self.ask("has", "A", word(1 - self.i, k, what)[1], 0).startswith("yes") else None

    def end(self):
        self.p.stdin.close()
        self.p.wait(20)


started = []
atexit.register(lambda: [p.kill() for p in started if p.poll() is None])
two = [App(i, i == 0) if k == "app" else Released(i, k) for i, k in enumerate(kinds)]
two[0].setup()
two[1].join()
two[0].host()
two[1].scan()
for d in two:
    d.opened()
print(kinds, "linked", flush=True)
bad = 0
for k in range(rounds):
    # An app answers a mark by its `back`; of two apps the first makes the mark.
    for d in two:
        if isinstance(d, Released):
            d.save(k, "mark")
    if kinds.count("app") == 2:
        until(lambda: two[1].has(k, "mark"), LONG, "both linked before the silence")
    else:
        for d in two:
            until(lambda: d.has(k, "mark" if isinstance(d, App) or "app" not in kinds else "back"), LONG, "both linked before the silence")
    # Each round at another moment: how long it takes hangs on when a ping would have been due.
    time.sleep(1.5 + wait[k])
    t = time.time()
    n = silence()
    time.sleep(4)
    for d in two:
        d.save(k, "late")
    got = [None, None]
    while None in got and time.time() < t + LONG:
        for i, d in enumerate(two):
            got[i] = got[i] or d.has(k, "late")
        time.sleep(0.05)
    bad += None in got
    print(("ok   " if None not in got else "WRONG"), f"round {k}: {n} silent; " + ", ".join(f"{kinds[1 - i]}'s login is on {kinds[i]} " + (f"{got[i] - t:.1f} s after" if got[i] else f"not within {LONG} s") for i in (0, 1)), flush=True)
    time.sleep(8)
for d in two:
    d.end()
print(f"{rounds - bad} good, {bad} wrong")
sys.exit(bad > 0)
