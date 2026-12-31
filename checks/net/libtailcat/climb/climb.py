"""Ours against Go's between two machines, driven from a third: climb.py WAY WHAT ROUNDS NAME=LIB.so ...   (the rig: run.sh)
WAY: relay, 4 or 6, the direct way that has to be taken. WHAT: some of latency,bulk,big,steady,stream (steady, but up alone),links with commas. The pairings NAME-NAME (who dials, who is dialled) take turns,
all within each round. Every value goes to values.jsonl; the table has medians, the worst, and what it is of the first pairing's, which is Go to Go.
HOSTS=a,b: ssh names of the dialler and the dialled; NS=x,y: namespaces instead, on this machine; HOSTS=here,here: this machine as it is."""
import collections
import json
import os
import statistics
import subprocess
import sys
import time

way, what, rounds = sys.argv[1], sys.argv[2].split(","), int(sys.argv[3])
libs = dict(x.split("=", 1) for x in sys.argv[4:])
here = os.path.dirname(os.path.abspath(__file__))
region = json.load(open(f"{here}/region.json"))
hosts = os.environ.get("HOSTS", "a,b").split(",")
spaces = os.environ["NS"].split(",") if os.environ.get("NS") else None


class End:
    def __init__(self, at, lib):
        env = "TS_DEBUG_NEVER_DIRECT_UDP=1 " if way == "relay" else ""
        run = f"cd {here} && {env}SSL_CERT_FILE={here}/root.pem exec python3 end.py {lib} root.pem 2>>err.txt"
        cmd = ["ip", "netns", "exec", spaces[at], "sh", "-c", run] if spaces else ["sh", "-c", run] if hosts[at] == "here" else ["ssh", "-o", "BatchMode=yes", hosts[at], run]
        self.p = subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
        assert json.loads(self.p.stdout.readline())["up"]

    def __call__(self, op, **q):
        self.p.stdin.write(json.dumps({"op": op, **q}) + "\n")
        self.p.stdin.flush()
        return json.loads(self.p.stdout.readline())


def only(on):
    """The other family's UDP is shut on both machines, for either library takes the way it likes best: IPv6 where there is one."""
    rule = "nft delete table inet climb 2>/dev/null;" + (f" nft 'table inet climb {{ chain in {{ type filter hook input priority -10; meta nfproto ipv{10 - int(way)} meta l4proto udp drop; }}; }}'" if on else " true")
    for m in hosts:
        subprocess.run(["ssh", "-o", "BatchMode=yes", m, rule], check=True)


if way != "relay" and not spaces and "here" not in hosts:
    import atexit
    import signal
    atexit.register(only, False)
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
    only(True)
ends = {(at, n): End(at, lib) for at in (0, 1) for n, lib in libs.items()}
address = {n: ends[1, n]("serve", region=region)["address"] for n in libs}
time.sleep(2)
names = list(libs)
pairs = [(x, y) for x in names for y in names]
if os.environ.get("PAIRS"):
    pairs = [tuple(p.split("-")) for p in os.environ["PAIRS"].split(",")]
got = collections.defaultdict(lambda: collections.defaultdict(list))
failed = collections.defaultdict(list)
log = open(f"{here}/values.jsonl", "a")


def note(p, k, v):
    got[k][p].append(v)
    log.write(json.dumps({"at": round(time.time()), "way": way, "pair": "-".join(p), "what": k, "value": v}) + "\n")


def linked(p):
    c = ends[0, p[0]]
    r = c("dial", address=address[p[1]])
    if "failed" in r or not r["whole"]:
        failed[p].append(("dial", r.get("failed", "cut")))
        return None
    note(p, "dial, ms", r["dial"] * 1000), note(p, "first byte, ms", r["word"] * 1000)
    if way != "relay":
        w = c("path")
        if w.get("way") != way:
            failed[p].append(("way", str(w)))
            return None
        note(p, "direct after, ms", w["after"] * 1000)
    return c


