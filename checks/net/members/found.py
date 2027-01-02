"""found.py NEW_FOLDER OWNERS GUEST NET [CASE ...]: a vault on several devices is shared once, by a code, from ONE of them. Does the other person's device (or bot) come to every
other device of the vault by itself, and do they know it? Whole apps, each in a network namespace of its own on this machine; test vaults alone; nothing leaves it. Needs root, iproute2, segno.

OWNERS: a letter each, `o` our app, `r` the released 26.9 (fleet.sh): `ooo` three of ours, `rr` two released ones, `oor` mixed. GUEST: `o`, `r`, `a`, the released vulti-agent (agent269.sh), or `b`, ours (harness-agent-net/build.sh).
NET: lan, one network with multicast and the relay; far, no network in common and no way between two but the relay (tailcat's, iroh's, or both by LIBS=t, i, ti); direct, as far, but packets go between them.
APP, FLEET, AGENT, OURS, TOOLS: our program (built with follow.patch and got.patch), the folders of fleet.sh and agent269.sh, one with our agent as `vulti-agent`, and one with tailcat-peer and iroh-relay.
One line for each thing waited for: its name, ok or WRONG, seconds. Exit 1 if one was WRONG."""
import hashlib, base64, json, os, pathlib, re, shutil, signal, subprocess, sys, time
import segno
if os.environ.get("INSIDE") != "1":
    os.environ["INSIDE"] = "1"; os.execvp("unshare", ["unshare", "-m", "--propagation", "private", sys.executable, *sys.argv])
# Killed, it ends its apps too: one left over would read the next run's scripts.
signal.signal(signal.SIGTERM, lambda *_: sys.exit("killed"))
new, owners, guest, net = pathlib.Path(sys.argv[1]).absolute(), sys.argv[2], sys.argv[3], sys.argv[4]; cases = sys.argv[5:] or ["found"]
env = os.environ; APP, FLEET, AGENT, TOOLS = (pathlib.Path(env.get(k, d)) for k, d in (("APP", "app"), ("FLEET", "fleet"), ("AGENT", "agent"), ("TOOLS", "tools"))); AGENTS = ("a", "b"); AGENT = pathlib.Path(env.get("OURS", "ours")) if sys.argv[3] == "b" else AGENT; LIBS = env.get("LIBS", "t")
V = "blood test members"; HOSTS = [f"{n}.relay.n0.iroh.link" for n in ("use1-1", "usw1-1", "euc1-1", "aps1-1")]; RELAY = "198.51.100.250"; new.mkdir(parents=True); x = new / "x"; x.mkdir(); kids, wrong, began = [], 0, time.time()
def sh(*a, **k): return subprocess.run([str(y) for y in a], check=True, capture_output=True, text=True, **k).stdout
def start(c, **k): p = subprocess.Popen([str(y) for y in c], start_new_session=True, **k); kids.append(p); return p
def stop():
    for sig in (signal.SIGTERM, signal.SIGKILL):
        for p in reversed(kids):
            if p.poll() is None:
                try: os.killpg(p.pid, sig)
                except ProcessLookupError: pass
        time.sleep(.5)
def say(what, ok, secs=None):
    global wrong
    wrong += not ok; print(f"{owners}-{guest} {net}{'' if net == 'lan' else ' ' + LIBS}\t{what}\t{'ok' if ok else 'WRONG'}\t{'' if secs is None else f'{secs:.2f}'}", flush=True); return ok
class Place:
    """A network namespace, its one end in the middle."""
    def __init__(s, k): s.p = start(["unshare", "-n", "sleep", "100000"]); s.k = k
    def run(s, *a): return sh("nsenter", "-t", s.p.pid, "-n", *a)
    def into(s, c): return ["nsenter", "-t", str(s.p.pid), "-n", *c]
