#!/usr/bin/env python3
"""far.py PLACE UI TOOLS NEW_FOLDER PART WAY [N]: two whole apps, a test build with test vaults, each behind a home router of its own, over relays of our own (decisions 97 and 98).
PLACE   here   three network namespaces on this machine with ../two/wire.c between them (TOOLS/wire; CROSSING=ms there and back, 100): the driver's rehearsal
        rig1   the rented machines a and b, relays on c, and d as the far third place; run ON c, as root, holding /srv/rig.lock, and /srv/rig2.lock where d is used (THIRD=a: the third device beside a, without d)
TOOLS   a folder with iroh-relay and tailcat-peer (and wire)        UI   the app with the waiting walk (build.sh)
WAY     t tailcat (direct where it can), tr tailcat by its relay alone, i iroh, ti both          PUBLIC=1: the relays that people get, for a few saves and codes and nothing else
PART    people, released     every step that people take, once, PUBLIC=1: our app, and the released app's engine (Released.kt)
        vault    two devices of one vault with LOGINS (1000) logins, made over this very network by both libraries; kept in NEW_FOLDER/vault for the others
        save     N logins saved on one and seen on the other, by turns               code    one locked, N codes asked for there, until the open one shows it
        open     BEHIND=1,100: a locked one is opened after so much was saved on the other, until it has it all
        file     KB=1000,10000: a file added on one until it opens on the other      beside  a code asked for one second after a 10 MB file began
        apart    one is opened APART (20) seconds after the other, by turns: what it missed, a login, 3 MB, a code, each with its way
        after    a code asked for 1 s after one side was without a network for 30 s
        travel   a login each 2 s, and one side moves (MOVER=a|b; FIRST=the round's number, which says who saves): STEPS below       away    the mover's app ends, its folder goes to a third machine, goes on there, and comes home
IROHKB=50: our own iroh relay lets a device send so many KB a second and no more, as the public one does (place here alone)
A line of JSON for each result (NEW_FOLDER/results.jsonl) and one to read. Times go from a press on one machine to the sight on the other, in the desk's clock; how sure that is, is said.
Test vaults alone. What it starts it ends, and nothing else: its namespaces, tables and folders are called `trav`."""
import json, os, pathlib, re, shlex, shutil, signal, statistics, subprocess, sys, threading, time
HERE = pathlib.Path(__file__).resolve(); V = "blood test one"; MARK = "ada@mail.example · 2FA"; HOSTS = [f"{n}.relay.n0.iroh.link" for n in ("use1-1", "usw1-1", "euc1-1", "aps1-1")]
IROH, TAIL = 3441, 3449                       # the relays' ports: the rig's wall has 3300 to 3500
now = lambda: int(time.time() * 1000)

# ---- helpers that run on a machine by themselves
if len(sys.argv) > 1 and sys.argv[1] == "clock":   # a line in, this machine's time out
    for _ in sys.stdin: print(time.time_ns(), flush=True)
    sys.exit()
