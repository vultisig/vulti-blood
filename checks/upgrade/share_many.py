"""share_many.py <vulti-ui> <work folder> <version> <new folder> <out|in|ours> <how many> [relay]: the same share again and again, between the Blood app and a released version, or two of ours.
Runs as share.py does (README.md). A new device joins each time, by a code of its own. `relay`: UDP is dropped in this run's own network, so that all goes by the relay (needs nft).
  out   ours shares, a released device scans      in   a released device shares, ours scans      ours   ours both
A line for each: what the sharer's page came to, and after how many seconds. At the end how many said each. Exit 1 if one came to nothing in 30 s or failed."""
import atexit, base64, collections, json, os, pathlib, subprocess, sys, time

here = pathlib.Path(__file__).resolve().parent
app, work, version, at, way, many = pathlib.Path(sys.argv[1]).resolve(), pathlib.Path(sys.argv[2]).resolve(), sys.argv[3], pathlib.Path(sys.argv[4]).resolve(), sys.argv[5], int(sys.argv[6])
real = json.load(open("real.json")); at.mkdir(parents=True)
(at / "region.json").write_text(json.dumps({"RegionID": 900, "RegionCode": "test", "RegionName": "Test", "Nodes": [{"Name": "900a", "RegionID": 900, "HostName": "127.0.0.1", "IPv4": "127.0.0.1", "IPv6": "none", "STUNPort": -1, "DERPPort": real["derp_tls_port"]}]}))
started, said, slow = [], collections.Counter(), []
atexit.register(lambda: [p.kill() for p in started if p.poll() is None])
if sys.argv[7:] == ["relay"]:
    # This network has the loopback alone (live.sh); never one that has more.
    assert os.listdir("/sys/class/net") == ["lo"] or not [l for l in open("/proc/net/dev").read().splitlines()[2:] if not l.strip().startswith("lo:")], "not in a network of its own"
    for rule in ("add table inet q", "add chain inet q o { type filter hook output priority 0; }", "add rule inet q o meta l4proto udp drop"): subprocess.run(["nft", rule], check=True)
SURE, UNSURE = "Shared with", "Sent. Not confirmed yet"


def result(k, what, secs):
    said[what] += 1; slow.append(secs); print(f"{k:4} {what} {secs:.1f} s", flush=True)


def start(i, name, lines):
    (at / f"{name}.script").write_text("\n".join(lines + ["end"]) + "\n"); (at / f"d{i}").mkdir(exist_ok=True)
    env = dict(os.environ, VULTI_NET="lt", VULTI_KIND=f"_vulti{i}._tcp", VULTI_PORT=str(47823 + i % 100), VULTI_AREA=str(at / "region.json"), VULTI_ROOTS=os.environ["SSL_CERT_FILE"], VULTI_XFER=str(at), VULTI_NAME=f"Blood {i}", VULTI_STAMPS="1")
    p = subprocess.Popen([app, "walk", at / f"d{i}", at / f"{name}.script"], env=env, stdout=open(at / f"{name}.log", "wb"), stderr=subprocess.STDOUT); p.name = name; started.append(p); return p


def lines(name): return (at / f"{name}.log").read_text(errors="replace").splitlines()


def until(f, what, secs):
    end = time.time() + secs
    while not f():
        if time.time() > end: raise SystemExit(f"WRONG {what}: not there after {secs} s")
        time.sleep(0.05)


class Released:
    def __init__(s):
        s.v = subprocess.Popen([here / "run.sh", work, "serve", version, at], env=dict(os.environ, JNA_PATH=os.environ["GO_LIB"], HEAP="1200m"), stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=open(at / "released.err", "w"), text=True); started.append(s.v)
    def ask(s, *a):
        s.v.stdin.write("\t".join(map(str, a)) + "\n"); s.v.stdin.flush()
        for l in s.v.stdout:
            if l.startswith("= "): return l[2:].strip()
        raise SystemExit("WRONG the released version ended")