def network():
    mid = Place(0); far = Place(99); all_ = [Place(i + 1) for i in range(len(owners) + 2)]; time.sleep(.3); mid.run("ip", "link", "set", "lo", "up"); far.run("ip", "link", "set", "lo", "up")
    # The relays' own place, behind the middle: .249 is the middle's end.
    mid.run("ip", "link", "add", "relays", "type", "veth", "peer", "name", "eth0", "netns", str(far.p.pid)); mid.run("ip", "addr", "add", "198.51.100.249/29", "dev", "relays"); mid.run("ip", "link", "set", "relays", "up")
    for i in range(5): far.run("ip", "addr", "add", f"198.51.100.{250 + i}/29", "dev", "eth0")
    far.run("ip", "link", "set", "eth0", "up"); far.run("ip", "route", "add", "default", "via", "198.51.100.249")
    if net == "lan": mid.run("ip", "link", "add", "br0", "type", "bridge", "mcast_snooping", "0"); mid.run("ip", "addr", "add", "192.168.7.1/24", "dev", "br0"); mid.run("ip", "link", "set", "br0", "up")
    mid.run("sh", "-c", "echo 1 > /proc/sys/net/ipv4/ip_forward")
    # Far: between two devices nothing goes through but by a relay.
    if net == "far":
        for c in ("add table ip q", "add chain ip q f { type filter hook forward priority 0; policy drop; }", 'add rule ip q f iifname "relays" accept', 'add rule ip q f oifname "relays" accept'): mid.run("nft", c)
    for p in all_:
        k = p.k; mid.run("ip", "link", "add", f"v{k}", "type", "veth", "peer", "name", "eth0", "netns", str(p.p.pid)); p.run("ip", "link", "set", "lo", "up")
        own, via = (f"192.168.7.{k + 1}/24", "192.168.7.1") if net == "lan" else (f"10.{k}.0.2/24", f"10.{k}.0.1")
        if net == "lan": mid.run("ip", "link", "set", f"v{k}", "master", "br0")
        else: mid.run("ip", "addr", "add", via + "/24", "dev", f"v{k}")
        mid.run("ip", "link", "set", f"v{k}", "up"); p.run("ip", "addr", "add", own, "dev", "eth0"); p.run("ip", "link", "set", "eth0", "up"); p.run("ip", "route", "add", "default", "via", via)
    k = new / "net"; k.mkdir()
    peer = start(far.into([TOOLS / "tailcat-peer", "serve", "-file", k / "real.json"]), stdin=subprocess.PIPE, stdout=open(k / "peer.log", "w"), stderr=subprocess.STDOUT, env={**env, "VN_RELAY_IP": RELAY, "VN_RELAY_PORT": "9443"})
    for _ in range(100):
        if (k / "real.json").exists() and (k / "real.json").stat().st_size: break
        time.sleep(.1); assert peer.poll() is None, (k / "peer.log").read_text()
    # Another of tailcat's relays, for a device that is somewhere else since.
    second = start(far.into([TOOLS / "tailcat-peer", "serve", "-file", k / "other.json"]), stdin=subprocess.PIPE, stdout=open(k / "other.log", "w"), stderr=subprocess.STDOUT, env={**env, "VN_RELAY_IP": "198.51.100.252", "VN_RELAY_PORT": "9443"})
    for _ in range(100):
        if (k / "other.json").exists() and (k / "other.json").stat().st_size: break
        time.sleep(.1); assert second.poll() is None, (k / "other.log").read_text()
    time.sleep(.2); r = json.loads((k / "real.json").read_text()); r2 = json.loads((k / "other.json").read_text()); q = lambda *a: sh("openssl", *a, cwd=k)
    (x / "region.json").write_text(json.dumps({"RegionID": 900, "RegionCode": "test", "RegionName": "Test", "Nodes": [{"Name": "900a", "RegionID": 900, "HostName": RELAY, "IPv4": RELAY, "IPv6": "none", "STUNPort": r.get("stun_port", -1), "DERPPort": r["derp_tls_port"]}]}))
    (x / "other.json").write_text(json.dumps({"RegionID": 901, "RegionCode": "other", "RegionName": "Other", "Nodes": [{"Name": "901a", "RegionID": 901, "HostName": "198.51.100.252", "IPv4": "198.51.100.252", "IPv6": "none", "STUNPort": r2.get("stun_port", -1), "DERPPort": r2["derp_tls_port"]}]}))
    (k / "hosts").write_text("127.0.0.1 localhost\n" + "".join(f"198.51.100.{251 + i} {h} {h}.\n" for i, h in enumerate(HOSTS)))
    q("req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256", "-nodes", "-days", "2", "-subj", "/CN=a root of this test", "-addext", "basicConstraints=critical,CA:TRUE", "-keyout", "ca.key", "-out", "ca.pem")
    q("req", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-256", "-nodes", "-subj", "/CN=relay", "-keyout", "key.pem", "-out", "csr")
    (k / "ext").write_text("subjectAltName=" + ",".join("DNS:" + h for h in HOSTS) + "\nextendedKeyUsage=serverAuth\n"); q("x509", "-req", "-in", "csr", "-CA", "ca.pem", "-CAkey", "ca.key", "-CAcreateserial", "-days", "2", "-extfile", "ext", "-out", "cert.pem")
    (k / "roots").write_text(pathlib.Path("/etc/ssl/certs/ca-certificates.crt").read_text() + (k / "ca.pem").read_text() + r["derp_tls_cert"] + r2["derp_tls_cert"])
    for a, b in (("hosts", "/etc/hosts"), ("roots", "/etc/ssl/certs/ca-certificates.crt")): sh("mount", "--bind", k / a, b)
    if "i" in LIBS:
        h = HOSTS[0]; (k / "relay.toml").write_text(f'enable_relay = true\nhttp_bind_addr = "198.51.100.251:80"\nenable_metrics = false\nenable_quic_addr_discovery = false\nrelay_urls = ["https://{h}./"]\n[tls]\nhttps_bind_addr = "198.51.100.251:443"\nhostname = "relay"\ncert_mode = "Manual"\nmanual_cert_path = "{k}/cert.pem"\nmanual_key_path = "{k}/key.pem"\nprod_tls = false\n')
        start(far.into([TOOLS / "iroh-relay", "--config-path", k / "relay.toml"]), stdout=open(k / "relay.log", "w"), stderr=subprocess.STDOUT); time.sleep(.5)
    return mid, all_
clean = {a: b for a, b in env.items() if a.lower() not in ("ssl_cert_file", "ssl_cert_dir", "https_proxy", "http_proxy", "all_proxy", "no_proxy", "java_tool_options", "_java_options")}
class Device:
    """What both kinds have: a log that says what is, with the time of each change."""
    def __init__(s, name, place): s.name, s.place, s.runs, s.p = name, place, 0, None
    def text(s): return s.log.read_text(errors="replace").splitlines()
    def states(s): return [(int(l.rsplit("@", 1)[1]) / 1000, l) for l in s.text() if l.startswith("NOW ") and "@" in l]
    def until(s, pattern, secs, since=0):
        """When what is first said matches, from `since` on; what is so at `since` counts. None: not within `secs`."""
        end = time.time() + secs
        while True:
            last = None
            for t, l in s.states():
                if t <= since: last = (since, l); continue
                if last and re.search(pattern, last[1]): return last[0]
                last = (t, l)
            if last and re.search(pattern, last[1]): return last[0]
            if time.time() > end: return None
            time.sleep(.02)
    def is_(s, pattern): a = s.states(); return bool(a and re.search(pattern, a[-1][1]))
    def last(s): a = s.states(); return a[-1][1] if a else "nothing"
class Ours(Device):
    dir = property(lambda s: new / s.name)
    area = "region.json"
    def start(s):
        s.runs += 1; s.log = new / f"{s.name}{s.runs}.log"; s.script = new / f"{s.name}{s.runs}.script"; s.script.write_text("wait\tlocked\t9\n"); s.n = 1; (new / s.name).mkdir(exist_ok=True)
        s.p = start(s.place.into([APP, "walk", new / s.name, s.script]), stdout=open(s.log, "wb"), stderr=subprocess.STDOUT, env={**clean, "VULTI_NET": env.get("LOCAL", "l") + LIBS, "VULTI_KIND": "_vulti._tcp", "VULTI_PORT": "47823", "VULTI_NAME": s.name, "VULTI_XFER": str(x),
            "VULTI_LINK": str(x / "link"), "VULTI_AREA": str(x / s.area), "VULTI_ROOTS": "/etc/ssl/certs/ca-certificates.crt", "VULTI_THREADS": "1", "VULTI_STAMPS": "1", "VULTI_WINDOW": "1", "VULTI_FOLLOW": "1"}); return time.time()
    def done(s): return [l for l in s.text() if re.match(r"(ok  |FAIL) .*@\d+$", l)]
    def do(s, *lines, secs=60, may=False):
        """Each line is done before this goes on."""
        with open(s.script, "a") as f: f.write("".join(l + "\n" for l in lines))
        s.n += len(lines); end = time.time() + secs
        while len(s.done()) < s.n:
            if s.p.poll() is not None or time.time() > end: raise SystemExit(f"{s.name} stands at line {len(s.done())} of {s.n}: {s.script.read_text().splitlines()[len(s.done())]!r}; {s.text()[-3:]}")
            time.sleep(.01)
        bad = [l for l in s.done()[s.n - len(lines):] if l.startswith("FAIL")]
        if bad and not may: raise SystemExit(f"{s.name}: {bad} of {lines}; {s.tree()}")
        return s.done()[s.n - len(lines):]
    def tree(s):
        # Its lines are many and only the last has a time: it is not among `done`.
        n = len(s.text())
        with open(s.script, "a") as f: f.write("tree\n")
        end = time.time() + 9
        while not any(re.match(r"  .*\]  @\d+$", l) for l in s.text()[n:]) and time.time() < end: time.sleep(.02)
        return "\n".join(l[:150] for l in s.text()[n:])
    def close(s):
        """The app is quit, as a person does."""
        if s.p and s.p.poll() is None: open(s.script, "a").write("end\n"); s.p.wait(20)
        return time.time()
    def first(s): s.do("press\tAdd vault", "press\tThis computer and two phones" if len(owners) == 3 else "press\tThis computer, a phone", "press\tContinue", f"type\tVault name\t{V}", f"type\tVault name again\t{V}", "press\tCreate vault")
    def code(s, n, png=True): s.do(f"savecode\t{x}/{n}.txt"); return (x / f"{n}.txt").read_text()
    def shows_setup(s): s.do("wait\tshowqr,setup2\t30", "rest\t1"); return s.code("setup")
    def shows_third(s): s.do("wait\tsetup3\t60", "rest\t1"); return s.code("setup3")
    def scan(s, code):
        segno.make(code, error="m").save(str(x / f"{s.name}.png"), scale=8, border=4); s.do(f"drop\t{x}/{s.name}.png")
    def made(s):
        s.do("wait\tunlocked,emergencyformtrue\t90", secs=100)
        if "emergency" in s.done()[-1]: s.do("press\tSaved on my other device", "wait\tunlocked\t20")
    def unlock(s, n="unlock"): s.do("press\tUnlock", "wait\tnamefalse\t3", f"type\tVault name\t{V}", "press\tUnlock", "wait\thosting\t20", "rest\t0.7"); return s.code(n)
    def open_(s): s.do("wait\tunlocked\t60", secs=70)
    def lock(s): s.do("lock", "wait\tlocked\t9"); return time.time()
    def login(s, host, word, code=False):
        s.do("nav\tadd", f"type\t#0\t{host}", "type\t#1\tada", f"type\t#2\t{word}", "press\tSave\t5", f"seen\t{host}\t{word}\t9"); return time.time()
    def change(s, host, word): s.do("nav\tback", f"open\t{host}", "press\tEdit", f"type\t#2\t{word}", "press\tSave\t5", f"seen\t{host}\t{word}\t9", "nav\tback"); return time.time()
    def shares(s, host): s.do(f"openentry\t{host}", "press\tShared", "rest\t0.3", "nav\tback")
    def share(s):
        row = re.findall(r"Sharing, [^\n/]*", (s.do("nav\tsettings", "rest\t0.3"), s.tree())[1]); s.do(f"press\t{row[0].strip()}", "press\tShow share code", "rest\t3"); return s.code("share")
    def yes(s): s.do("wait\tshareask\t60", "press\tShare")
    def shared(s): s.do("wait\tfinished,failed\t60"); ok = "finished" in s.done()[-1]; s.do("press\tDone", "nav\tback", may=True); return ok
    def join(s, code): s.scan(code)
    def joined(s): s.do("wait\tfinished,failed\t60"); ok = "finished" in s.done()[-1]; s.do("press\tDone"); return ok
    def has(s, host, word): return s.do(f"seen\t{host}\t{word}\t0.01", may=True)[0].startswith("ok")
    def gets(s, host, word):
        s.do("press\tClear", may=True); s.do(f"type\t#0\t{host}", "press\tGet", "rest\t0.3"); return s.do(f"gotpassword\tada\t{word}", may=True)[0].startswith("ok")
    def saves(s, host, word): s.do("press\tClear", may=True); s.do("press\tAdd", "press\tLogin"); s.do("press\tShared by A", may=True); s.do(f"type\tSite\t{host}", "type\tUsername\tada", f"type\tPassword\t{word}", "press\tSave", "rest\t0.2"); return time.time()
    def changes(s, host, was, word): assert s.gets(host, was); s.do("press\tEdit", f"type\tPassword\t{word}", "press\tSave", "rest\t0.3")
    def remove(s):
        """The row says how many seconds ago it was there: it is another text a second later."""
        t = (s.do("nav\tsettings", "rest\t0.3"), s.tree())[1]; s.do("press\t" + re.findall(r"Sharing, [^\n/]*", t)[0].strip(), "rest\t0.3")
        for _ in range(9):
            t = s.tree(); row = re.findall(r"AXButton (Guest, [^\n]*)", t)
            if row and s.do("press\t" + row[0].strip(), may=True)[0].startswith("ok"): break
        s.do("press\tRemove", "press\tRemove", "rest\t0.3", "nav\tback"); return time.time()
    def adds(s):
        """Add device: the code for the other device, then the one for the new device."""
        s.do("nav\tsettings", "rest\t0.5", f"press\t{V}", "rest\t0.5", "press\tAdd device", "wait\tshowqr\t20", "rest\t0.7"); return s.code("add1")
    def adds_new(s): s.do("shown\tNow scan with the new device\t60", "rest\t0.5", secs=70); return s.code("add2")
    def coded(s, host):
        (x / "code.json").write_text(json.dumps({"type": "add-code", "host": host, "username": "ada", "text": f"otpauth://totp/{host}:ada?secret=JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP&issuer={host}"})); s.do(f"browser\t{x}/code.json", "rest\t0.3")
    def asks(s, host): s.do("press\tClear", may=True); s.do(f"type\t#0\t{host}", "press\tGet", "rest\t0.3", "press\tAsk for code"); return time.time()
    def answers(s, host):
        """The person sees who asks and says Share: when it was there."""
        ok = s.do("shown\tShare\t75", secs=90, may=True)[0].startswith("ok"); t = time.time()
        if ok: s.do("rest\t1.2", "press\tShare\t5")   # its first moment takes no answer
        return t if ok else None
    def answered(s): return bool(re.search(r"\d+ s left", s.tree()))
    def asked_logins(s, secs=60): return s.do(f"shown\tAllow\t{secs}", secs=secs + 9, may=True)[0].startswith("ok")
    def says(s, yes): s.do("press\t" + ("Allow\t9" if yes else "Decline"), secs=30)
    def updates(s, host, word, secs=60):
        """A change of the guest's waits under "1 saved logins to review"; Update takes it in."""
        ok = s.do(f"shown\t1 saved logins to review\t{secs}", secs=secs + 9, may=True)[0].startswith("ok")
        if not ok: print(s.tree(), flush=True)
        if ok: s.do("rest\t0.3", "press\t1 saved logins to review", "press\tUpdate", f"seen\t{host}\t{word}\t9")
        return ok
class Released(Device):
    def start(s):
        """The process stays, as its keys and its store are in its memory; it is its sync that is on or off, and its vault that is open or not."""
        if s.p is None:
            s.log = new / f"{s.name}.log"; s.p = start(s.place.into([FLEET / "fleet", s.name, x]), stdin=subprocess.PIPE, stdout=open(s.log, "wb"), stderr=open(new / f"{s.name}.err", "wb"), env={**clean, "SSL_CERT_FILE": "/etc/ssl/certs/ca-certificates.crt", "TRACE": "1"}); s.n = 0
        t = time.time(); s.ask("auto"); return t
    def ask(s, *a, secs=130):
        s.p.stdin.write(("\t".join(map(str, a)) + "\n").encode()); s.p.stdin.flush(); s.n += 1; end = time.time() + secs
        while True:
            got = [l for l in s.text() if l.startswith("= ")]
            if len(got) >= s.n: break
            if s.p.poll() is not None or time.time() > end: raise SystemExit(f"{s.name}: no answer to {a[0]}: {s.text()[-3:]}")
            time.sleep(.01)
        r = got[s.n - 1][2:].rsplit(" @", 1)[0]
        if r.startswith("FAILED"): raise SystemExit(f"{s.name}: {a[0]}: {r[:600]}")
        return r
    def wait_for(s, n): return (x / f"{n}.txt").read_text()
    def close(s):
        if s.p and s.p.poll() is None: s.ask("lock"); s.ask("off")
        return time.time()
    def first(s): s.ask("setup", V, len(owners), "setup.txt")
    def shows_setup(s): return s.wait_for("setup")
    def shows_third(s): s.ask("setup2", "setup3.txt"); return s.wait_for("setup3")
    def scan(s, code): s.ask("scan", code)
    def made(s): r = s.ask("end"); assert not r.startswith("Failed"), r
    def unlock(s, n="unlock"): s.ask("host", V, f"{n}.txt"); return s.wait_for(n)
    def open_(s): r = s.ask("end"); assert r.startswith("Unlocked"), r
    def lock(s): s.ask("lock"); return time.time()
    def login(s, host, word, code=False): s.ask(*(["login", host, "ada", word] + (["code"] if code else []))); return time.time()
    def change(s, host, word): s.ask("change", host, word); return time.time()
    def shares(s, host): s.ask("mark", host)
    def share(s): s.ask("share", "share.txt"); return s.wait_for("share")
    def yes(s): s.ask("yes")
    def shared(s): return s.ask("end").startswith("SharedWith")
    def join(s, code): s.ask("join", code)
    def joined(s): return s.ask("end").startswith("SharedBy")
    def has(s, host, word): return s.ask("has", host, word) == "true"
    def gets(s, host, word): return word in s.ask("get", host)
    def saves(s, host, word): s.ask("save", host, "ada", word); return time.time()
    def remove(s): s.ask("remove"); return time.time()
    def coded(s, host): s.ask("code", host)
    def asks(s, host): s.asked = s.ask("ask", host, "ada"); return time.time()
    def answers(s, host):
        end = time.time() + 75
        while s.ask("asked") == "none":
            if time.time() > end: return None
            time.sleep(.05)
        t = time.time(); s.ask("give", host); return t
    def answered(s): return s.ask("answer", s.asked) == "GIVEN"
    def asked_logins(s, secs=60): return soon(lambda: s.ask("loginasks") != "none", secs, time.time()) is not None
    def says(s, yes): s.ask("allow" if yes else "decline")
    def updates(s, host, word, secs=60):
        ok = soon(lambda: s.ask("waits", host, word) == "true", secs, time.time()) is not None
        if ok: s.ask("update", host, word)
        return ok
class Agent(Device):
    """The released vulti-agent, its own program: `join`, then `mcp`, which an agent's client starts and keeps."""
    def start(s):
        s.runs += 1; s.log = new / f"{s.name}{s.runs}.log"; s.dir = new / s.name; s.n = 0
        if (s.dir / "store").exists(): s.p = start(s.cmd("mcp"), stdin=subprocess.PIPE, stdout=open(s.log, "wb"), stderr=open(new / f"{s.name}{s.runs}.err", "wb"), env=s.env); s.ask("initialize", {"protocolVersion": "2024-11-05", "capabilities": {}, "clientInfo": {"name": "t", "version": "1"}})
        else: s.p = None; s.log.write_text("")
        return time.time()
    env = property(lambda s: {**clean, "SSL_CERT_FILE": "/etc/ssl/certs/ca-certificates.crt", "AGENT_OPTS": env.get("AGENT_OPTS", ""), "VB_AGENTNET_AREA": str(x / "region.json"), "VB_AGENTNET_ROOTS": "/etc/ssl/certs/ca-certificates.crt"})
    bin = None
    def cmd(s, *a): return s.place.into([(s.bin or AGENT) / "vulti-agent", "--dir", s.dir, "--name", s.name, *a])
    def ask(s, method, params, secs=60):
        s.n += 1; i = s.n; s.p.stdin.write((json.dumps({"jsonrpc": "2.0", "id": i, "method": method, "params": params}) + "\n").encode()); s.p.stdin.flush(); end = time.time() + secs
        while time.time() < end:
            for l in s.text():
                try: r = json.loads(l)
                except ValueError: continue
                if r.get("id") == i: return r.get("result", r)
            assert s.p.poll() is None, "the agent ended"; time.sleep(.01)
        raise SystemExit(f"{s.name}: no answer to {method} {params}")
    def tool(s, name, secs=60, **a): return " ".join(c.get("text", "") for c in s.ask("tools/call", {"name": name, "arguments": a}, secs).get("content", []))
    def close(s):
        if s.p and s.p.poll() is None: s.p.stdin.close(); s.p.wait(20)
        return time.time()
    def join(s, code): s.j = start(s.cmd("join", code), stdout=open(new / "join.log", "wb"), stderr=subprocess.STDOUT, env=s.env)
    def joined(s): r = s.j.wait(90); s.start(); return r == 0
    def gets(s, host, word): return word in s.tool("vulti_get", site=host)
    def lists(s, host): return host in s.tool("vulti_list")
    def asks(s, host):
        import threading
        s.code = None; threading.Thread(target=lambda: setattr(s, "code", s.tool("vulti_need_code", 90, site=host, username="ada", wait_seconds=50)), daemon=True).start(); return time.time()
    def answered(s): return bool(s.code and re.search(r"\b\d{6}\b", s.code))
    def saves(s, host, word): r = s.tool("vulti_add", site=host, username="ada", password=word); return time.time()
    def later(s, name, **a):
        """Its answer comes while the owner does something."""
        import threading
        r = []; t = threading.Thread(target=lambda: r.append(s.tool(name, 90, **a)), daemon=True); t.start(); return lambda: (t.join(95), r[0] if r else "no answer")[1]
    def killed(s, sites, ms):
        """Saves are handed over in one go, and after so many ms it is killed. Those it had said yes to."""
        n = s.n; s.n += len(sites); s.p.stdin.write("".join(json.dumps({"jsonrpc": "2.0", "id": n + 1 + k, "method": "tools/call", "params": {"name": "vulti_add", "arguments": {"site": h, "username": "ada", "password": w}}}) + "\n" for k, (h, w) in enumerate(sites)).encode()); s.p.stdin.flush()
        time.sleep(ms / 1000); os.killpg(s.p.pid, signal.SIGKILL); s.p.wait(); out = []
        for l in s.text():
            try: r = json.loads(l)
            except ValueError: continue
            if n < r.get("id", 0) <= n + len(sites) and "Saved" in json.dumps(r): out.append(sites[r["id"] - n - 1])
        return out
def since(d, pattern, t, secs): a = d.until(pattern, secs, t); return None if a is None else a - t
def soon(f, secs, t):
    while time.time() < t + secs:
        if f(): return time.time() - t
        time.sleep(.05)
def told(what, secs): return say(what, secs is not None, secs)
GIVEN = {"o": r"member=\w+:given", "r": r"with=G"}; kind = dict(zip("ABC", owners))
def with_guest(d): return GIVEN[kind[d.name]]
def knows(g, host, word):
    """The guest has this login as it is now: with its password, or, a bot that has to ask first, its name."""
    return g.lists(host) if guest in AGENTS else g.gets(host, word)
def vault(devs):
    a = devs[0]; [d.start() for d in devs]; a.first(); devs[1].scan(a.shows_setup())
    if len(devs) == 3: devs[2].scan(a.shows_third())
    for d in devs: d.made()
    time.sleep(2); [d.lock() for d in devs]; time.sleep(.5)
def opens(a, b, n="unlock"): b.scan(a.unlock(n)); a.open_(); b.open_(); return time.time()
def shared_once(devs, g, others="closed"):
    """A is open and shares one login with the guest, once; the other devices are closed, or `others`."""
    a, b = devs[0], devs[1]; opens(a, b, "first"); a.login("cedar.example", "Cedar-1!word"); time.sleep(1.5)
    if others == "closed": [d.close() for d in devs[1:]]
    else: b.lock()
    a.shares("cedar.example"); g.start(); g.join(a.share()); t = time.time(); a.yes(); ok = g.joined(); t = time.time() - t; a.shared(); say("A shares, from Share to there", ok and knows(g, "cedar.example", "Cedar-1!word"), t)
def found(devs, g):
    """B and C are closed while A shares. They are opened, locked, while A is open; A is closed; then B and C are unlocked by each other."""
    a, *rest = devs; shared_once(devs, g); told("the guest is with A", since(a, with_guest(a), time.time(), 70))
    at = {d.name: d.start() for d in rest}
    for d in rest: told(f"{d.name} opened, locked: it knows the guest, beside its roster", since(d, "kept=1", at[d.name], 70))
    time.sleep(1); a.close(); t = g.saves("elm.example", "Elm-1!word")
    for d in rest: told(f"A closed; a save of the guest's is with {d.name}, locked", since(d, r"carried=[1-9]" if kind[d.name] == "o" else "carried=[1-9]", t, 75))
    if len(devs) < 3: return
    b, c = rest; t = opens(b, c, "second")
    for d in (b, c): told(f"B and C unlocked: the guest is with {d.name}", since(d, with_guest(d), t, 75))
    told("the guest's save is in the vault on B", soon(lambda: b.has("elm.example", "Elm-1!word"), 75, t))
    time.sleep(1); b.shares("elm.example") if False else None; t = b.change("cedar.example", "Cedar-2!new")
    if guest not in AGENTS: told("a change on B is with the guest", soon(lambda: g.gets("cedar.example", "Cedar-2!new"), 75, t))
def moved(devs, g):
    """B listens at another relay since, which A has heard and the guest has not. Then A is there, first locked and then open, and at last B alone."""
    a, b, *rest = devs; shared_once(devs, g); b.start(); b.until("kept=1", 70); g.close(); b.close(); b.area = "other.json"; b.start(); since(a, "session=2", time.time(), 30); time.sleep(1); a.lock(); time.sleep(2)
    t = g.start(); s1 = g.saves("elm.example", "Elm-1!word"); told("B is at another relay, and A, locked, knows where: the guest's save is with A", since(a, "carried=[1-9]", s1, 75))
    told("and with B", since(b, "carried=[1-9]", s1, 75) if not b.is_("carried=[1-9]") else 0); a.close(); b.close(); g.close()
    b.start(); g.start(); s2 = g.saves("fir.example", "Fir-1!word"); told("B alone, the guest started again: its save is with B", since(b, "carried=2", s2, 75))
def replaced(devs, g):
    """C is lost after the share and another device takes its place. The guest meets A, looks something up, and then the new C alone is there."""
    a, b, c = devs; shared_once(devs, g); new_c = Ours("D", places[len(owners) + 1]); kind["D"] = "o"; b.start(); b.until("kept=1", 70); a.close(); a.start(); opens(a, b, "second"); b.do("nav\tback", may=True)
    code = a.adds(); b.do("nav\tback", may=True); b.do("press\tLock", "wait\tlocked\t9", "press\tScan", "wait\tscanning\t20"); b.scan(code); new_c.start(); new_c.scan(a.adds_new()); [d.do("wait\tunlocked\t90", secs=100) for d in (a, b, new_c)]; print("     a new device is in the place of C", flush=True)
    t = time.time(); told("the guest is with A", since(a, with_guest(a), t, 75)); print("     before it has looked anything up, with the new device:", since(new_c, with_guest(new_c), t, 20), "(what came is opened at the next look-up; 26.9 the same)", flush=True); ok = knows(g, "cedar.example", "Cedar-1!word"); t = time.time(); say("it looks a login up", ok)
    told("after that it is with the new device", since(new_c, with_guest(new_c), t, 90)); [d.close() for d in (a, b)]; new_c.lock(); t = g.saves("elm.example", "Elm-1!word"); told("the new device alone, locked: the guest's save is with it", since(new_c, "carried=[1-9]", t, 75))
def ended(devs, g):
    """A login that the guest saved is with A, open, and carried by B, locked. The share of it is ended on A; B, which has not heard, takes the save in at its unlock. Then they meet."""
    a, b, c = devs; h, one, two = "elm.example", "Elm-1!word", "Elm-2!word"; shared_once(devs, g); b.start(); b.until("kept=1", 70); time.sleep(1); a.close()
    t = g.saves(h, one); told("a save of the guest's is with B, locked", since(b, "carried=[1-9]", t, 75)); b.close(); a.start(), c.start(); t = opens(a, c, "second"); told("and in the vault on A", soon(lambda: a.has(h, one), 75, t)); time.sleep(2)
    c.close(); a.shares(h); time.sleep(1); a.close(); c.start(), b.start(); t = opens(b, c, "third"); told("A ended its share. B takes in what it carried", soon(lambda: b.has(h, one), 30, t)); time.sleep(3)
    a.start(); b.lock(); c.close(); opens(a, b, "fourth"); time.sleep(6); b.change(h, two); told("its password is changed on B, and A has that", soon(lambda: a.has(h, two), 30, time.time())); time.sleep(8); has = g.lists if guest in AGENTS else lambda h: g.gets(h, two); say("ended stays ended: the guest does not get it", not has(h))
    a.shares(h); told("shared again by the owner: the guest has it" + (", to ask for" if guest in AGENTS else ""), soon(lambda: has(h), 60, time.time()))
def changed(devs, g):
    """The guest saves a login, which A takes in; then A is closed, and it changes that login. B and C, who do not have it yet, are open and hear of the change alone."""
    a, b, c = devs; h, one, two = "elm.example", "Elm-1!word", "Elm-2!word"; shared_once(devs, g); b.start(), c.start(); [d.until("kept=1", 70) for d in (b, c)]; time.sleep(1); b.close(), c.close()
    t = g.saves(h, one); told("a save of the guest's is in the vault on A", soon(lambda: a.has(h, one), 75, t)); time.sleep(4); a.close(); g.changes(h, one, two); time.sleep(1); b.start(), c.start(); t = opens(b, c, "second"); told("B and C are open, without A: the guest is with B", since(b, with_guest(b), t, 75)); time.sleep(6)
    say("B has not taken the change for a login of its own", not b.has(h, two)); print("     B says:", b.last()[:170], flush=True)
    b.lock(); c.close(); a.start(); opens(a, b, "third"); told("A is there: B has the login", soon(lambda: b.has(h, one) or b.has(h, two), 30, time.time())); time.sleep(8); say("as it was, for nobody has said yes to the change", b.has(h, one) and a.has(h, one)); print("     A says:", a.last()[:170], flush=True)
def file(devs, g):
    """A file of MB megabytes (3) is shared after the share: from the press until it lies whole on the guest's disk. Its name is the file's, so that each is told from what was there."""
    a, *rest = devs; shared_once(devs, g); told("the guest is with A", since(a, with_guest(a), time.time(), 70)); at = g.dir / ("store/member/blobs" if guest in AGENTS else "member/blobs"); n = int(float(env.get("MB", "3")) * 1e6)
    for k in range(int(env.get("N", "3"))):
        was = set(at.iterdir()) if at.exists() else set(); f = new / f"given{k}.bin"; f.write_bytes(os.urandom(n)); a.do(f"give\t{f}", "press\tSave\t9", f"isfile\t{f.name}\t20", "nav\tback", may=True); a.do("press\tFiles", "rest\t0.3"); row = re.findall(rf"AXButton ({f.stem}[^\n]*)", a.tree()); a.do(f"press\t{row[0].strip() if row else f.name}", "rest\t0.3"); t = time.time(); a.do("press\tShared")
        told(f"{n / 1e6:g} MB, shared on A: whole with the guest", soon(lambda: at.exists() and any(x.stat().st_size >= n for x in set(at.iterdir()) - was), 120, t)); a.do("nav\tback", may=True)
def added(devs, g):
    """The vault is on two devices as it is shared. A third one is added after it; then it alone is there."""
    a, b = devs; shared_once(devs, g); d = Ours("D", places[len(owners) + 1]); kind["D"] = "o"; b.start(); b.until("kept=1", 70); a.close(); a.start(); opens(a, b, "second"); b.do("nav\tback", may=True)
    code = a.adds(); b.do("nav\tback", may=True); b.do("press\tLock", "wait\tlocked\t9", "press\tScan", "wait\tscanning\t20"); b.scan(code); d.start(); d.scan(a.adds_new()); [x.do("wait\tunlocked\t90", secs=100) for x in (a, b, d)]; print("     a third device is added", flush=True)
    print("     before it has looked anything up, with the new device:", since(d, with_guest(d), time.time(), 20), flush=True); ok = knows(g, "cedar.example", "Cedar-1!word"); t = time.time(); say("it looks a login up", ok); told("after that it is with the new device", since(d, with_guest(d), t, 90))
    a.close(), b.close(); d.lock(); t = g.saves("elm.example", "Elm-1!word"); told("the new device alone, locked: the guest's save is with it", since(d, "carried=[1-9]", t, 75))
def agent(devs, g):
    """All that an agent does, with A, while B is there to unlock it: joins, is refused, is allowed, a code, a new login, a change, the owner locked, killed while it saves, started again, removed."""
    import random
    def back(t): return soon(lambda: "Shared by" in (r := g.tool("vulti_status")) and "since this started" not in r, 75, t)   # by its own word: the owner may hold the session of the one before for a while
    a, b = devs; h, w = "cedar.example", "Cedar-1!word"; opens(a, b, "first"); a.login("birch.example", "Birch-1!word"); time.sleep(1.5); a.login(h, w); a.coded(h); time.sleep(1); b.lock(); a.shares(h); g.start(); g.join(a.share()); a.yes(); t = time.time()
    say("joined", g.joined(), time.time() - t); a.shared(); told("the guest is with A", since(a, with_guest(a), t, 70)); r = g.tool("vulti_status"); say("status says whose it is", "Shared by" in r)
    say("the tools are 13", len(g.ask("tools/list", {})["tools"]) == 13); r = g.tool("vulti_list"); say("the list has the login that is shared, and that alone", h in r and "birch" not in r)
    r = g.tool("vulti_get", site=h); say("its password is not told before the owner said yes", w not in r and h in r); need = lambda: g.later("vulti_need_logins", logins=[{"site": h, "username": "ada"}], purpose="use", reason="a test", wait_seconds=40)
    r = need(); t = time.time(); ok = a.asked_logins(); say("the ask is shown by the owner", ok, time.time() - t); a.says(False); r = r(); say("declined: the guest hears it, and has no password", "eclined" in r and w not in r + g.tool("vulti_get", site=h)); print("     ", r[:160], flush=True)
    r = g.tool("vulti_need_logins", logins=[{"site": h, "username": "ada"}], purpose="change", reason="a test", wait_seconds=1); say("nobody answered within the call: it says that the ask is with the owner", "the ask is on their device" in r); a.asked_logins(); a.says(False); time.sleep(1)
    r = g.tool("vulti_status"); say("the status says the answer that came meanwhile", "The owner declined your ask" in r); t = time.time(); r = g.tool("vulti_need_logins", logins=[{"site": h, "username": "ada"}], purpose="change", reason="a test", wait_seconds=40); say("and so does the same call, with nobody asked again", "declined" in r and time.time() - t < 2)
    r = need(); a.asked_logins(); a.says(True); t = time.time(); r = r(); told("allowed: the guest has the password", soon(lambda: w in g.tool("vulti_get", site=h), 20, t))
    # A 26.9 owner's Allow brings the codes of the next minutes with it.
    if kind[a.name] == "r": t = g.asks(h); told("a code is there with the allowance, and nobody is asked", soon(g.answered, 5, t)); say("the owner was not asked for it", a.ask("asked") == "none")
    else: t = g.asks(h); ok = a.answers(h); told("a code is asked for, and there", ok and soon(g.answered, 20, ok))
    t = g.saves("elm.example", "Elm-1!word"); told("a new login is in the vault on A", soon(lambda: a.has("elm.example", "Elm-1!word"), 75, t))
    r = g.tool("vulti_edit", site=h, username="ada", password="Cedar-2!new"); t = time.time(); say("a change waits with the owner, who takes it", "Saved" in r and a.updates(h, "Cedar-2!new"), time.time() - t); told("the guest has it so", soon(lambda: "Cedar-2!new" in g.tool("vulti_get", site=h), 30, time.time()))
    a.lock(); t = g.saves("fir.example", "Fir-1!word"); told("the owner locked: a save is with A", since(a, "carried=[1-9]", t, 75)); t = opens(a, b, "second"); b.lock(); told("and unlocked: it is in the vault", soon(lambda: a.has("fir.example", "Fir-1!word"), 75, t))
    g.close(); t = g.start(); told("started again: it is with the owner", back(t)); told("and has what it was allowed, as it is now", soon(lambda: "Cedar-2!new" in g.tool("vulti_get", site=h), 30, time.time())); kept = []
    for k in range(int(env.get("KILLS", "3"))):
        sites = [(f"oak{k}{n}.example", f"Oak-{k}{n}!word") for n in range(6)]; ms = random.Random(f"{time.time()}").choice([1, 2, 4, 6, 9, 14, 20, 40]); got = g.killed(sites, ms); kept += got; t = g.start(); print(f"      killed after {ms} ms: {len(got)} of 6 saves said to be kept", flush=True)
        told(f"killed while it saves, {k + 1}: it starts again and is with the owner", back(t)); t = time.time(); told("every save it had said yes to is in the vault", soon(lambda: all(a.has(*x) for x in kept), 75, t))
    t = a.remove(); told("removed: the guest hears it", soon(lambda: "Shared by" not in g.tool("vulti_status"), 75, t)); print("     ", g.tool("vulti_status")[:200], flush=True); say("and tells no password any more", "Cedar-2!new" not in g.tool("vulti_get", site=h) + g.tool("vulti_list")); g.close(); g.start(); say("nor after a start", "Cedar-2!new" not in g.tool("vulti_get", site=h) + g.tool("vulti_list")); say("nor does it say that it has access", "Shared by" not in g.tool("vulti_status"))
def memory(devs, g):
    """What the guest was given to save, and what it was allowed until the owner's end of it, is nowhere in its memory once the answer is out."""
    a, b = devs; h = "cedar.example"; shared_once(devs, g, "locked"); time.sleep(1)
    def copies(word):
        n = 0
        with open(f"/proc/{g.p.pid}/mem", "rb", 0) as m:
            for l in open(f"/proc/{g.p.pid}/maps"):
                r, mode = l.split()[:2]; lo, hi = (int(v, 16) for v in r.split("-"))
                if mode.startswith("rw"):
                    try: m.seek(lo); n += m.read(hi - lo).count(word.encode())
                    except (OSError, ValueError, OverflowError): pass
        return n
    g.saves("elm.example", "Elm-1!Quartz-Residue"); n = copies("Elm-1!Quartz"); print("      copies of a new login's password:", n, flush=True); say("none of a new login's password", n == 0)
    g.tool("vulti_note", site="elm.example", username="ada", add="Quartz-Line-of-a-note"); n = copies("Quartz-Line"); print("      copies of a note:", n, flush=True); say("none of a note", n == 0)
    r = g.later("vulti_need_logins", logins=[{"site": h, "username": "ada"}], purpose="use", reason="a test", wait_seconds=40); a.asked_logins(); a.says(True); r(); soon(lambda: "Cedar-1!word" in g.tool("vulti_get", site=h), 20, time.time()); n = copies("Cedar-1!word"); say("the search finds what is there: a password while it is allowed", n > 0)
    g.tool("vulti_edit", site=h, username="ada", password="Cedar-2!Quartz-Residue"); print("      copies of a changed password, which it keeps in memory until the allowance ends:", copies("Cedar-2!Quartz"), flush=True)
    t = a.remove(); soon(lambda: "Shared by" not in g.tool("vulti_status"), 75, t); time.sleep(1); n = [copies(w) for w in ("Cedar-1!word", "Cedar-2!Quartz")]; print("      after the removal:", n, flush=True); say("none of an allowed one's, old and changed, after the removal", n == [0, 0])
def hasty(devs, g):
    """The owner takes a change of the guest's in and locks at once. Open again: the guest, started anew, has the login as it is now."""
    a, b = devs; h = "cedar.example"; shared_once(devs, g, "locked"); r = g.later("vulti_need_logins", logins=[{"site": h, "username": "ada"}], purpose="use", reason="a test", wait_seconds=40); a.asked_logins(); a.says(True); r(); soon(lambda: "Cedar-1!word" in g.tool("vulti_get", site=h), 20, time.time())
    for k in range(2, 2 + int(env.get("N", "3"))):
        w = f"Cedar-{k}!new"; g.tool("vulti_edit", site=h, username="ada", password=w); a.updates(h, w); a.lock(); time.sleep(2); opens(a, b, f"u{k}"); b.lock(); g.close(); g.start(); told(f"change {k}: the guest has it", soon(lambda: w in g.tool("vulti_get", site=h), 40, time.time())); time.sleep(4); say(f"change {k}: and has it still, some seconds later", w in g.tool("vulti_get", site=h))
def many(devs, g):
    """MANY logins (1200) of a released owner's are all shared, each ask first; FLOW, flows/agent_mcp.py of vultisig/vulti, then looks at the agent over them."""
    a, b = devs; opens(a, b, "first"); a.ask("many", env.get("MANY", "1200")); a.ask("all"); time.sleep(1); b.lock(); g.start(); g.join(a.share()); a.yes(); say("joined", g.joined()); a.shared(); t = time.time(); told("all of them are there", soon(lambda: "site1199" in g.tool("vulti_get", site="site1199.example"), 60, t)); g.close()
    w = new / "vulti-agent"; w.write_text("#!/bin/sh\nexec " + " ".join(map(str, g.place.into([AGENT.absolute() / "vulti-agent"]))) + ' "$@"\n'); w.chmod(0o755)
    r = subprocess.run([sys.executable, env["FLOW"], "--live", "--strict", "--store", g.dir], env={**g.env, "VULTI_AGENT": str(w)}, capture_output=True, text=True); print(r.stdout[-2500:], r.stderr[-500:], flush=True); say("flows/agent_mcp.py --strict", r.returncode == 0)
def alone(devs, g):
    """A released owner whose vault is on one device and in an emergency key: the guest joins, gets what it is allowed, and its save comes back."""
    a = devs[0]; h, w = "cedar.example", "Cedar-1!word"; a.ask("solo", "blood test alone", "solo.txt"); a.login(h, w); a.shares(h); time.sleep(1); g.start(); g.join(a.share()); a.yes(); t = time.time(); say("joined", g.joined(), time.time() - t); a.shared()
    r = g.later("vulti_need_logins", logins=[{"site": h, "username": "ada"}], purpose="use", reason="a test", wait_seconds=40); say("the ask is shown by the owner", a.asked_logins()); a.says(True); r(); t = time.time(); told("allowed: the guest has the password", soon(lambda: w in g.tool("vulti_get", site=h), 20, t))
    t = g.saves("elm.example", "Elm-1!word"); told("a new login is in the vault", soon(lambda: a.has("elm.example", "Elm-1!word"), 75, t))
def older(devs, g):
    """The folder of a released agent (AGENT) is taken over by ours (OURS), and by the released one again."""
    a, b = devs; new_, old = AGENT, pathlib.Path(env["AGENT"]); h, w = "cedar.example", "Cedar-1!word"; g.bin = old; shared_once(devs, g, "locked"); r = g.later("vulti_need_logins", logins=[{"site": h, "username": "ada"}], purpose="use", reason="a test", wait_seconds=40); a.asked_logins(); a.says(True); r(); soon(lambda: w in g.tool("vulti_get", site=h), 20, time.time()); g.close()
    names = lambda: {str(f.relative_to(g.dir)): (f.stat().st_mode & 0o777, f.read_bytes()) for f in g.dir.rglob("*") if f.is_file()}; was = names()
    g.bin = new_; t = g.start(); told("ours over the released one's folder: it is with A", since(a, with_guest(a), t, 75)); say("the login that was allowed before is there still", w in g.tool("vulti_get", site=h)); t = g.saves("elm.example", "Elm-1!word"); told("a save is in the vault on A", soon(lambda: a.has("elm.example", "Elm-1!word"), 75, t)); g.close(); now = names()
    print("      files:", ", ".join(f"{n} {'same' if now.get(n) == was.get(n) else 'gone' if n not in now else 'new' if n not in was else 'changed'}" for n in sorted({**was, **now})), flush=True); say("the keys are as they were", all(now.get(n) == was[n] for n in was if "key" in n and "owner" not in n))
    g.bin = old; t = g.start(); told("and the released one again: it is with A", since(a, with_guest(a), t, 75)); t = g.saves("fir.example", "Fir-1!word"); told("a save of its is in the vault on A", soon(lambda: a.has("fir.example", "Fir-1!word"), 75, t))
def own(devs, g):
    """The guest has a vault of its own, on two devices, made before; then as `found`."""
    global V, owners
    h = Ours("H", places[len(owners) + 1]); was = (V, owners); V, owners = "blood test own", "oo"; g.start(), h.start(); g.first(); h.scan(g.shows_setup()); g.made(), h.made(); time.sleep(1); g.lock(), h.lock(); h.close(); g.close(); V, owners = was
    print("     the guest has a vault of its own", flush=True); found(devs, g)
def idle(devs, g):
    """All of the owner's devices are off, and nobody touches the guest: what its dialling costs, minute by minute, for MINUTES (10) from its last use on."""
    shared_once(devs, g); [d.start() for d in devs[1:]]; [d.until("kept=1", 70) for d in devs[1:]]; time.sleep(2); [d.close() for d in devs]; g.close(); time.sleep(1); g.start(); time.sleep(.2)
    def sent(): f = [l.split() for l in g.place.run("cat", "/proc/net/dev").splitlines() if "eth0" in l][0]; return int(f[1]), int(f[2]), int(f[9]), int(f[10]), sum("road: dial" in l for l in g.text()) if guest == "o" else 0
    was = sent(); all_ = was; end = time.time()
    for m in range(int(env.get("MINUTES", "10"))):
        end += 60; time.sleep(end - time.time()); now = sent(); d = [b - a for a, b in zip(was, now)]; print(f"     minute {m + 1}: {d[3]} packets and {d[2]} bytes out, {d[1]} and {d[0]} in, {d[4]} dials ended", flush=True); was = now
    d = [b - a for a, b in zip(all_, was)]; print(f"     in all: {d[2] + d[0]} bytes, {d[3] + d[1]} packets, {d[4]} dials ended", flush=True)
def scans(devs, g):
    """The code of A is scanned N times, each by a device that has nothing: how long until it is taken, and whether it ever is not."""
    a, b = devs[0], devs[1]; opens(a, b, "first"); a.login("cedar.example", "Cedar-1!word"); time.sleep(1); [d.close() for d in devs[1:]]; a.shares("cedar.example"); at = g.place
    for k in range(int(env.get("N", "12"))):
        if len(devs) == 3:
            # The others were there until a moment ago.
            [d.start() for d in devs[1:]]; [since(a, f"(link|session)={n}", time.time(), 9) for n in (2, 3)]; time.sleep(.3); [d.close() for d in devs[1:]]
        h = Ours(f"Guest{chr(97 + k)}", at); h.start(); c = a.share(); t = time.time(); h.join(c); a.yes(); ok = h.joined(); say(f"scan {k + 1}", ok, time.time() - t); a.shared(); h.close()
def cold(devs, g):
    """A is closed before any other device has met it since the share. B and C are open; then A comes back, locked."""
    a, b, c = devs; shared_once(devs, g); a.close(); b.start(), c.start(); t = opens(b, c, "second"); say("B and C open, A never met since: they do not know the guest", since(b, with_guest(b), t, 20) is None)
    t = a.start()
    for d in (b, c): told(f"A is back, locked: {d.name} knows the guest", since(d, "members=1", t, 75)); told(f"and the guest is with {d.name}", since(d, with_guest(d), t, 90))
def is_gone(g): return not (g.dir / "store/member.json").exists() if guest in AGENTS else g.is_("gone=1" if guest == "r" else r"^(?!.*ship=)")
def codes(devs, g):
    """A is closed and B alone is open: the guest asks for a code, and saves a login."""
    a, *rest = devs; b = rest[0]; opens(a, b, "first"); a.login("cedar.example", "Cedar-1!word"); a.coded("cedar.example"); time.sleep(1); [d.close() for d in rest]; a.shares("cedar.example"); g.start(); g.join(a.share()); a.yes(); g.joined(); a.shared()
    [d.start() for d in rest]; [d.until("kept=1", 70) for d in rest]; a.close(); t = opens(*rest, "second"); rest[1].close(); told("B alone is open: the guest is with it", since(b, with_guest(b), t, 90)); time.sleep(1)
    t = g.asks("cedar.example"); at = b.answers("cedar.example"); told("B alone is open: an ask for a code is shown there", at and at - t); told("from Share to the code being there", at and soon(g.answered, 20, at))
    t = g.saves("elm.example", "Elm-1!word"); told("a save of the guest's is in the vault on B", soon(lambda: b.has("elm.example", "Elm-1!word"), 75, t))
def held(g):
    """What a bot holds of the owner's, as it lies on its disk, with what came and waits for its next call (`waiting.bin`): `vulti_list` gives only names, and those it had before."""
    return {f.name: hashlib.sha256(f.read_bytes()).hexdigest() for f in (g.dir / "store/member").iterdir() if f.suffix in (".bin", ".vault")}
def removed(devs, g):
    """Removed on B while A is off and never hears of it; the guest is away then. C heard. The guest comes back to A, which still believes in it, and then to A and C."""
    a, b, c = devs; shared_once(devs, g); b.start(), c.start(); [d.until("kept=1", 70) for d in (b, c)]; a.close(); t = opens(b, c, "second"); since(b, with_guest(b), t, 75); time.sleep(1); bot = guest in AGENTS
    if bot: was = held(g); b.change("cedar.example", "Cedar-2!secret"); told("a change before it is removed is on the bot's disk", soon(lambda: held(g) != was, 20, time.time())); time.sleep(1)
    g.close(); was = bot and held(g); new_of = lambda: held(g) != was if bot else knows(g, "cedar.example", "Cedar-3!secret")
    b.remove(); b.change("cedar.example", "Cedar-3!secret"); time.sleep(3); b.close(), c.close(); ta = a.start(); g.start(); time.sleep(3); say("A, which has not heard, alone and locked: the guest gets nothing new", not new_of())
    c.start(); time.sleep(20); print("     C comes too, locked: A has heard:", a.is_("kept=0"), " the guest has heard:", is_gone(g), flush=True)
    # It was away when it was removed. C knows who it was, and tells it; A as soon as it has heard. (A device of 26.9 does not, and does not let it in either.)
    t = opens(a, c, "third"); told("A and C unlocked: A has heard", since(a, "members=0", t, 30)); time.sleep(70); say("a minute of both open: the guest never had what was changed since", is_gone(g) or not new_of()); say("and is in no session with A", not a.is_(with_guest(a))); heard = is_gone(g)
    say("the guest was told by now, and has nothing left", heard) if "r" not in owners else print("     the guest was told:", heard, flush=True)
try:
    mid, places = network(); made = {"o": Ours, "r": Released, "a": Agent, "b": Agent}; devs = [made[k](n, places[i]) for i, (k, n) in enumerate(zip(owners, "ABC"))]; g = made[guest]("Guest", places[len(owners)])
    devs[0].start() if cases[0] == "alone" else vault(devs); print(f"     the vault is made, {time.time() - began:.0f} s", flush=True)
    globals()[cases[0]](devs, g)
except (SystemExit, AssertionError, subprocess.CalledProcessError, KeyError) as e: say(f"STOPPED: {str(e)[:900]}", False)
finally: stop()
print(f"{wrong} wrong, {time.time() - began:.0f} s"); sys.exit(bool(wrong))