if len(sys.argv) > 1 and sys.argv[1] == "relays":   # relays FOLDER IP TOOLS: iroh's and tailcat's, until this ends
    d, ip, tools = pathlib.Path(sys.argv[2]), sys.argv[3], pathlib.Path(sys.argv[4]); os.chdir(d); ps = []
    q = lambda *a: subprocess.run(["openssl", *a], check=True, capture_output=True)
    q("req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256", "-nodes", "-days", "2", "-subj", "/CN=a root of this test", "-addext", "basicConstraints=critical,CA:TRUE", "-keyout", "ca.key", "-out", "ca.pem")
    q("req", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256", "-nodes", "-subj", "/CN=relay", "-keyout", "key.pem", "-out", "csr")
    open("ext", "w").write("subjectAltName=" + ",".join("DNS:" + h for h in HOSTS) + "\nextendedKeyUsage=serverAuth\n")
    q("x509", "-req", "-in", "csr", "-CA", "ca.pem", "-CAkey", "ca.key", "-CAcreateserial", "-days", "2", "-extfile", "ext", "-out", "cert.pem")
    # One iroh relay: of four just as far away a device takes another home at each start, and two that both moved while apart do not meet (reports/net/ways.md).
    open("relay.toml", "w").write(f'enable_relay = true\nhttp_bind_addr = "{ip}:{IROH + 10}"\nenable_metrics = false\nenable_quic_addr_discovery = true\nrelay_urls = ["https://{HOSTS[0]}./"]\n[tls]\nhttps_bind_addr = "{ip}:{IROH}"\nquic_bind_addr = "{ip}:{IROH + 1}"\nhostname = "relay"\ncert_mode = "Manual"\nmanual_cert_path = "{d}/cert.pem"\nmanual_key_path = "{d}/key.pem"\nprod_tls = false\n' + (f'[limits.client.rx]\nbytes_per_second = {int(float(os.environ["IROHKB"]) * 1000)}\n' if os.environ.get("IROHKB") else ""))
    ps.append(subprocess.Popen([str(tools / "iroh-relay"), "--config-path", "relay.toml"], stdout=open("iroh.log", "w"), stderr=subprocess.STDOUT))
    ps.append(subprocess.Popen([str(tools / "tailcat-peer"), "serve", "-file", "real.json"], stdin=subprocess.PIPE, stdout=open("tailcat.log", "w"), stderr=subprocess.STDOUT, env={**os.environ, "VN_RELAY_IP": ip, "VN_RIG": "1", "VN_RELAY_PORT": str(TAIL), "VN_STUN_PORT": str(TAIL - 1)}))
    while not (os.path.exists("real.json") and os.path.getsize("real.json")): time.sleep(.05)
    time.sleep(.3); r = json.load(open("real.json")); open("root.pem", "w").write(r["derp_tls_cert"])
    json.dump({"RegionID": 900, "RegionCode": "test", "RegionName": "Test", "Nodes": [{"Name": "900a", "RegionID": 900, "HostName": ip, "IPv4": ip, "IPv6": "none", "STUNPort": r.get("stun_port", -1), "DERPPort": TAIL}]}, open("area.json", "w"))
    assert r["derp_tls_port"] == TAIL, r["derp_tls_port"]; time.sleep(.7)
    # A relay left from before would hold the port, and this one be gone without a word: then nothing is measured.
    assert all(p.poll() is None for p in ps), open("iroh.log").read()[-300:]; open("up", "w").write("1")
    signal.signal(signal.SIGTERM, lambda *_: sys.exit())
    try: signal.pause()
    finally: [p.kill() for p in ps]

place, ui, tools, new, part, way = sys.argv[1], *(pathlib.Path(x).absolute() for x in sys.argv[2:5]), *sys.argv[5:7]
N = int(sys.argv[7]) if len(sys.argv) > 7 else 10; LOGINS = int(os.environ.get("LOGINS", 1000)); FIRST = int(os.environ.get("FIRST", 0)); PUBLIC = os.environ.get("PUBLIC") == "1"; kids = []
assert place in ("here", "rig1") and os.geteuid() == 0
assert not PUBLIC or (LOGINS <= 10 and (part in ("vault", "save", "code") and N <= 10 or part == "file" and N <= 3 and os.environ.get("KB") == "1000") or part in ("people", "apart", "released", "member", "relmember", "agent", "relagent", "memberfile")), "over the public relays: a few saves and codes, and no more"
held = []
if place != "here":
    import fcntl
    # Whoever needs a third machine needs both sets: always the first set's lock first.
    # AHEAD=1: what somebody waits for. While `ahead` lies beside the folder, all else of ours waits without the lock.
    wait = lambda: not os.environ.get("AHEAD") and (new.parent / "ahead").exists()
    while True:
        while wait(): time.sleep(2)
        probe = open("/srv/rig.lock", "a"); fcntl.flock(probe, fcntl.LOCK_EX)
        if not wait(): held.append(probe); break
        probe.close()
    for l in ["/srv/rig2.lock"] if part in ("travel", "away", "people", "apart", "released", "member", "relmember", "agent", "relagent", "memberfile") else []: held.append(open(l, "a")); fcntl.flock(held[-1], fcntl.LOCK_EX)
new.mkdir(parents=True, exist_ok=True)

def start(argv, log=None, stdin=subprocess.DEVNULL, **k):
    p = subprocess.Popen(argv, stdin=stdin, stdout=open(log, "wb") if log else subprocess.DEVNULL, stderr=subprocess.STDOUT, start_new_session=True, **k); kids.append(p); return p
class Machine:
    """One of the machines: how a line of shell is run there as root, and where our folder is."""
    def __init__(s, name, pid=None, ssh=None):
        s.name, s.pid, s.ssh = name, pid, ssh; s.dir = f"{new}/m-{name}" if not ssh else f"/srv/trav/{new.name}"; s.off = 0.0; s.sure = 0.0
    def argv(s, line):
        if s.ssh: return ["ssh", "-o", "BatchMode=yes", "-o", "ControlMaster=auto", "-o", "ControlPath=/tmp/trav-%C", "-o", "ControlPersist=120", "-o", "ServerAliveInterval=15", s.ssh, line]
        return ["nsenter", "-t", str(s.pid), "-n", "bash", "-c", line]
    def sh(s, line, inp=None, must=True):
        r = subprocess.run(s.argv(line), input=inp, capture_output=True)
        if must and r.returncode: raise SystemExit(f"far: {s.name}: {line[:200]!r}: {r.returncode} {r.stderr.decode(errors='replace')[-600:]}")
        return r.stdout.decode(errors="replace")
    def write(s, path, text): s.sh(f"mkdir -p $(dirname {path}) && cat > {path}", text if isinstance(text, bytes) else text.encode())
    def clock(s):
        """How far that machine's clock is before this one's, by the quickest of many asks; and half of that ask's time, which is all it can be wrong by."""
        s.sh(f"mkdir -p {s.dir}"); s.write(f"{s.dir}/far.py", HERE.read_bytes())
        p = subprocess.Popen(s.argv(f"exec python3 -I {s.dir}/far.py clock"), stdin=subprocess.PIPE, stdout=subprocess.PIPE); best = None
        for _ in range(40):
            t = time.time_ns(); p.stdin.write(b"\n"); p.stdin.flush(); there = int(p.stdout.readline()); u = time.time_ns()
            if best is None or u - t < best[0]: best = (u - t, there - (t + u) / 2)
            time.sleep(.01)
        p.stdin.close(); p.wait(); s.off, s.sure = best[1] / 1e6, best[0] / 2e6

def trip(m, to): return (re.search(r'= [\d.]+/([\d.]+)', m.sh(f'ping -c 4 -i .2 -W 2 {to}', must=False)) or [0, '?'])[1]
def world():
    global a, b, c, r, M
    if place == "here":
        ns = [start(["unshare", "-n", "sleep", "100000"]) for _ in "abr"]; time.sleep(.3); c = float(os.environ.get("CROSSING", "100"))
        w = start([str(tools / "wire"), str(int(c * 500)), str(int(c * 250)), *(f"/proc/{p.pid}/ns/net" for p in ns)], new / "wire.log")
        while b"up" not in (new / "wire.log").read_bytes(): time.sleep(.05); assert w.poll() is None, "the wire"
        a, b, r = (Machine(n, pid=p.pid) for n, p in zip("abr", ns)); a.pub, b.pub, r.pub = "198.51.100.2", "198.51.100.66", "198.51.100.130"; a.eth = b.eth = r.eth = "wire0"
        for m in (a, b, r): m.sh("ip link set lo up")
    else:
        a, b, r = Machine("a", ssh="a"), Machine("b", ssh="b"), Machine("r", ssh="c")
        r.ssh = None; r.pid = os.getpid(); r.dir = f"/srv/trav/{new.name}"
        for m in (a, b, r): m.pub = m.sh("curl -s http://169.254.169.254/metadata/v1/interfaces/public/0/ipv4/address").strip(); m.eth = "eth0"
    M = {"a": a, "b": b}; c = None
    if part in ("travel", "away", "people", "apart", "released", "member", "relmember", "agent", "relagent", "memberfile"):
        # A third machine, far from both: the first of the other set. Here it is a home of its own beside b's.
        if place == "here": c = Machine("c", pid=b.pid); c.pub = b.pub
        else:
            # THIRD=a: with only three machines, a home of its own beside a's: far from b and from the member, but the way between a and it is inside one machine.
            t = os.environ.get("THIRD", "d"); c = Machine("c", ssh=t); c.dir += "-third" if t != "d" else ""; c.pub = c.sh("curl -s http://169.254.169.254/metadata/v1/interfaces/public/0/ipv4/address").strip()
        c.eth = b.eth
    third = [c] if c else []
    for m in (a, b, r, *third): m.sh(f"rm -rf {m.dir}.old; mkdir -p {m.dir}"); m.clock()
    if place != "here":
        for m in (a, b, *third):
            if m.sh(f"sha256sum {m.dir}/ui 2>/dev/null | cut -c1-64").strip() != subprocess.run(["sha256sum", str(ui)], capture_output=True, text=True).stdout[:64]: m.write(f"{m.dir}/ui", ui.read_bytes()); m.sh(f"chmod 755 {m.dir}/ui")
    else:
        for m in (a, b, *third): shutil.copy(ui, f"{m.dir}/ui")
    if not PUBLIC:
        t = str(tools); r.sh(f"rm -rf {r.dir}/net; mkdir {r.dir}/net")
        r.run = start(r.argv(f"echo $$ > {r.dir}/relays.pid; exec python3 -I {r.dir}/far.py relays {r.dir}/net {r.pub} {t}"), new / "relays.log")
        for _ in range(200):
            if r.sh(f"cat {r.dir}/net/up 2>/dev/null", must=False): break
            time.sleep(.1); assert r.run.poll() is None, (new / "relays.log").read_text()
        else: raise SystemExit("far: no relays")
        got = {f: r.sh(f"cat {r.dir}/net/{f}") for f in ("ca.pem", "root.pem", "area.json")}
    if os.environ.get("RMEM") and place != "here": [room(m) for m in (a, b)]
    for k, m in enumerate((a, b, *third), 1): home(m, k); [m.write(f"{m.dir}/{f}", t) for f, t in (got.items() if not PUBLIC else ())]

def home(m, k):
    """The app's own network behind a router, as at home: nobody from outside gets in who was not asked first."""
    n = m.ns = f"trav{k}"; m.k = k; e = m.eth
    hosts = "127.0.0.1 localhost\n" + ("" if PUBLIC else "".join(f"198.18.0.{i + 1} {h} {h}.\n" for i, h in enumerate(HOSTS)))
    m.sh(f"""set -e; ip netns del {n} 2>/dev/null || :; ip link del {n}o 2>/dev/null || :; nft delete table ip {n} 2>/dev/null || :
sysctl -qw net.ipv4.ip_forward=1; ip netns add {n}; ip link add {n}o type veth peer name in0 netns {n}; ip addr add 10.78.{k}.1/24 dev {n}o; ip link set {n}o up
nft 'table ip {n} {{ chain post {{ type nat hook postrouting priority 100; ip saddr 10.78.{k}.0/24 oifname != "{n}o" masquerade; }}; chain in {{ type filter hook input priority -10; iifname "{e}" udp dport 32768-65535 ct state new drop; }}; }}'
ip netns exec {n} bash -ec 'ip link set lo up; ip addr add 10.78.{k}.2/24 dev in0; ip link set in0 up; ip route add default via 10.78.{k}.1
nft "table ip names {{ chain o {{ type nat hook output priority -100; ip daddr 198.18.0.1 tcp dport 443 dnat to {r.pub}:{IROH}; ip daddr 198.18.0.1 udp dport 7842 dnat to {r.pub}:{IROH + 1}; }}; }}"
nft "table inet bad {{ chain o {{ type filter hook output priority 0; }}; chain i {{ type filter hook input priority 0; }}; }}"'
mkdir -p /etc/netns/{n}; grep ^nameserver /run/systemd/resolve/resolv.conf > /etc/netns/{n}/resolv.conf 2>/dev/null || :""")
    m.write(f"/etc/netns/{n}/hosts", hosts)
def room(m, back=False):
    """RMEM=212992: the usual Linux lets a program have no more for a socket; the rented machines were set to 8 MB by hand. For this part alone, under the lock. The value
    before is written down and set back at the end, and by a timer of the machine's own should this run break off."""
    f = "/srv/trav/rmem-before"; key = "net.core.rmem_max"
    if back: m.sh(f"test -s {f} && sysctl -qw {key}=$(cat {f}) && rm {f}; systemctl stop trav-rmem.timer 2>/dev/null; :", must=False)
    else: m.sh(f"test -s {f} || sysctl -n {key} > {f}; systemctl stop trav-rmem.timer 2>/dev/null; systemctl reset-failed trav-rmem.service 2>/dev/null; systemd-run -q --unit trav-rmem --on-active=1800 sh -c 'test -s {f} && sysctl -qw {key}=$(cat {f}) && rm {f}'; sysctl -qw {key}={int(os.environ['RMEM'])}")
def unhome(m):
    if hasattr(m, "ns"): m.sh(f"rm -rf /dev/shm/trav-{m.name} /dev/shm/trav-{m.name}.pcap; ip netns pids {m.ns} 2>/dev/null | xargs -r kill -9; ip netns del {m.ns}; ip link del {m.ns}o 2>/dev/null; nft delete table ip {m.ns}; rm -rf /etc/netns/{m.ns}", must=False)

# ---- what goes wrong on the way, in the app's own network alone
def bad(m, rules): m.sh(f"ip netns exec {m.ns} nft 'flush chain inet bad o; flush chain inet bad i; " + "; ".join(f"add rule inet bad {c} {x} drop" for x in rules for c in "oi") + "'")
def udp(m, on): bad(m, [] if on else ["meta l4proto udp"])
def gone(m, on):
    bad(m, [])
    if not on: m.sh(f"ip netns exec {m.ns} nft 'add rule inet bad o oifname != lo drop; add rule inet bad i iifname != lo drop'")
def relay(m, on, which="both"):
    # The relay of the moment is away for this side: it neither answers nor refuses.
    bad(m, [] if on else [f"ip daddr {r.pub}", f"ip saddr {r.pub}"])
def move(m, to):
    """Another address inside and outside at once, as from one Wi-Fi to another: what went by the old one goes nowhere. to: 2 or 3."""
    old = 5 - to; k = m.k; other = f"198.51.100.{ {1: 3, 2: 67}[k] }"
    m.sh(f"ip netns exec {m.ns} bash -ec 'ip addr del 10.78.{k}.{old}/24 dev in0; ip addr add 10.78.{k}.{to}/24 dev in0; ip route replace default via 10.78.{k}.1'")
    if place == "here":
        m.sh(f"ip addr add {other}/24 dev {m.eth} 2>/dev/null; nft flush chain ip {m.ns} post; nft add rule ip {m.ns} post ip saddr 10.78.{k}.0/24 oifname != {m.ns}o snat to {other if to == 3 else m.pub}")
    else: m.sh(f"ip rule {'add' if to == 3 else 'del'} from 10.78.{k}.0/24 lookup 78")
def tunnel(m):
    """On the rig a mover's other address is one in another country: out through the third machine (vxlan, then its own router), and by its address. `move` only turns the way."""
    k = m.k; untunnel(m)
    for x, y, i in ((m, c, 1), (c, m, 2)): x.sh(f"ip link add travx type vxlan id 78 remote {y.pub} dstport 4789 dev {x.eth} && ip addr add 10.79.0.{i}/30 dev travx && ip link set travx mtu 1450 up")
    m.sh("ip route replace default via 10.79.0.2 table 78")
    c.sh(f"""sysctl -qw net.ipv4.ip_forward=1; nft 'table ip travx {{ chain post {{ type nat hook postrouting priority 100; ip saddr 10.79.0.0/30 oifname != "travx" masquerade; }}; chain f {{ type filter hook forward priority 0; tcp flags syn tcp option maxseg size set rt mtu; }}; chain in {{ type filter hook input priority -10; iifname "{c.eth}" udp dport 32768-65535 ct state new drop; }}; }}'""")
    m.sh("ping -c 3 -i .3 -W 2 10.79.0.2")
def untunnel(m):
    for x in (m, c): x.sh("ip link del travx 2>/dev/null; nft delete table ip travx 2>/dev/null; while ip rule del lookup 78 2>/dev/null; do :; done; ip route flush table 78 2>/dev/null; :", must=False)

# ---- the app
def walk(m, home_, name, script, mode=None, x=None, more="", name_=None):
    d = f"{m.dir}/run"; m.write(f"{d}/{name}.txt", script); mode = mode or way
    env = f"VULTI_NET={mode} VULTI_THREADS=1 VULTI_STAMPS=1 VULTI_WINDOW=1 VULTI_NAME='{name_ or 'Mac ' + m.name.upper()}' {more} VULTI_XFER={x or home_ + '/kit'} VULTI_LINK={d}/link" + ("" if PUBLIC else f" VULTI_AREA={m.dir}/area.json VULTI_ROOTS={m.dir}/root.pem")
    # Without the right that root alone has: to take more room for a socket than the system gives to anybody.
    roots = "" if PUBLIC else f"cat /etc/ssl/certs/ca-certificates.crt {m.dir}/ca.pem > {d}/roots; mount --bind {d}/roots /etc/ssl/certs/ca-certificates.crt; "
    p = start(m.argv(f"mkdir -p {d}/link; cd {d}; echo $$ > {name}.pid; exec ip netns exec {m.ns} bash -c {shlex.quote('unset SSL_CERT_FILE SSL_CERT_DIR HTTPS_PROXY https_proxy HTTP_PROXY http_proxy ALL_PROXY all_proxy NO_PROXY no_proxy; ' + roots + f'exec setpriv --bounding-set=-net_admin env {env} {m.dir}/ui walk {home_} {d}/{name}.txt')}"), new / f"{name}.log")
    p.m, p.pidfile = m, f"{d}/{name}.pid"; return p
def end(p, most):
    try: p.wait(most)
    except subprocess.TimeoutExpired: p.m.sh(f"kill -TERM $(cat {p.pidfile}); sleep .3; kill -9 $(cat {p.pidfile})", must=False); p.wait(10); return False
    return True
def rows(m, name):
    """Of each line of a script: whether it went well, its word, when it was done in the desk's clock, and all of it."""
    out = []
    for l in (new / f"{name}.log").read_text(errors="replace").splitlines():
        if l[:5] in ("ok   ", "FAIL ") and "  @" in l and (t := l.rsplit("@", 1)[1]).isdigit(): out.append((l.startswith("ok"), (l.split() + ["", ""])[1], int(t) - m.off, l))
    return out
OPEN = ["wait\tlocked\t10", "drop\t/x/picture.png", "wait\temergencyopen\t20", f"type\tVault name\t{V}", "press\tOpen", "wait\tunlocked\t30"]
def form(host, word): return ["nav\tadd", f"type\t#0\t{host}", "type\t#1\tzed", f"type\t#2\t{word}"]
class Script:
    """A device's lines, with names for those that are looked at. Times are the desk's; `at` turns them into the machine's own."""
    def __init__(s, m, first=OPEN): s.m = m; s.l = list(first); s.names = {}
    def at(s, ms): s.l.append(f"at\t{int(ms + s.m.off)}")
    def add(s, *x): s.l += x
    def note(s, name, line): s.names[name] = len(s.l); s.l.append(line)
    def text(s): return "\n".join([*s.l, "end"]) + "\n"
    def read(s, name):
        R = rows(s.m, name); s.wrong = [x[3] for x in R if not x[0]]; g = {}
        for k, i in s.names.items():
            x = R[i] if len(R) > i else None; g[k] = None if not x or not x[0] else (int(x[3].split("from=")[1].split()[0]) - s.m.off if "from=" in x[3] else x[2])
        return g
def say(what, v, **more):
    g = sorted(x for x in v if x is not None); d = dict(place=place, way=way, public=PUBLIC, logins=LOGINS, build=ui.name, third=os.environ.get("THIRD", "d"), noudp=bool(os.environ.get("NOUDP")), irohkb=os.environ.get("IROHKB"), disk="memory", asks=True, rmem=int(os.environ.get("RMEM") or 8388608), what=what, n=len(v), came=len(g), median=round(statistics.median(g)) if g else None, worst=round(g[-1]) if g else None, all=[None if x is None else round(x) for x in v], sure=round(a.sure + b.sure, 1), at=time.strftime("%FT%TZ", time.gmtime()), **more)
    with open(new / "results.jsonl", "a") as f: f.write(json.dumps(d) + "\n")
    print(f"{way:3} {what}: {len(g)} of {len(v)}, median {d['median']} ms, worst {d['worst']} ms   {d['all']}", flush=True)
def both(sa, sb, name, ha=None, hb=None, most=600):
    ha, hb = ha or f"{a.dir}/a", hb or f"{b.dir}/b"; pa, pb = walk(a, ha, name + "-a", sa.text()), walk(b, hb, name + "-b", sb.text()); return pa, pb
def trace(on):
    """The heads of all packets of both homes, for a slow one: when each went and came and how long it was; what is in them is sealed."""
    for m in M.values(): m.sh(f"cat {m.dir}/dump.pid 2>/dev/null | xargs -r kill 2>/dev/null; rm -f {m.dir}/dump.pid; sleep .2; " + (f"cd {m.dir}; (ip netns exec {m.ns} tcpdump -Z root -ni in0 -s 100 -w /dev/shm/trav-{m.name}.pcap >/dev/null 2>&1 & echo $! > dump.pid)" if on else ":"), must=False)
def keep(name, v, most, **more):
    """Both sides' logs, lines and packets, when one took longer than `most` ms or did not come."""
    if all(x is not None and x <= most for x in v): return
    d = new / "slow" / f"{time.strftime('%m%dT%H%M%S', time.gmtime())}-{ui.name}-{way}-{name}"; d.mkdir(parents=True)
    for w, m in M.items():
        shutil.copy(new / f"{name}-{w}.log", d)
        for f in (f"{m.dir}/run/{name}-{w}.txt", f"/dev/shm/trav-{w}.pcap"): (d / (w + "-" + f.split("/")[-1])).write_bytes(subprocess.run(m.argv(f"cat {f}"), capture_output=True).stdout)
    (d / "values.json").write_text(json.dumps(dict(ms=v, most=most, ahead={w: m.off for w, m in M.items()}, **more))); print(f"     kept: {d}", flush=True)
def dropped(m):
    """UDP packets that reached this home and were thrown away at the app's socket, for its buffer was full."""
    h, v = [l.split() for l in m.sh(f"ip netns exec {m.ns} grep ^Udp: /proc/net/snmp").splitlines()][:2]; return int(v[h.index("RcvbufErrors")])
def finish(pa, pb, sa, sb, name, most=600):
    end(pa, most); end(pb, 60); ga, gb = sa.read(name + "-a"), sb.read(name + "-b")
    if sa.wrong or sb.wrong: print("     wrong:", len(sa.wrong) + len(sb.wrong), (sa.wrong + sb.wrong)[:4], flush=True)
    return ga, gb
def fresh():
    """Each part begins with the vault as it was made. It lies in memory: on the rented machines one fsync after a copy took up to a second, and a save has several."""
    for w, m in M.items(): m.sh(f"rm -rf {m.dir}/run {m.dir}/{w} /dev/shm/trav-{w}; cp -a {m.dir}/vault /dev/shm/trav-{w}; ln -s /dev/shm/trav-{w} {m.dir}/{w}; mkdir {m.dir}/run; sync")

def make():
    x = {}
    A = ["wait\tlocked\t10", "press\tAdd vault", "press\tThis computer, a phone", "press\tContinue", f"type\tVault name\t{V}", f"type\tVault name again\t{V}", "press\tCreate vault", "wait\tshowqr\t20", "rest\t3", "savekey\t/x/pic.png", "wait\temergencyformtrue\t90", "shown\tMake an emergency key\t9",
         "press\tMake key", "wait\tpicturemadeon,emergencypicture\t9", "shown\tMade on Mac B\t100", "shown\tCheck key\t20", "savekey\t/x/picture.png", "press\tCheck key", "drop\t/x/picture.png", "wait\tfinished\t30", "shown\tYour vault is ready\t9", "press\tDone", "wait\tunlocked\t9",
         *form("www.amber.example", "Test-1!amber")[0:2], "type\t#1\tada@mail.example", "type\t#2\tTest-1!amber", "press\tSave\t3", "count\t1\t9", "rest\t1", "browser\t/x/code.json", "rest\t4", f"benchlogins\t{LOGINS}", f"count\t{LOGINS + 1}\t90", f"rest\t{12 + LOGINS // 200}", "lock", "wait\tlocked\t9", "rest\t1", "end"]
    B = ["wait\tlocked\t10", "waitfile\t/x/pic.png\t60", "drop\t/x/pic.png", "wait\temergencyformtrue\t90", "press\tMake key", "wait\temergencypicture\t9", "press\tCoast picture 2", "shown\tWaiting for every device to get this picture\t100", "shown\tCheck key\t60", "shown\tChecked on Mac A\t60", "press\tDone",
         "wait\tunlocked\t9", f"count\t{LOGINS + 1}\t180", "rest\t8", "lock", "wait\tlocked\t9", "rest\t1", "end"]
    for m in (a, b): m.sh(f"rm -rf {m.dir}/run {m.dir}/vault {m.dir}/make {m.dir}/x; mkdir -p {m.dir}/make {m.dir}/x")
    a.write(f"{a.dir}/x/code.json", json.dumps({"type": "add-code", "host": "www.amber.example", "username": "ada@mail.example", "text": "otpauth://totp/amber.example:ada?secret=JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP&issuer=amber.example"}))
    trace(True); pa, pb = walk(a, f"{a.dir}/make", "make-a", "\n".join(A) + "\n", os.environ.get("MAKE", "t" if PUBLIC else "ti"), f"{a.dir}/x"), walk(b, f"{b.dir}/make", "make-b", "\n".join(B) + "\n", os.environ.get("MAKE", "t" if PUBLIC else "ti"), f"{b.dir}/x")
    # The code on a's screen goes to b as a person's camera would take it.
    def carry(name):
        for _ in range(1200):
            if a.sh(f"test -s {a.dir}/x/{name} && echo y", must=False): time.sleep(.2); p = subprocess.run(a.argv(f"cat {a.dir}/x/{name}"), capture_output=True).stdout; b.write(f"{b.dir}/x/.{name}", p); b.sh(f"mv {b.dir}/x/.{name} {b.dir}/x/{name}"); return
            if pa.poll() is not None: return
            time.sleep(.1)
    carry("pic.png"); ok = end(pa, 420), end(pb, 120); wrong = [x[3] for m, n in ((a, "make-a"), (b, "make-b")) for x in rows(m, n) if not x[0]]
    trace(False); took = [x[2] for m, n in ((a, "make-a"), (b, "make-b")) for x in rows(m, n)]; print(f"     making it took {(max(took) - min(took)) / 1000:.1f} s", flush=True)
    if wrong or not all(ok): keep("make", [None], 0)
    if not all(ok) or pa.returncode or pb.returncode or wrong: raise SystemExit(f"far: the vault was not made: {ok} {pa.returncode} {pb.returncode} {wrong[:4]}")
    pic = subprocess.run(a.argv(f"cat {a.dir}/x/picture.png"), capture_output=True).stdout
    for m in (a, b):
        m.sh(f"mkdir -p {m.dir}/make/kit; mv {m.dir}/make {m.dir}/vault"); m.write(f"{m.dir}/vault/kit/picture.png", pic)
        m.write(f"{m.dir}/vault/kit/query.json", json.dumps({"type": "query", "host": "www.amber.example"})); m.write(f"{m.dir}/vault/kit/used.json", json.dumps({"type": "used", "host": "www.amber.example", "username": "ada@mail.example"}))
    print(f"vault: made, {LOGINS + 1} logins on both", flush=True)

BASE = 12 + LOGINS / 400                      # seconds from the start until both are open and linked
def saves():
    fresh(); T = now() + BASE * 1000; S = {w: Script(m) for w, m in M.items()}; each = 6.0
    for i in range(N):
        w, o = ("ab", "ba")[i % 2]; h, p = f"s{i}.example", f"Test-{i}!one"; t = T + i * each * 1000
        S[w].at(t - 1200); S[w].add(*form(h, p)); S[w].at(t); S[w].note(f"p{i}", "press\tSave\t2"); S[o].at(t - 300); S[o].note(f"s{i}", f"seen\t{h}\t{p}\t{each - .9}")
    for s in S.values(): s.at(T + N * each * 1000 + 500)
    trace(True); g = {}; [g.update(x) for x in finish(*both(S["a"], S["b"], "save"), S["a"], S["b"], "save")]; v = [g[f"s{i}"] - g[f"p{i}"] if g[f"s{i}"] and g[f"p{i}"] else None for i in range(N)]; say("a login, saved to seen", v)
    trace(False); keep("save", v, 1500, pressed=[g[f"p{i}"] for i in range(N)])
def codes(file=False):
    """b is locked and asks at its browser's door; a shows it, and gives it."""
    fresh(); T = now() + BASE * 1000; A, B = Script(a), Script(b); B.at(T); B.add("lock", "wait\tlocked\t9"); each = 45.0 if file else 14.0; SHOWN = 20 if file else 5
    if file: a.sh(f"mkdir -p {a.dir}/run; for i in $(seq 0 {N}); do head -c 10000000 /dev/urandom > {a.dir}/run/beside$i.bin; done")
    for i in range(N + 1):
        t = T + 8000 + i * each * 1000
        if file: A.at(t - 2500); A.add(f"give\t{a.dir}/run/beside{i}.bin"); A.at(t - 1000); A.note(f"f{i}", "press\tSave\t3")
        A.at(t - 300); A.note(f"c{i}", f"expectnot\t{MARK}"); A.note(f"s{i}", f"shown\t{MARK}\t{SHOWN}"); A.add("press\tShare\t4", "sleep\t3", "press\tDone\t2")  # the walk has no timers: Done opens at the first turn 2 s after, and `sleep` makes one
        B.at(t); B.note(f"p{i}", "rest\t0"); B.add("browser\t/x/query.json", "browser\t/x/used.json")
    for s in (A, B): s.at(T + 8000 + (N + 1) * each * 1000)
    n = "beside" if file else "code"
    if not file: trace(True)
    ga, gb = finish(*both(A, B, n), A, B, n); v = [ga[f"s{i}"] - gb[f"p{i}"] if ga[f"c{i}"] and ga[f"s{i}"] and gb[f"p{i}"] else None for i in range(N + 1)]
    say("a code, asked to shown" + (", beside a 10 MB file" if file else ""), v[1:], first=v[0])
    if not file: trace(False); keep(n, v, 1000, pressed=[gb[f"p{i}"] for i in range(N + 1)])
def after():
    """A code asked for one second after a network that was gone for 30 s is back: by turns the asking side's and the other's (MOVER: one alone)."""
    fresh(); T = now() + BASE * 1000; A, B = Script(a), Script(b); B.at(T); B.add("lock", "wait\tlocked\t9"); each = 90.0; cut = [os.environ.get("MOVER") or "ba"[i % 2] for i in range(N)]
    for i in range(N):
        t = T + 45000 + i * each * 1000
        A.at(t - 300); A.note(f"c{i}", f"expectnot\t{MARK}"); A.note(f"s{i}", f"shown\t{MARK}\t45"); A.add("press\tShare\t4", "sleep\t3", "press\tDone\t2"); B.at(t); B.note(f"p{i}", "rest\t0"); B.add("browser\t/x/query.json", "browser\t/x/used.json")
    for s in (A, B): s.at(T + N * each * 1000 + 20000)
    trace(True); ps = both(A, B, "after")
    for i in range(N):
        t = T + 45000 + i * each * 1000
        for at, on in ((t - 31000, False), (t - 1000, True)): time.sleep(max(0, (at - now()) / 1000)); gone(M[cut[i]], on)
    ga, gb = finish(*ps, A, B, "after"); trace(False); v = [ga[f"s{i}"] - gb[f"p{i}"] + 1000 if ga[f"c{i}"] and ga[f"s{i}"] and gb[f"p{i}"] else None for i in range(N)]; keep("after", v, 3000, cut=cut, pressed=[gb[f"p{i}"] for i in range(N)])
    for w in "ba":
        if w in cut: say(f"a code after 30 s without a network ({'the asking' if w == 'b' else 'the other'} side's), from its return", [x for x, y in zip(v, cut) if y == w])
def opened():
    for more in [int(x) for x in os.environ.get("BEHIND", "1,100").split(",")]:
        v = []
        for i in range(N):
            fresh(); n = f"open{more}-{i}"; T = now() + BASE * 1000; A = Script(a); B = Script(b, []); A.at(T); A.add(f"addmany\t{more}\tnew", f"count\t{LOGINS + 1 + more}\t30"); t = T + 6000 + more * 20; A.at(t + 45000)
            # b's app is there, locked and linked, for as long each time: what it was doing decides much of it.
            B.l = ["wait\tlocked\t10"]; B.at(t); B.add(*OPEN[1:5]); B.note("u", "wait\tunlocked\t30"); B.note("c", f"count\t{LOGINS + 1 + more}\t40"); pa, pb = both(A, B, n); end(pb, 200); pa.m.sh(f"kill -TERM $(cat {pa.pidfile})", must=False); end(pa, 5); g = B.read(n + "-b"); v.append(g["c"] - g["u"] if g["c"] and g["u"] else None)
        say(f"opened with {more} behind, until all is there", v)
def files():
    for kb in [int(x) for x in os.environ.get("KB", "1000,10000").split(",")]:
        fresh(); size = kb * 1000; each = float(os.environ.get("EACH", 12 + size / 3e5)); T = now() + BASE * 1000; S = {w: Script(m) for w, m in M.items()}
        for m in M.values(): m.sh(f"mkdir -p {m.dir}/run; for i in $(seq 0 {N - 1}); do head -c {size} /dev/urandom > {m.dir}/run/f{kb}-$i.bin; done")
        for i in range(N):
            w, o = ("ab", "ba")[i % 2]; t = T + i * each * 1000; S[w].at(t - 1500); S[w].add(f"give\t{M[w].dir}/run/f{kb}-{i}.bin"); S[w].at(t); S[w].note(f"p{i}", "press\tSave\t3"); S[o].at(t - 300); S[o].note(f"s{i}", f"whole\tf{kb}-{i}.bin\t{size}\t{each - 2.5}")
        for s in S.values(): s.at(T + N * each * 1000)
        trace(True); d = {w: dropped(m) for w, m in M.items()}; g = {}; [g.update(x) for x in finish(*both(S["a"], S["b"], f"file{kb}"), S["a"], S["b"], f"file{kb}")]; d = {w: dropped(m) - d[w] for w, m in M.items()}; print(f'     thrown away at the full socket: {d}', flush=True); v = [g[f"s{i}"] - g[f"p{i}"] if g[f"s{i}"] and g[f"p{i}"] else None for i in range(N)]; say(f"a file of {kb} KB, added to open there", v); trace(False); keep(f"file{kb}", v, 0, pressed=[g[f"p{i}"] for i in range(N)])

# ---- the traveller. Seconds from the first save: what happens to the mover, and until when.
STEPS = [(0, "at home"), (20, "another address"), (50, "UDP blocked"), (80, "UDP again"), (110, "the relay cut"), (140, "the relay again"), (170, "no network for 30 s"), (200, "the network again"), (230, "home again"), (260, "")]
# STEPS=udp: UDP blocked while nothing else has changed yet, and again at the other address.
if os.environ.get("STEPS") == "udp": STEPS = [(0, "at home"), (20, "UDP blocked at home"), (50, "UDP again at home"), (80, "another address, after UDP"), (110, "UDP blocked there"), (140, "UDP again there"), (170, "home again from there"), (200, "")]
def travel():
    for i in range(FIRST, FIRST + N):
        fresh(); mover = os.environ.get("MOVER") or "ab"[i % 2]; m = M[mover]; T = now() + BASE * 1000; S = {w: Script(x) for w, x in M.items()}; saver, other = ("a", "b") if (i // 2) % 2 == 0 else ("b", "a"); n = STEPS[-1][0] // 2; name = f"travel{i}"
        for k in range(n):
            h, p = f"t{k}.example", f"Test-{k}!way"; S[saver].at(T + k * 2000); S[saver].add(*form(h, p)); S[saver].note(f"p{k}", "press\tSave\t25"); S[other].note(f"s{k}", f"seen\t{h}\t{p}\t{170 if k == 0 else 170 + 2 * (n - k)}")
        for s in S.values(): s.note("all", f"count\t{LOGINS + 1 + n}\t60"); s.at(T + (n * 2 + 5) * 1000)
        S[saver].at(T + (n * 2 + 150) * 1000)   # it stays open until the other has it all, two and a half minutes at most
        if place != "here": tunnel(m)
        trace(True); ps = both(S["a"], S["b"], name); marks = []
        for s, what in STEPS[1:-1]:
            time.sleep(max(0, (T + s * 1000 - now()) / 1000)); marks.append((s, now() - T))
            do = {"another address": lambda: move(m, 3), "UDP blocked": lambda: udp(m, False), "UDP again": lambda: udp(m, True), "the relay cut": lambda: relay(m, False), "the relay again": lambda: relay(m, True), "no network for 30 s": lambda: gone(m, False), "the network again": lambda: gone(m, True), "home again": lambda: move(m, 2)}
            next(f for k, f in do.items() if what.startswith(k))()
        p, q = ps if saver == "a" else ps[::-1]; end(q, 230); time.sleep(3); p.m.sh(f"kill -TERM $(cat {p.pidfile})", must=False)
        g = {}; x = finish(*ps, S["a"], S["b"], name); trace(False); every = [y["all"] is not None for y in x]; [g.update(y) for y in x]; P = [g[f"p{k}"] for k in range(n)]; Q = [g[f"s{k}"] for k in range(n)]; lost = sum(q is None for q in Q)
        keep(name, [None if x is None or y is None else y - x for x, y in zip(P, Q)], float(os.environ.get("KEEP", 45000)), start=T, moves=marks, mover=mover, saver=saver)
        print(f"     {way} round {i}: {mover} moves, {saver} saves: {n - lost} of {n} came, both have exactly {LOGINS + 1 + n}: {every}", flush=True)
        # How long after its form was filled in (the line's time) a Save could not be pressed, for a save before it was still under way.
        G = [x for x in rows(M[saver], f"{name}-{saver}") if x[3].startswith("ok   ")]; grey = [int(y[3].split("from=")[1].split()[0]) - M[saver].off - x[2] for x, y in zip(G, G[1:]) if "from=" in y[3]]
        if any(x > 300 for x in grey): print(f"     Save was grey: {[round(x) for x in grey if x > 300]} ms", flush=True)
        # The silence of a step: the longest that a login took which was saved in it, for that is what the other person waits.
        for (s, what), (e, _) in zip(STEPS, STEPS[1:]):
            d = [None if P[k] is None or Q[k] is None else Q[k] - P[k] for k in range(n) if s <= k * 2 < e]; say(f"traveller, {what}", d, round=i, mover=mover, saver=saver, lost=lost, exact=every, grey=round(max(grey)))
LEGS = [(0, 30, "at home"), (45, 105, "on another machine"), (120, 160, "home again")]
def away():
    """The mover's app is shut, its folder goes to a machine far away and goes on there, and comes back: one device at every moment, never two."""
    for i in range(FIRST, FIRST + N):
        fresh(); mover = os.environ.get("MOVER") or "ab"[i % 2]; fixed = "ba"["ab".index(mover)]; m, f = M[mover], M[fixed]; T = now() + BASE * 1000; saves = (i // 2) % 2 == 0; name = f"away{i}"; F = Script(f)
        # The one that stays saves all the time, or the mover while it is open.
        K = [2 * k for k in range(78) if saves or any(s + 8 <= 2 * k <= e - 6 for s, e, _ in LEGS)]; login = lambda t: (f"w{t}.example", f"Test-{t}!far")
        for t in K:
            h, p = login(t)
            if saves: F.at(T + t * 1000); F.add(*form(h, p)); F.note(f"p{t}", "press\tSave\t25")
            else: F.note(f"s{t}", f"seen\t{h}\t{p}\t90")
        F.note("all", f"count\t{LOGINS + 1 + len(K)}\t60"); F.at(T + 170000); pf = walk(f, f"{f.dir}/{fixed}", f"{name}-{fixed}", F.text()); G = {}; U = []; wrong = []
        for j, (s, e, what) in enumerate(LEGS):
            x = c if j == 1 else m
            if j:
                y = m if j == 1 else c; tar = subprocess.run(y.argv(f"tar -C {y.dir} -czhf - {mover}"), capture_output=True, check=True).stdout; y.sh(f"rm -rf {y.dir}/{mover}"); x.sh(f"mkdir -p {x.dir}/run; rm -rf {x.dir}/{mover}"); subprocess.run(x.argv(f"tar -C {x.dir} -xzf -"), input=tar, check=True); late = now() - T - s * 1000
                if late > 0: print(f"     the folder came {late} ms late", flush=True)
            L = Script(x)
            if j: L.l.insert(0, f"at\t{int(T + s * 1000 + x.off)}")
            L.names["u"] = len(L.l) - 1
            for t in [t for t in K if (LEGS[j - 1][1] - 6 if j else -1) < t <= e - 6]:
                h, p = login(t)
                if saves: L.note(f"s{t}", f"seen\t{h}\t{p}\t25")
                else: L.at(T + t * 1000); L.add(*form(h, p)); L.note(f"p{t}", "press\tSave\t25")
            if j == 2: L.note("all", f"count\t{LOGINS + 1 + len(K)}\t60")
            L.at(T + e * 1000); q = walk(x, f"{x.dir}/{mover}", f"{name}-{mover}{j}", L.text()); end(q, 200); g = L.read(f"{name}-{mover}{j}"); U.append(g.pop("u")); end_all = g.pop("all", None); G.update(g); wrong += L.wrong
        end(pf, 60); g = F.read(f"{name}-{fixed}"); exact = [g.pop("all") is not None, end_all is not None]; G.update(g); wrong += F.wrong; lost = sum(G[f"s{t}"] is None for t in K)
        if wrong: print("     wrong:", len(wrong), wrong[:4], flush=True)
        print(f"     {way} round {i}: {mover} moves, {'the other' if saves else 'it'} saves: {len(K) - lost} of {len(K)} came, both have exactly {LOGINS + 1 + len(K)}: {exact}", flush=True)
        for j, (s, e, what) in enumerate(LEGS):
            u = U[j] or 0; mine = [t for t in K if (LEGS[j - 1][1] - 6 if j else -1) < t <= e - 6]; P = {t: G[f"p{t}"] for t in mine}; Q = {t: G[f"s{t}"] for t in mine}; d = {True: [], False: []}
            for t in mine: before = bool(P[t] and P[t] < u); d[before].append(None if P[t] is None or Q[t] is None else Q[t] - max(P[t], u))
            for before in (True, False):
                if d[before]: say(f"away, {what}" + (", saved while it was shut or locked: from its opening" if before else ""), d[before], round=i, mover=mover, saver=fixed if saves else mover, lost=lost, exact=exact)

# ---- as people have it: every step once, over the relays that people get, for our app (people) and for the released app's engine (released: Released.kt, in TOOLS/released)
def carried(t0, t1, w="b"):
    """Which way a step took: what this device's packets carried in that time, in KB. The two libraries' direct ways are both UDP to the other's address."""
    m = {"a": a, "b": b, "c": c}[w]; o = subprocess.run(m.argv(f"tcpdump -nr /dev/shm/trav-{m.name}.pcap -tt 2>/dev/null"), capture_output=True, text=True).stdout; n = {}
    for l in o.splitlines():
        p = l.split()
        if len(p) < 5 or p[1] != "IP" or "length " not in l or not t0 - 50 <= float(p[0]) * 1000 - m.off <= t1 + 50: continue
        away = (p[4].rstrip(":") if p[2].startswith("10.78") else p[2]).split("."); ip = ".".join(away[:4]); k = "direct" if "UDP" in l and ip in PEERS else "udp other" if "UDP" in l else "iroh relay" if ip in RELAYS else "tailcat relay"
        n[k] = n.get(k, 0) + int(l.rsplit("length ", 1)[1].split()[0].rstrip(":"))
    return {k: round(x / 1000) for k, x in sorted(n.items(), key=lambda x: -x[1]) if x >= 1000}
def step(what, t0, t1, w="b", **more):
    ms = None if t0 is None or t1 is None else t1 - t0; say(what, [ms], carried=carried(t0, t1, w) if ms is not None else None, **more); print("       ", carried(t0, t1, w) if ms is not None else "", more or "", flush=True)
def whole_trace(on):
    for m in (a, b, c): m.sh(f"cat {m.dir}/dump.pid 2>/dev/null | xargs -r kill 2>/dev/null; rm -f {m.dir}/dump.pid; sleep .2; " + (f"(ip netns exec {m.ns} tcpdump -Z root -U -ni in0 -s 100 -w /dev/shm/trav-{m.name}.pcap >/dev/null 2>&1 & echo $! > {m.dir}/dump.pid)" if on else ":"), must=False)
def known():
    global RELAYS, PEERS
    import socket
    RELAYS = {socket.gethostbyname(h) for h in HOSTS}; PEERS = {m.pub for m in (a, b, c, r)}
class Rel:
    """The released app's engine on a machine, asked line by line."""
    def __init__(s, m):
        s.m = m; s.p = subprocess.Popen(m.argv(f"cd {m.dir}/released; exec ip netns exec {m.ns} env -u JAVA_TOOL_OPTIONS jre/bin/java -Djna.library.path=libs -cp released.jar:jna-5.17.0.jar Released {m.name.upper()}"), stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=open(new / f"released-{m.name}.log", "ab"), text=True, start_new_session=True); kids.append(s.p); s.hear()
    def hear(s):
        while True:
            l = s.p.stdout.readline()
            if not l: raise SystemExit(f"far: the released engine on {s.m.name} went away")
            if (t := l.rsplit("@", 1)[-1].strip()).isdigit() and len(t) == 13: s.at = int(t) - s.m.off; print(f"        {s.m.name}: {l.strip()[:110]}", flush=True); return l.rsplit(" @", 1)[0]
    def ask(s, *x): s.p.stdin.write("\t".join(map(str, x)) + "\n"); s.p.stdin.flush(); return s.hear()
def together(*fs):
    out = [None] * len(fs); ts = [threading.Thread(target=lambda i=i, f=f: out.__setitem__(i, f())) for i, f in enumerate(fs)]; [t.start() for t in ts]; [t.join() for t in ts]; return out
def released():
    known(); kit = tools / "released"
    for m in (a, b, c):
        if "y" not in m.sh(f"test -s {m.dir}/released/released.jar && echo y", must=False): subprocess.run(m.argv(f"mkdir -p {m.dir}/released; tar -C {m.dir}/released -xzf -"), input=(kit / "kit.tgz").read_bytes(), check=True)
    whole_trace(True); A, B, C = Rel(a), Rel(b), Rel(c); together(*[lambda x=x: (x.ask("auto"), x.ask("address")) for x in (A, B, C)]); time.sleep(3)
    q = A.ask("setup", V); B.ask("scan", q); t = B.at; together(lambda: A.ask("end", 120), lambda: B.ask("end", 120)); step("a vault made on two devices, from the scan", t, max(A.at, B.at))
    size = A.ask("picture", 2048, 1536); t = A.at; B.ask("picture-came", 600); step("the picture that opens it, to the other device", t, B.at, size=int(size.split()[1])); together(lambda: A.ask("keys-done"), lambda: B.ask("keys-done")); time.sleep(3)
    q = A.ask("host", V); time.sleep(3); B.ask("scan", q); t = B.at; x = together(lambda: A.ask("end", 120), lambda: B.ask("end", 120)); step("opened by a code, from the scan", t, max(A.at, B.at), says=x[1]); time.sleep(4)
    A.ask("add", "s1.example", "Test-1!one"); t = A.at; B.ask("has", "s1.example", "Test-1!one", 60); step("a login, saved to seen", t, B.at, says=B.ask("way"))
    for kb in (1000, 3000): A.ask("file", f"f{kb}", kb * 1000); t = A.at; B.ask("has-file", f"f{kb}", 400); step(f"a file of {kb // 1000} MB", t, B.at, says=B.ask("way")); time.sleep(2)
    A.ask("add-code", "otp.example"); B.ask("has", "otp.example", "Test-1!code", 30); time.sleep(3); B.ask("lock"); B.ask("met", 60); B.ask("ready", "otp.example", 30); time.sleep(5); x = B.ask("way"); B.ask("ask", "otp.example"); t = B.at; A.ask("asked", "otp.example", 60); step("a code, asked to shown", t, A.at, says=x)
    A.ask("lock"); time.sleep(3); q = A.ask("add-device", V); time.sleep(3); B.ask("scan", q); q = A.ask("add-second"); time.sleep(3); C.ask("scan", q); t = C.at; x = together(*[lambda y=y: y.ask("end", 120) for y in (A, B, C)]); step("a third device added, from its scan", t, C.at, "c", says=x[2]); [print("       ", y.ask("counts")) for y in (A, B, C)]; whole_trace(False)
def people():
    known(); D = {"a": a, "b": b, "c": c}
    for w, m in D.items(): m.sh(f"rm -rf {m.dir}/run {m.dir}/p{w} {m.dir}/x; mkdir -p {m.dir}/p{w} {m.dir}/x {m.dir}/run; rm -rf /dev/shm/trav-p{w}; mkdir /dev/shm/trav-p{w}; rmdir {m.dir}/p{w}; ln -s /dev/shm/trav-p{w} {m.dir}/p{w}")
    a.write(f"{a.dir}/x/code.json", json.dumps({"type": "add-code", "host": "www.amber.example", "username": "ada@mail.example", "text": "otpauth://totp/amber.example:ada?secret=JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP&issuer=amber.example"}))
    b.write(f"{b.dir}/x/query.json", json.dumps({"type": "query", "host": "www.amber.example"})); b.write(f"{b.dir}/x/used.json", json.dumps({"type": "used", "host": "www.amber.example", "username": "ada@mail.example"}))
    for kb in (1000, 3000): a.sh(f"head -c {kb * 1000} /dev/urandom > {a.dir}/x/f{kb}.bin")
    A, B, C = Script(a, ["wait\tlocked\t10", "rest\t5", "press\tAdd vault", "press\tThis computer, a phone", "press\tContinue", f"type\tVault name\t{V}", f"type\tVault name again\t{V}", "press\tCreate vault", "wait\tshowqr\t30", "rest\t3", "savekey\t/x/pic.png"]), Script(b, ["wait\tlocked\t10"]), Script(c, ["wait\tlocked\t10"])
    B.add("waitfile\t/x/pic.png\t90"); B.note("m0", "drop\t/x/pic.png"); B.note("m1", "wait\temergencyformtrue\t90"); A.note("m2", "wait\temergencyformtrue\t90"); A.add("press\tMake key"); B.add("press\tMake key", "wait\temergencypicture\t30"); B.note("k0", "press\tCoast picture 2\t30")
    A.note("made", "shown\tMade on Mac B\t200"); A.note("k1", "shown\tCheck key\t600"); A.add("savekey\t/x/picture.png", "press\tCheck key", "drop\t/x/picture.png", "wait\tfinished\t60", "shown\tYour vault is ready\t30", "press\tDone", "wait\tunlocked\t30")
    B.add("shown\tWaiting for every device to get this picture\t200", "shown\tCheck key\t600", "shown\tChecked on Mac A\t200", "press\tDone", "wait\tunlocked\t30")
    A.add(*form("www.amber.example", "Test-1!amber")[0:2], "type\t#1\tada@mail.example", "type\t#2\tTest-1!amber", "press\tSave\t9", "count\t1\t9", "rest\t1", "browser\t/x/code.json", "rest\t8", "lock", "wait\tlocked\t9"); B.add("count\t1\t60", "rest\t8", "lock", "wait\tlocked\t9")
    A.add("rest\t4", "press\tUnlock", "wait\tnamefalse\t9", f"type\tVault name\t{V}", "press\tUnlock", "wait\thosting\t30", "rest\t1", "savekey\t/x/open.png"); A.note("u2", "wait\tunlocked\t120"); B.add("waitfile\t/x/open.png\t120"); B.note("u0", "drop\t/x/open.png"); B.note("u1", "wait\tunlocked\t120")
    A.add("rest\t8", *form("s1.example", "Test-1!one")); A.note("s0", "press\tSave\t9"); B.note("s1", "seen\ts1.example\tTest-1!one\t90")
    for kb in (1000, 3000): A.add("rest\t5", f"give\t{a.dir}/x/f{kb}.bin"); A.note(f"f{kb}-0", "press\tSave\t9"); B.note(f"f{kb}-1", f"whole\tf{kb}.bin\t{kb * 1000}\t400"); A.add("nav\tback"); A.note(f"gone{kb}", f"wait\tunlocked\t5")
    # The locked one asks when the open one is at rest; the file before has come by then.
    B.add("rest\t3", "lock", "wait\tlocked\t9", "rest\t15"); B.note("c0", "rest\t0"); B.add("browser\t/x/query.json", "browser\t/x/used.json"); A.note("c1", f"shown\t{MARK}\t500"); A.add("press\tShare\t4", "sleep\t3", "press\tDone\t4")
    A.add("nav\tsettings", "press\tDevices and activity", "press\tAdd device", "wait\tshowqr\t30", "expect\tScan with your other device\t9", "savekey\t/x/other.png", "expect\tNow scan with the new device\t90", "savekey\t/x/new.png", "wait\tunlocked\t120", "rest\t3"); B.add("waitfile\t/x/other.png\t120", "drop\t/x/other.png", "wait\tunlocked\t180", "rest\t3"); C.add(*["waitfile\t/x/new.png\t115"] * 14); C.note("d0", "drop\t/x/new.png"); C.note("d1", "wait\tunlocked\t120"); C.add("rest\t2")
    if os.environ.get("NOUDP"): udp(b, False)   # one of the two is where UDP does not go: only relays are left
    whole_trace(True); ps = [walk(m, f"{m.dir}/p{w}", f"people-{w}", S.text(), "ti", f"{m.dir}/x") for (w, m), S in zip(D.items(), (A, B, C))]
    def carry(name, to):
        for _ in range(14000):
            if "y" in a.sh(f"test -s {a.dir}/x/{name} && echo y", must=False): time.sleep(3); p = subprocess.run(a.argv(f"cat {a.dir}/x/{name}"), capture_output=True).stdout; to.write(f"{to.dir}/x/.{name}", p); to.sh(f"mv {to.dir}/x/.{name} {to.dir}/x/{name}"); return
            if ps[0].poll() is not None: return
            time.sleep(.3)
    for n, to in (("pic.png", b), ("open.png", b), ("other.png", b), ("new.png", c)): carry(n, to)
    for p in ps: end(p, 1500)
    g = {}; [g.update(S.read(f"people-{w}")) for w, S in zip("abc", (A, B, C))]; wrong = [x for S in (A, B, C) for x in S.wrong if "waitfile new.png" not in x]   # a line waits two minutes at most; whole_trace(False)
    if wrong: print("     wrong:", len(wrong), wrong[:8], flush=True)
    late = lambda *k: None if any(g[x] is None for x in k) else max(g[x] for x in k)
    # The picture: from the word that it is made, which goes just before it.
    step("a vault made on two devices, from the scan", g["m0"], late("m1", "m2")); step("the picture that opens it, to the other device", g["made"], g["k1"]); step("opened by a code, from the scan", g["u0"], late("u1", "u2")); step("a login, saved to seen", g["s0"], g["s1"])
    for kb in (1000, 3000): step(f"a file of {kb // 1000} MB", g[f"f{kb}-0"], g[f"f{kb}-1"])
    step("a code, asked to shown", g["c0"], g["c1"]); step("a third device added, from its scan", g["d0"], g["d1"], "c")
    for m, w in zip((a, b, c), "abc"): subprocess.run(m.argv(f"cat /dev/shm/trav-{m.name}.pcap"), stdout=open(new / f"people-{w}.pcap", "wb"))

# ---- a member: a vault on three devices of the owner's is shared once from one of them, and another person's device, on a fourth machine, finds the others
class Follow:
    """Our app with a script that grows while it runs (built with checks/net/members/follow.patch and got.patch); what it says of itself comes with its time. As `Ours` of
    checks/net/members/found.py, on machines far from each other. Its codes go as pictures."""
    def __init__(s, name, m): s.name, s.m, s.runs, s.p = name, m, 0, None
    def text(s): return s.log.read_text(errors="replace").splitlines()
    def start(s):
        s.runs += 1; n = f"m-{s.name}{s.runs}"; s.log = new / f"{n}.log"; s.script = f"{s.m.dir}/run/{n}.txt"; s.n = 1; h = f"/dev/shm/trav-m{s.name}"
        s.m.sh(f"mkdir -p {h} {s.m.dir}/x"); env = f"VULTI_FOLLOW=1"; s.p = walk(s.m, h, n, "wait\tlocked\t9\n", "ti", f"{s.m.dir}/x", more=env, name_=s.name); s.at = None; s.ready(); return s.stamp(s.done()[0])
    def stamp(s, l): return int(l.rsplit("@", 1)[1]) - s.m.off
    def done(s): return [l for l in s.text() if re.match(r"(ok  |FAIL) .*@\d+$", l)]
    def ready(s, secs=60):
        end_ = time.time() + secs
        while len(s.done()) < s.n:
            if s.p.poll() is not None or time.time() > end_: raise SystemExit(f"far: {s.name} stands at line {len(s.done())} of {s.n}: {s.text()[-3:]}")
            time.sleep(.02)
    def do(s, *lines, secs=90, may=False):
        s.m.sh(f"cat >> {s.script}", "".join(l + "\n" for l in lines).encode()); s.n += len(lines); s.ready(secs); d = s.done()[s.n - len(lines):]; bad = [l for l in d if l.startswith("FAIL")]
        if bad and not may: raise SystemExit(f"far: {s.name}: {bad} of {lines}; {[l[:120] for l in s.text()[-3:]]}")
        return d
    def pressed(s, l): return int(l.split("from=")[1].split()[0]) - s.m.off
    def tree(s):
        n = len(s.text()); s.m.sh(f"echo tree >> {s.script}"); end_ = time.time() + 9
        while not any(re.match(r"  .*\]  @\d+$", l) for l in s.text()[n:]) and time.time() < end_: time.sleep(.05)
        return "\n".join(s.text()[n:])
    def states(s): return [(s.stamp(l), l) for l in s.text() if l.startswith("NOW ") and "@" in l]
    def until(s, pattern, secs, since=0):
        end_ = time.time() + secs
        while True:
            last = None
            for t, l in s.states():
                if t <= since: last = (since, l); continue
                if last and re.search(pattern, last[1]): return last[0]
                last = (t, l)
            if last and re.search(pattern, last[1]): return last[0]
            if time.time() > end_: return None
            time.sleep(.05)
    def close(s):
        if s.p and s.p.poll() is None: s.m.sh(f"echo end >> {s.script}"); end(s.p, 20)
        return now()
    def shows(s, to, n):
        s.do(f"savekey\t/x/{n}.png"); png = subprocess.run(s.m.argv(f"cat {s.m.dir}/x/{n}.png"), capture_output=True).stdout; to.m.write(f"{to.m.dir}/x/{n}-in.png", png); return f"drop\t/x/{n}-in.png"
    def unlock(s, to, n): s.do("press\tUnlock", "wait\tnamefalse\t9", f"type\tVault name\t{V}", "press\tUnlock", "wait\thosting\t30", "rest\t1"); l = s.shows(to, n); d = to.do(l); t = to.stamp(d[0]); x = s.do("wait\tunlocked\t60"), to.do("wait\tunlocked\t60"); return t, max(s.stamp(x[0][0]), to.stamp(x[1][0]))
    def login(s, host, word): return s.pressed(s.do("nav\tadd", f"type\t#0\t{host}", "type\t#1\tada", f"type\t#2\t{word}", "press\tSave\t5", f"seen\t{host}\t{word}\t9")[4])
def since(d, pattern, t, secs): return d.until(pattern, secs, t)
def member():
    known(); whole_trace(True); ms = {"A": a, "B": b, "C": c}; r.ns = None; home(r, 4); PUBLIC or r.sh(f"cd {r.dir}; cp net/ca.pem net/root.pem net/area.json ."); r.sh(f"mkdir -p {r.dir}/x {r.dir}/run; cp {ui} {r.dir}/ui")
    for k, m in (*ms.items(), ("Guest", r)): m.sh(f"rm -rf /dev/shm/trav-m{k} {m.dir}/x; mkdir -p {m.dir}/x {m.dir}/run")
    A, B, C = D = [Follow(k, m) for k, m in ms.items()]; G = Follow("Guest", r); [d.start() for d in D]
    A.do("press\tAdd vault", "press\tThis computer and two phones", "press\tContinue", f"type\tVault name\t{V}", f"type\tVault name again\t{V}", "press\tCreate vault"); A.do("wait\tshowqr,setup2\t30", "rest\t4"); t = B.stamp(B.do(A.shows(B, "two"))[0]); A.do("wait\tsetup3\t90", "rest\t3", secs=100); C.do(A.shows(C, "three"))
    for d in D:
        if "emergency" in d.do("wait\tunlocked,emergencyformtrue\t120", secs=130)[-1]: d.do("press\tSaved on my other device", "wait\tunlocked\t20")
    step("a vault made on three devices, from the first scan to the last ready", t, max(d.stamp(d.done()[-1]) for d in D)); time.sleep(3); [d.do("lock", "wait\tlocked\t9") for d in D]; time.sleep(1)
    A.unlock(B, "first"); A.login("cedar.example", "Cedar-1!word"); A.m.write(f"{a.dir}/x/code.json", json.dumps({"type": "add-code", "host": "cedar.example", "username": "ada", "text": "otpauth://totp/cedar.example:ada?secret=JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP&issuer=cedar.example"})); A.do("browser\t/x/code.json", "rest\t3"); [d.close() for d in (B, C)]
    # A alone is there, and shares one login once.
    A.do("openentry\tcedar.example", "press\tShared", "rest\t0.5", "nav\tback"); G.start(); A.do("nav\tsettings", "rest\t0.5"); row = re.findall(r"Sharing, [^\n/]*", A.tree())[0].strip(); A.do(f"press\t{row}", "press\tShow share code", "rest\t4"); t = G.stamp(G.do(A.shows(G, "share"))[0]); A.do("wait\tshareask\t60"); y = A.stamp(A.do("press\tShare")[0]); d = G.do("wait\tfinished,failed\t90", secs=100); step("a login shared with another person, from Share to there", y, G.stamp(d[-1]), "a", says=d[-1].split("@")[0].strip()); G.do("press\tDone"); A.do("wait\tfinished,failed\t60"); A.do("press\tDone", "nav\tback", may=True)
    step("A alone: the member's device is connected to it", y, since(A, r" member=\w+:", y, 90), "a"); [d.start() for d in (B, C)]; [since(d, "kept=1", 0, 90) for d in (B, C)]; time.sleep(2); A.close()
    t, u = B.unlock(C, "second")
    for d, w in ((B, "b"), (C, "c")): step(f"A is closed, B and C opened: the member is with {d.name}", u, x if (x := since(d, r" member=\w+:(given|open)", u, 120)) else None, w)
    time.sleep(3)
    G.do("press\tClear", may=True); G.do("press\tAdd", "press\tLogin"); G.do("press\tShared by A", may=True); x = G.do("type\tSite\telm.example", "type\tUsername\tada", "type\tPassword\tElm-1!word", "press\tSave\t9"); t = G.pressed(x[3]); x = B.do("seen\telm.example\tElm-1!word\t75", may=True); step("a save of the member's, to an owner's device", t, B.stamp(x[0]) if x[0].startswith("ok") else None); time.sleep(2)
    x = B.do("nav\tback", "open\tcedar.example", "press\tEdit", "type\t#2\tCedar-2!new", "press\tSave\t5", may=True); t = B.pressed(x[4]); got = None; e = time.time() + 75
    while got is None and time.time() < e:
        G.do("press\tClear", may=True); q = G.do("type\t#0\tcedar.example", "press\tGet", "gotpassword\tada\tCedar-2!new", may=True); got = G.stamp(q[2]) if q[2].startswith("ok") else None
    step("a change on B, until the member's Get has it (looked for again and again, each look some 0.5 s)", t, got); B.do("nav\tback", may=True); time.sleep(2)
    G.do("press\tClear", may=True); q = G.do("type\t#0\tcedar.example", "press\tGet", "rest\t0.5", "press\tAsk for code\t5", may=True); t = G.pressed(q[3]) if "from=" in q[3] else None; x = B.do("shown\tShare\t75", may=True); ok = x[0].startswith("ok"); step("a code asked by the member, until B shows the question", t, B.stamp(x[0]) if ok else None)
    if ok: t = B.pressed(B.do("press\tShare\t5")[0]); q = G.do("shown\ts left\t30", may=True); print("     the member after Share:", q[0][:100], re.findall(r"\d+ s left", G.tree())[:1], flush=True)
    [d.close() for d in (B, C, G)]; whole_trace(False); unhome(r)

def relmember():
    """The same with the released app's engine on all four."""
    known(); kit = tools / "released"; r.ns = None; home(r, 4)
    for m in (a, b, c, r):
        if "y" not in m.sh(f"test -s {m.dir}/released/released.jar && echo y", must=False): subprocess.run(m.argv(f"mkdir -p {m.dir}/released; tar -C {m.dir}/released -xzf -"), input=(kit / "kit.tgz").read_bytes(), check=True)
    whole_trace(True); A, B, C, G = D = [Rel(m) for m in (a, b, c, r)]; together(*[lambda x=x: (x.ask("auto"), x.ask("address")) for x in D]); time.sleep(3); H = "cedar.example"
    q = A.ask("setup", V, 3); B.ask("scan", q); t = B.at; q = A.ask("setup-third"); time.sleep(3); C.ask("scan", q); together(*[lambda x=x: x.ask("end", 120) for x in (A, B, C)]); step("a vault made on three devices, from the first scan to the last ready", t, max(A.at, B.at, C.at)); [x.ask("lock") for x in (A, B, C)]; time.sleep(2)
    def opens(x, y): q = x.ask("host", V); time.sleep(2); y.ask("scan", q); t = y.at; together(lambda: x.ask("end", 120), lambda: y.ask("end", 120)); return max(x.at, y.at)
    opens(A, B); A.ask("add-code", H, "Cedar-1!word"); time.sleep(3); B.ask("lock"); B.ask("off"); C.ask("off"); A.ask("mark", H); q = A.ask("share"); time.sleep(3); G.ask("join", q); A.ask("yes"); t = A.at; x = together(lambda: G.ask("shared"), lambda: A.ask("shared")); step("a login shared with another person, from Share to there", t, G.at, "a", says=x[0])
    A.ask("connected", "R", 90) ; step("A alone: the member's device is connected to it", t, A.at, "a"); time.sleep(8)
    # As in memberfile, from A and with A alone: it is as far from the member as there.
    A.ask("file", "given", 3000000); time.sleep(3); A.ask("mark-file", "given"); t = A.at; ok = G.ask("member-has-file", 3000000, 600) == "true"; step("a file of 3 MB shared with a member who is there, from Shared until it is whole there", t, G.at if ok else None, "a"); B.ask("auto"); C.ask("auto"); time.sleep(20); A.ask("lock"); A.ask("off"); t = opens(B, C)
    for x, w in ((B, "b"), (C, "c")): ok = x.ask("connected", "R", 120).startswith("true"); step(f"A is closed, B and C opened: the member is with {x.m.name.upper()}", t, x.at if ok else None, w)
    time.sleep(3); G.ask("save", "elm.example", "Elm-1!word"); t = G.at; ok = B.ask("has", "elm.example", "Elm-1!word", 75) == "true"; step("a save of the member's, to an owner's device", t, B.at if ok else None); time.sleep(2)
    B.ask("change", H, "Cedar-2!new"); t = B.at; ok = G.ask("gets", H, "Cedar-2!new", 75) == "true"; step("a change on B, until the member's Get has it", t, G.at if ok else None); time.sleep(2)
    G.ask("member-asks", H); t = G.at; ok = B.ask("member-asked", 75) == "true"; step("a code asked by the member, until B shows the question", t, B.at if ok else None); whole_trace(False); unhome(r)

def memberfile():
    """A file of 3 MB that an owner shares with a member who is there: until it lies whole on the member's device. The owner's other devices are closed."""
    known(); whole_trace(True); r.ns = None; home(r, 4); PUBLIC or r.sh(f"cd {r.dir}; cp net/ca.pem net/root.pem net/area.json ."); r.sh(f"mkdir -p {r.dir}/x {r.dir}/run; cp {ui} {r.dir}/ui"); ms = {"A": a, "B": b, "C": c}; H = "cedar.example"
    for k, m in (*ms.items(), ("Guest", r)): m.sh(f"rm -rf /dev/shm/trav-m{k} {m.dir}/x; mkdir -p {m.dir}/x {m.dir}/run")
    A, B, C = D = [Follow(k, m) for k, m in ms.items()]; G = Follow("Guest", r); [d.start() for d in D]; made3(A, B, C); A.unlock(B, "first"); A.login(H, "Cedar-1!word"); [d.close() for d in (B, C)]
    A.do(f"openentry\t{H}", "press\tShared", "rest\t0.5", "nav\tback"); G.start(); A.do("nav\tsettings", "rest\t0.5"); row = re.findall(r"Sharing, [^\n/]*", A.tree())[0].strip(); A.do(f"press\t{row}", "press\tShow share code", "rest\t4"); G.do(A.shows(G, "share")); A.do("wait\tshareask\t60", "press\tShare"); G.do("wait\tfinished,failed\t90", "press\tDone", secs=100); A.do("wait\tfinished,failed\t60"); A.do("press\tDone", "nav\tback", may=True); since(A, r" member=\w+:", 0, 90); time.sleep(8)
    size = 3000000; a.sh(f"head -c {size} /dev/urandom > {a.dir}/x/given0.bin"); A.do(f"give\t{a.dir}/x/given0.bin", "press\tSave\t9", f"whole\tgiven0.bin\t{size}\t20", "nav\tback", "press\tFiles", "rest\t0.5"); row = re.findall(r"given0, BIN[^\n]*?MB", A.tree())[0]; blobs = pathlib.Path("/dev/shm/trav-mGuest/member/blobs"); had = set(blobs.iterdir()) if blobs.exists() else set()
    A.do(f"press\t{row}", "rest\t0.5"); t = A.pressed(A.do("press\tShared\t5")[0]); got = None; e = time.time() + 600
    while got is None and time.time() < e:
        for f in (set(blobs.iterdir()) if blobs.exists() else set()) - had:
            try: got = now() if f.stat().st_size >= size else None
            except FileNotFoundError: pass
        time.sleep(.01)
    step("a file of 3 MB shared with a member who is there, from Shared until it is whole there", t, got, "a"); [d.close() for d in (A, G)]; whole_trace(False); unhome(r)
class Bot:
    """An agent as another person's device: `vulti-agent`, ours or the released one (TOOLS/agent-ours, TOOLS/agent-26.9), on the desk's machine behind a router of its own. Its times are the desk's."""
    def __init__(s, which): s.which = which; s.n = 0; s.dir = f"{r.dir}/bot"; s.log = new / "bot.log"; r.sh(f"rm -rf {s.dir}")
    def argv(s, *a):
        run = [str(tools / "agent-ours/vulti-agent")] if s.which == "ours" else [f"{r.dir}/released/jre/bin/java", "-Xmx300m", f"-Djna.library.path={tools}/agent-26.9", "-cp", ":".join(f"{tools}/agent-26.9/{x}" for x in ("agent.jar", "jna.jar", "jmdns.jar", "slf4j.jar", "res")), "com.vulti.desktop.agent.AgentMainKt"]
        return ["ip", "netns", "exec", r.ns, "env", "-u", "JAVA_TOOL_OPTIONS", "LC_ALL=C.UTF-8", "SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt", *run, "--dir", s.dir, "--name", "Robot", *a]
    def join(s, code): s.j = start(s.argv("join", code), new / "bot-join.log")
    def joined(s):
        ok = s.j.wait(120) == 0; t = now(); s.p = subprocess.Popen(s.argv("mcp"), stdin=subprocess.PIPE, stdout=open(s.log, "wb"), stderr=open(new / "bot.err", "wb"), start_new_session=True); kids.append(s.p)
        s.ask("initialize", {"protocolVersion": "2024-11-05", "capabilities": {}, "clientInfo": {"name": "t", "version": "1"}}); return t if ok else None
    def ask(s, method, params, secs=90):
        s.n += 1; i = s.n; s.p.stdin.write((json.dumps({"jsonrpc": "2.0", "id": i, "method": method, "params": params}) + "\n").encode()); s.p.stdin.flush(); e = time.time() + secs
        while time.time() < e:
            for l in s.log.read_text(errors="replace").splitlines():
                try: x = json.loads(l)
                except ValueError: continue
                if x.get("id") == i: return x.get("result", x)
            time.sleep(.01)
        return {}
    def tool(s, name, secs=90, **a): return " ".join(x.get("text", "") for x in s.ask("tools/call", {"name": name, "arguments": a}, secs).get("content", []))
    def code(s, host): s.got = None; threading.Thread(target=lambda: setattr(s, "got", (s.tool("vulti_need_code", 90, site=host, username="ada", wait_seconds=50), now())), daemon=True).start(); return now()
def agent():
    """Our agent at a vault of ours on three devices, shared once from A; then A is closed, and B and C are opened."""
    known(); whole_trace(True); r.ns = None; home(r, 4); ms = {"A": a, "B": b, "C": c}; H = "cedar.example"
    for k, m in ms.items(): m.sh(f"rm -rf /dev/shm/trav-m{k} {m.dir}/x; mkdir -p {m.dir}/x {m.dir}/run")
    A, B, C = D = [Follow(k, m) for k, m in ms.items()]; [d.start() for d in D]; G = Bot("ours"); made3(A, B, C); A.unlock(B, "first"); A.login(H, "Cedar-1!word"); coded(A, H); [d.close() for d in (B, C)]
    A.do(f"openentry\t{H}", "press\tShared", "rest\t0.5", "nav\tback", "nav\tsettings", "rest\t0.5"); row = re.findall(r"Sharing, [^\n/]*", A.tree())[0].strip(); A.do(f"press\t{row}", "press\tShow share code", "rest\t4", f"savecode\t{a.dir}/x/share.txt"); G.join(a.sh(f"cat {a.dir}/x/share.txt").strip()); A.do("wait\tshareask\t60"); y = A.stamp(A.do("press\tShare")[0]); t = G.joined()
    step("a login shared with an agent, from Share to there", y, t, "a", says=f"it lists it: {H in G.tool('vulti_list')}"); A.do("wait\tfinished,failed\t60"); A.do("press\tDone", "nav\tback", may=True); since(A, r" member=\w+:", y, 90); [d.start() for d in (B, C)]; [since(d, "kept=1", 0, 90) for d in (B, C)]; time.sleep(2); A.close(); t, u = B.unlock(C, "second")
    for d, w in ((B, "b"), (C, "c")): step(f"A is closed, B and C opened: the agent is with {d.name}", u, x if (x := since(d, r" member=\w+:(given|open)", u, 120)) else None, w)
    time.sleep(3); t = now(); G.tool("vulti_add", site="elm.example", username="ada", password="Elm-1!word"); x = B.do("seen\telm.example\tElm-1!word\t75", may=True); step("a save of the agent's, to an owner's device", t, B.stamp(x[0]) if x[0].startswith("ok") else None); time.sleep(2)
    t = G.code(H); x = B.do("shown\tShare\t75", may=True); ok = x[0].startswith("ok"); step("a code asked by the agent, until B shows the question", t, B.stamp(x[0]) if ok else None)
    if ok: t = B.pressed(B.do("press\tShare\t5")[0]); time.sleep(6); step("from the owner's Share until the agent has the code", t, G.got[1] if G.got and re.search(r"\b\d{6}\b", G.got[0]) else None)
    [d.close() for d in (B, C)]; whole_trace(False); unhome(r)
def made3(A, B, C):
    A.do("press\tAdd vault", "press\tThis computer and two phones", "press\tContinue", f"type\tVault name\t{V}", f"type\tVault name again\t{V}", "press\tCreate vault"); A.do("wait\tshowqr,setup2\t30", "rest\t4"); B.do(A.shows(B, "two")); A.do("wait\tsetup3\t90", "rest\t3", secs=100); C.do(A.shows(C, "three"))
    for d in (A, B, C):
        if "emergency" in d.do("wait\tunlocked,emergencyformtrue\t120", secs=130)[-1]: d.do("press\tSaved on my other device", "wait\tunlocked\t20")
    time.sleep(3); [d.do("lock", "wait\tlocked\t9") for d in (A, B, C)]; time.sleep(1)
def coded(A, host): A.m.write(f"{A.m.dir}/x/code.json", json.dumps({"type": "add-code", "host": host, "username": "ada", "text": f"otpauth://totp/{host}:ada?secret=JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP&issuer={host}"})); A.do("browser\t/x/code.json", "rest\t3")
def relagent():
    """The released agent at a vault of the released app's engine, the same steps."""
    known(); kit = tools / "released"; r.ns = None; home(r, 4); H = "cedar.example"
    for m in (a, b, c, r):
        if "y" not in m.sh(f"test -s {m.dir}/released/released.jar && echo y", must=False): subprocess.run(m.argv(f"mkdir -p {m.dir}/released; tar -C {m.dir}/released -xzf -"), input=(kit / "kit.tgz").read_bytes(), check=True)
    whole_trace(True); A, B, C = D = [Rel(m) for m in (a, b, c)]; G = Bot("26.9"); together(*[lambda x=x: (x.ask("auto"), x.ask("address")) for x in D]); time.sleep(3)
    q = A.ask("setup", V, 3); B.ask("scan", q); q = A.ask("setup-third"); time.sleep(3); C.ask("scan", q); together(*[lambda x=x: x.ask("end", 120) for x in D]); [x.ask("lock") for x in D]; time.sleep(2)
    def opens(x, y): q = x.ask("host", V); time.sleep(2); y.ask("scan", q); together(lambda: x.ask("end", 120), lambda: y.ask("end", 120)); return max(x.at, y.at)
    opens(A, B); A.ask("add-code", H, "Cedar-1!word"); time.sleep(3); B.ask("lock"); B.ask("off"); C.ask("off"); A.ask("mark", H); q = A.ask("share"); time.sleep(1); G.join(q); A.ask("yes"); y = A.at; t = G.joined(); step("a login shared with an agent, from Share to there", y, t, "a", says=f"it lists it: {H in G.tool('vulti_list')}"); A.ask("shared"); A.ask("connected", "Robot", 90); B.ask("auto"); C.ask("auto"); time.sleep(20); A.ask("lock"); A.ask("off"); t = opens(B, C)
    for x, w in ((B, "b"), (C, "c")): ok = x.ask("connected", "Robot", 120).startswith("true"); step(f"A is closed, B and C opened: the agent is with {x.m.name.upper()}", t, x.at if ok else None, w)
    time.sleep(3); t = now(); G.tool("vulti_add", site="elm.example", username="ada", password="Elm-1!word"); ok = B.ask("has", "elm.example", "Elm-1!word", 75) == "true"; step("a save of the agent's, to an owner's device", t, B.at if ok else None); time.sleep(2)
    t = G.code(H); ok = B.ask("member-asked", 75) == "true"; step("a code asked by the agent, until B shows the question", t, B.at if ok else None)
    if ok: B.ask("give", H); t = B.at; time.sleep(6); step("from the owner's Share until the agent has the code", t, G.got[1] if G.got and re.search(r"\b\d{6}\b", G.got[0]) else None)
    whole_trace(False); unhome(r)

def apart():
    """One is opened APART seconds (20) after the other, by turns: from its opening until a login saved while it was closed is there, then a save, 3 MB and a code, and which way each took."""
    known(); wait = float(os.environ.get("APART", 20)) * 1000
    for i in range(N):
        fresh(); n = f"apart{i}"; late, first = "ba"[i % 2], "ab"[i % 2]; T = now() + 9000; S = {first: Script(M[first]), late: Script(M[late], ["wait\tlocked\t10"])}; F, L = S[first], S[late]; t = T + wait
        F.at(T + 2000); F.add(*form("before.example", "Test-1!before"), "press\tSave\t3"); L.at(t); L.add(*OPEN[1:5]); L.note("open", "wait\tunlocked\t30"); L.note("has", "seen\tbefore.example\tTest-1!before\t60")
        t += 20000; F.at(t - 1500); F.add(*form("s1.example", "Test-1!one")); F.at(t); F.note("s0", "press\tSave\t3"); L.at(t - 300); L.note("s1", "seen\ts1.example\tTest-1!one\t15")
        M[first].sh(f"head -c 3000000 /dev/urandom > {M[first].dir}/run/apart.bin"); t += 20000; F.at(t - 1500); F.add(f"give\t{M[first].dir}/run/apart.bin"); F.at(t); F.note("f0", "press\tSave\t3"); L.at(t - 300); L.note("f1", "whole\tapart.bin\t3000000\t100"); F.at(t + 20000); F.add("nav\tback")
        t += 110000 if os.environ.get("SLOW") else 30000; B, A = S["b"], S["a"]; B.at(t); B.add("lock", "wait\tlocked\t9"); B.at(t + 15000); B.note("c0", "rest\t0"); B.add("browser\t/x/query.json", "browser\t/x/used.json"); A.at(t + 14700); A.note("c1", f"shown\t{MARK}\t60"); A.add("press\tShare\t4", "sleep\t3", "press\tDone\t2"); [x.at(t + 25000) for x in S.values()]
        whole_trace(True); g = {}; [g.update(x) for x in finish(*both(A, B, n), A, B, n)]; x = f"{late} opened {wait / 1000:.0f} s after {first}: "
        if F.wrong or L.wrong: print("     wrong:", (F.wrong + L.wrong)[:6], flush=True)
        step(x + "until what was saved before is there", g["open"], g["has"], late); step(x + "a login, saved to seen", g["s0"], g["s1"], late); step(x + "a file of 3 MB", g["f0"], g["f1"], late); step(x + "a code, asked to shown", g["c0"], g["c1"], "b"); whole_trace(False)

def stop(*_):
    if 'M' in globals() and all(hasattr(m, 'ns') for m in M.values()): trace(False)
    for p in reversed(kids):
        if getattr(p, "m", None) and p.poll() is None: p.m.sh(f"kill -9 $(cat {p.pidfile})", must=False)
    if os.environ.get("RMEM") and place != "here": [room(m, True) for m in (globals().get("a"), globals().get("b")) if m]
    # The end of ssh ends nothing over there.
    if hasattr(globals().get("r"), "run"): r.sh(f"kill $(cat {r.dir}/relays.pid)", must=False)
    if globals().get("c") and place != "here":
        for m in (a, b): untunnel(m)
    for m in (globals().get("a"), globals().get("b"), globals().get("c")):
        if m: unhome(m)
    for p in reversed(kids):
        if p.poll() is None:
            try: os.killpg(p.pid, signal.SIGTERM); p.wait(3)
            except Exception:
                try: os.killpg(p.pid, signal.SIGKILL)
                except ProcessLookupError: pass
for x in (signal.SIGTERM, signal.SIGHUP): signal.signal(x, lambda *_: sys.exit(1))
try:
    world(); print(f"far: {place}, {way}; the clocks of a and b are {a.off:.1f} and {b.off:.1f} ms before the desk's, sure to {a.sure:.1f} and {b.sure:.1f} ms; load {os.getloadavg()[0]:.1f}; there and back a-b {trip(a, b.pub)}, a-relay {trip(a, r.pub)}, b-relay {trip(b, r.pub)} ms", flush=True)
    if part not in ("vault", "people", "released", "member", "relmember", "agent", "relagent", "memberfile") and not all(m.sh(f"test -d {m.dir}/vault && echo y", must=False) for m in (a, b)): make()
    {"vault": make, "save": saves, "code": codes, "open": opened, "file": files, "beside": lambda: codes(True), "after": after, "people": people, "apart": apart, "released": released, "member": member, "relmember": relmember, "memberfile": memberfile, "agent": agent, "relagent": relagent, "travel": travel, "away": away}[part]()
finally: stop()