def move(p, c, n, name):
    for w in ("up", "down"):
        r = c("move", n=n, way=w)
        if r.get("whole"):
            note(p, f"{name} {w}, ms", r["took"] * 1000)
        else:
            failed[p].append((name, str(r)))


for k in range(rounds):
    for i in range(len(pairs)):
        p = pairs[(i + k) % len(pairs)]
        c = linked(p)
        if not c:
            continue
        if "latency" in what:
            r = c("ask")
            for v in r.get("ask", []):
                note(p, "ask, ms", v * 1000)
        if "rest" in what:
            # A message after a silence, there and its word back: over the way's time it is the number of trips.
            for n in (300, 3000, 12_000, 30_000, 60_000):
                for w in ("up", "down"):
                    time.sleep(float(os.environ.get("REST", 3)))
                    r = c("move", n=n, way=w)
                    note(p, f"{n} bytes after a rest {w}, ms", r["took"] * 1000) if r.get("whole") else failed[p].append(("rest", str(r)))
        if "bulk" in what:
            move(p, c, 100_000, "100 KB"), move(p, c, 1_000_000, "1 MB")
        if "big" in what:
            move(p, c, 16_000_000, "16 MB")
        if "steady" in what or "stream" in what:
            for w in ("up", "down") if "steady" in what else ("up",):
                if w == "down" and not (c := linked(p)):
                    break
                s = ends[1, p[1]]
                a = c("used"), s("used")
                r = c("steady", s=float(os.environ.get("STEADY", 20)), way=w)
                time.sleep(0.5)
                b = c("used"), s("used")
                if "failed" in r or not r["bytes"]:
                    failed[p].append(("steady", str(r)))
                    continue
                mb = r["bytes"] / 1e6
                tx, rx = (0, 1) if w == "up" else (1, 0)
                note(p, f"steady {w}, 1/(Mbit/s) x1000", 1000 / (mb * 8 / r["took"]))
                note(p, f"  sender's processor, ms/MB, {w}", (b[tx]["cpu"] - a[tx]["cpu"]) * 1000 / mb)
                note(p, f"  taker's processor, ms/MB, {w}", (b[rx]["cpu"] - a[rx]["cpu"]) * 1000 / mb)
                note(p, f"  sent on the wire per byte, {w}", (b[tx]["net"][0] - a[tx]["net"][0]) / r["bytes"])
                note(p, f"  sent back per byte, {w}", (b[rx]["net"][0] - a[rx]["net"][0]) / r["bytes"])
                out = max(b[tx]["net"][2] - a[tx]["net"][2], 1)
                note(p, f"  packets out for each back, {w}", out / max(b[rx]["net"][2] - a[rx]["net"][2], 1))
                note(p, f"  lost at the taker's socket of 1000, {w}", (b[rx]["net"][4] - a[rx]["net"][4]) * 1000 / out)
        c("drop")
for (at, n), e in ends.items():
    note((n, n), f"memory at the end, {'dialler' if at == 0 else 'dialled'}, MB", e("used")["rss_kb"] / 1024)
first = pairs[0]
print(f"way {way}, {rounds} rounds; median (worst), and the median over {'-'.join(first)}'s: under 1 is better\n")
print("| | " + " | ".join("-".join(p) for p in pairs) + " |\n|---|" + "---|" * len(pairs))
for k, by in got.items():
    base = statistics.median(by[first]) if by.get(first) else None
    cells = []
    for p in pairs:
        v = by.get(p)
        cells.append("" if not v else f"{statistics.median(v):.4g} ({max(v):.4g})" + (f" **{statistics.median(v) / base:.2f}**" if base and p != first else ""))
    print(f"| {k} | " + " | ".join(cells) + " |")
print("\nfailed: " + (", ".join(f"{'-'.join(p)} {len(v)}: {v[0]}" for p, v in failed.items()) or "none"))