MADE = ["wait\tlocked\t8", "press\tAdd vault", "press\tThis computer, a phone", "press\tContinue", "type\tVault name\tshared by ours", "type\tVault name again\tshared by ours", "press\tCreate vault", "wait\tshowqr\t10",
        "savekey\tset.png", "wait\temergencyformtrue,unlocked,finished\t90", "press\tSaved on my other device", "wait\tunlocked\t10", "sleep\t1"]
SECOND = ["wait\tlocked\t8", "press\tScan", "waitfile\tset.png\t60", "drop\tset.png", "wait\temergencyformtrue,unlocked,finished\t90", "press\tSaved on my other device", "wait\tunlocked\t10", "sleep\t1"]
ADD = ["nav\tadd", "type\t#0\tcedar.example", "type\t#1\tada", "type\t#2\tCedar-1!word", "press\tSave", "sleep\t1", "openentry\tcedar.example", "press\tShared", "sleep\t1", "nav\tback"]


def host():
    out = []
    for k in range(1, many + 1):
        out += ["nav\tsettings", "press\tSharing, " + ("Off" if k == 1 else f"{k - 1} people · 1 shared"), "press\tShow share code", "sleep\t2", f"savekey\ts{k}.png"]
        out += ["wait\tshareask\t60", "press\tShare"]
        # The end of it, whatever it is; then what the page says, and Done.
        out += ["wait\tfinished,failed\t150", "tree", "press\tDone", "wait\tunlocked\t10", "sleep\t0.3"]
    return out


def pages(name, scan):
    """Each code scanned as it comes; how long from the package's going (the scan's end on the other side) to the page's end."""
    for k in range(1, many + 1):
        until(lambda: any(l.startswith("ok") and f"savekey s{k}.png" in l for l in lines(name)), f"code {k}", 90)
        began = time.time(); scan(k)
        ends = lambda: [i for i, l in enumerate(lines(name)) if "wait finished,failed" in l]
        until(lambda: len(ends()) >= k, f"the page of share {k}", 160)
        took = time.time() - began; i = ends()[k - 1]
        until(lambda: any("press Done" in l for l in lines(name)[i:]), "Done", 20)
        text = "\n".join(lines(name)[i:]).split("press Done")[0]
        result(k, SURE if SURE in text else UNSURE if UNSURE in text else "FAILED " + " ".join(l for l in text.splitlines() if "Heading" in l)[:120], took)


if way in ("out", "ours"):
    a = start(0, "a", MADE + ADD + host()); start(1, "b", SECOND + ["press\tLock", "wait\tlocked\t5"])
    if way == "out":
        r = Released()
        def scan(k):
            r.ask("sharescan", f"Z{k}", f"s{k}.png"); end = r.ask("end", f"Z{k}")
            if not end.startswith("SharedBy"): print("     the released device:", end[:150], flush=True)
    else:
        def scan(k): start(9 + k, f"c{k}", ["wait\tlocked\t8", "press\tScan", f"drop\ts{k}.png", "wait\tfinished,failed\t60", "press\tDone", "wait\tlocked\t5"]).wait(90)
    pages("a", scan)
else:
    import segno
    r = Released(); r.ask("solo", "A", "shared by theirs", 5); r.ask("sharelogins", "A")
    for k in range(1, many + 1):
        r.ask("share", "A", f"t{k}.txt"); segno.make((at / f"t{k}.txt").read_text(), error="m").save(str(at / f"t{k}.png"), scale=8, border=4)
        p = start(9 + k, f"c{k}", ["wait\tlocked\t8", "press\tScan", f"drop\tt{k}.png", "wait\tfinished,failed\t60", "press\tDone", "wait\tlocked\t5"]); began = time.time()
        r.ask("answer", "A", "yes")
        end = r.ask("end", "A"); result(k, SURE if end.startswith("SharedWith") else "FAILED " + end[:120], time.time() - began); p.wait(90)
print(f"{way}: {dict(said)}; the slowest {max(slow):.1f} s")
sys.exit(any(w.startswith("FAILED") for w in said) or sum(said.values()) != many)
