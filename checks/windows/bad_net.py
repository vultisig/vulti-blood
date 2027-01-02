"""bad_net.py APP PEER NEW [NETWORK ...]     two devices of one test vault, both this app on one Windows PC, that reach each other by a relay alone, and the relay by a bad network: this program
stands between them and the relay and makes it so (PEER: checks/net/tailcat-peer, on 127.0.0.1). A lost piece of TCP is to an app a stall, so stalls stand for loss.
  far     300 ms there and back        slow   1 Mbit/s and 100 ms        crawl   64 kbit/s and 200 ms
  lossy   60 ms, and 3 of 100 pieces stall for 0.2 to 0.9 s, with all behind them
  cut     every connection is reset after 4 to 9 s, again and again
  hole    once, in the middle of the unlock, all connections go silent for good; new ones work
  away    the relay is away while both try to unlock: neither opens, and both are as they were
Two only when they are named, the direct way open, by tailcat alone and then beside iroh:
  shut    while both are open every UDP socket of both is shut from here, as a system does that takes them back: neither works on and on for it, each has new ones (but on a real Windows: see gone()), and what is saved after it arrives
  card    while both are open the network card is turned off and on. Windows alone, and as an administrator
On each: one shows a code, the other scans it, both open, each saves a login and each has to get the other's, and its changed password. In the end both hold every login with what was last saved.
Before that a vault is made on two new devices, twice, the relay at 64 kbit/s: by the relay alone, whose time is told, and with the direct way open, which has to take no more than MADE (20) s:
the code was just scanned, so the two may go directly.
Whoever calls sees to it that the programs reach no other machine (windows.yml: Windows' firewall). On Linux, to try it: APP_BY=env WINE_BY=what starts Wine, PATHS=wine."""
import json, os, pathlib, queue, random, shutil, socket, struct, subprocess, sys, threading, time
app, peer = (pathlib.Path(x).resolve() for x in sys.argv[1:3]); d = pathlib.Path(sys.argv[3]); d.mkdir(parents=True); d = d.resolve(); by = os.environ.get("APP_BY", "").split(); good = bad = 0
theirs = (lambda p: "Z:" + str(p)) if os.environ.get("PATHS") == "wine" else str
#          one way s, bytes/s, stalls, cut, seconds that an unlock and the exchange may take
NET = dict(good=(0, 0, 0, 0, 60), far=(0.075, 0, 0, 0, 90), slow=(0.025, 125_000, 0, 0, 90), crawl=(0.05, 8_000, 0, 0, 240), lossy=(0.015, 0, 0.03, 0, 150), cut=(0.005, 0, 0, 1, 240), hole=(0.005, 0, 0, 0, 180), away=(0, 0, 0, 0, 60))
GONE = ("shut", "card"); which = sys.argv[4:] or [k for k in NET if k != "good"]; random.seed(7)
def check(ok, what):
    global good, bad
    good, bad = good + bool(ok), bad + (not ok); print("ok  " if ok else "FAIL", what, flush=True)

class Front:
    """A port that is the relay's, badly."""
    def __init__(self, port):
        self.to, self.net, self.on, self.ways, self.n, self.resets = port, NET["good"], True, [], 0, 0
        self.l = socket.create_server(("127.0.0.1", 0), backlog=64); self.port = self.l.getsockname()[1]; threading.Thread(target=self.serve, daemon=True).start()
    def serve(self):
        while True:
            a = self.l.accept()[0]
            if not self.on: self.reset(a); continue
            try: b = socket.create_connection(("127.0.0.1", self.to))
            except OSError: a.close(); continue
            self.n += 1; silent = threading.Event(); self.ways.append((a, b, silent))
            for s in (a, b): s.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1); s.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, 32768)
            for x, y in ((a, b), (b, a)): threading.Thread(target=self.carry, args=(x, y, silent, self.net), daemon=True).start()
            if self.net[3]: threading.Timer(random.uniform(4, 9), self.reset, (a, b)).start()
    def reset(self, *all_):
        self.resets += 1
        for s in all_:
            try: s.setsockopt(socket.SOL_SOCKET, socket.SO_LINGER, struct.pack("hh" if os.name == "nt" else "ii", 1, 0)); s.close()
            except OSError: pass
    def carry(self, a, b, silent, net):
        delay, rate, stall = net[:3]; q = queue.Queue(maxsize=200)
        def out():
            free = 0
            while True:
                due, x = q.get()
                if stall and random.random() < stall: due = max(due, time.monotonic()) + random.uniform(0.2, 0.9)
                time.sleep(max(0, max(due, free) - time.monotonic()))
                if rate: free = time.monotonic() + len(x) / rate
                if silent.is_set(): continue
                try: b.sendall(x) if x else b.shutdown(socket.SHUT_WR)
                except OSError: return
                if not x: return
        threading.Thread(target=out, daemon=True).start()
        while True:
            try: x = a.recv(1400)
            except OSError: x = b""
            q.put((time.monotonic() + delay, x))
            if not x: return
    def silence(self): [w[2].set() for w in self.ways]
    def end(self): self.reset(*(s for w in self.ways for s in w[:2])); self.ways = []

relay = subprocess.Popen([str(peer), "serve", "-file", str(d / "real.json")], stdin=subprocess.PIPE, stdout=open(d / "relay.txt", "w"), stderr=subprocess.STDOUT)
for _ in range(200):
    try: real = json.loads((d / "real.json").read_text()); break
    except (OSError, ValueError): time.sleep(0.1)
else: sys.exit("FAIL no relay: " + (d / "relay.txt").read_text(errors="replace")[-800:])
front = Front(real["derp_tls_port"]); (d / "root.pem").write_text(real["derp_tls_cert"]); x = d / "x"; x.mkdir()
if os.environ.get("CERT"): subprocess.run([*os.environ["CERT"].split(), str(d / "root.pem")], check=True, stdout=subprocess.DEVNULL)
(d / "area.json").write_text(json.dumps({"RegionID": 900, "RegionCode": "test", "RegionName": "Test", "Nodes": [{"Name": "900a", "RegionID": 900, "HostName": "127.0.0.1", "IPv4": "127.0.0.1", "IPv6": "none", "STUNPort": -1, "DERPPort": front.port}]}))
V = "blood test one"; n = 0
def start(who, lines, ways=None):
    global n; n += 1; f = d / f"{n}{who}.txt"; f.write_text("\n".join(lines + ["end"]) + "\n", encoding="utf-8", newline="\n"); (d / who).mkdir(exist_ok=True)
    more = dict(VULTI_NET=ways or os.environ.get("WAYS", "tr"), VULTI_AREA=theirs(d / "area.json"), VULTI_ROOTS=theirs(d / "root.pem"), VULTI_XFER=theirs(x), VULTI_LINK=theirs(d / "nobody"), VULTI_THREADS="1", VULTI_STAMPS="1", VULTI_NAME={"a": "PC A", "b": "PC B"}.get(who, who))
    p = subprocess.Popen([*by, *([f"WENV={' '.join(f'{k}={v}'.replace(' ', '_') for k, v in more.items())}", os.environ["WINE_BY"]] if by else []), str(app), "walk", theirs(d / who), theirs(f)],
        env=dict(os.environ, **more), stdin=subprocess.DEVNULL, stdout=open(d / f"{n}{who}.log", "wb"), stderr=subprocess.STDOUT); p.log = d / f"{n}{who}.log"; return p
def end(what, *ps, most=600):
    wrong = []; until = time.time() + most
    for p in ps:
        try: p.wait(max(1, until - time.time()))
        except subprocess.TimeoutExpired: p.kill(); wrong.append(f"{p.log.name}: it did not end")
        t = p.log.read_text(encoding="utf-8", errors="replace"); wrong += [f"{p.log.name}: {l[:220]}" for l in t.splitlines() if l.startswith("FAIL") or "trap" in l]; wrong += [] if "ok   end" in t else [f"{p.log.name}: no end: {t[-400:]}"]
    check(not wrong, what + "".join("\n       " + w for w in wrong[:8])); return not wrong
def add(host, word): return ["nav\tadd", f"type\t#0\t{host}", "type\t#1\tada", f"type\t#2\t{word}", "press\tSave"]
def edit(host, word): return [f"openentry\t{host}", "press\tEdit", f"type\t#2\t{word}", "press\tSave", "sleep\t0.5"]
ALONE = ["wait\tlocked\t8", "drop\tpicture.png", "wait\temergencyopen\t20", f"type\tVault name\t{V}", "press\tOpen", "wait\tunlocked\t10"]
have = {"shared.example": "first word"}
def make(ways, most):
    """A vault on two new devices; how long from the code to both pages that tell its key."""
    front.net, front.on = NET["crawl"], True; code, name = f"made{ways}.png", f"blood test made {ways}"; saved = ["press\tSaved on my other device", "wait\tunlocked\t10", "press\tLock", "wait\tlocked\t10"]
    p = start("host" + ways, ["wait\tlocked\t8", "press\tAdd vault", "press\tThis computer, a phone", "press\tContinue", f"type\tVault name\t{name}", f"type\tVault name again\t{name}", "press\tCreate vault", "wait\tshowqr\t10", f"savekey\t{code}", "wait\temergencyformtrue\t400"] + saved + ["waitfile\tgone\t400"], ways)
    q = start("guest" + ways, ["wait\tlocked\t8", f"waitfile\t{code}\t60", f"drop\t{code}", "wait\temergencyformtrue\t400"] + saved, ways)
    while not (x / code).exists() and p.poll() is None and q.poll() is None: time.sleep(0.02)
    # The maker's app stays, locked: what it still has to send goes out. One that is ended at once leaves the other without it.
    t = time.time()
    while q.poll() is None and p.poll() is None and time.time() - t < 600: time.sleep(0.05)
    took = time.time() - t; (x / "gone").write_text(""); ok = end(f"a vault is made on two new devices, {'by the relay alone' if 'r' in ways else 'the direct way open'}, the relay at 64 kbit/s", p, q, most=60); (x / "gone").unlink()
    print(f"      made ({ways}): {took:.0f} s from the code to the end of both", flush=True)
    if most and ok: check(took <= most, f"made in {took:.0f} s, and may take {most}")
    front.end(); front.net = NET["good"]; time.sleep(1)
def round_(net, k):
    """One unlock on that network, and what each saves on it."""
    h, o = ("a", "b") if k % 2 else ("b", "a"); most = NET[net][4]; code = f"r{k}.png"; dark = net == "away"; front.net = NET[net]; front.n = front.resets = 0; front.on = True
    new = {w: f"{w}{k}.example" for w in "ab"}; word = {w: f"{w}{k} {random.getrandbits(40):x}" for w in "ab"}; changed = f"changed {k}"
    def both(w, other, edits):
        # The last word has to go out before its app locks. At 64 kbit/s with what is still on the way before it that took up to 7 s, and once more than 8 (26.64).
        # Who changes waits for the other's word that it came; a lock before that ends the session, and the change goes with the next unlock.
        got, done = [f"waitentry\tgot{k}.example\tthanks\t{most}"], [f"waitentry\tdone{k}.example\tsaid\t{most}", "sleep\t1", f"compare\tshared.example\tada\t{changed}\t"]
        return add(new[w], word[w]) + [f"waitentry\t{new[other]}\t{word[other]}\t{most}"] + (edit("shared.example", changed) + add(f"done{k}.example", "said") + got if edits else done + add(f"got{k}.example", "thanks") + [f"sleep\t{30 if net == 'crawl' else 8}"])
    lock = ["lock", "wait\tlocked\t10"]
    one = ["wait\tlocked\t20", "press\tUnlock", "wait\tnamefalse\t10", f"type\tVault name\t{V}", "press\tUnlock", "wait\thosting\t20", f"savekey\t{code}"]; two = ["wait\tlocked\t20", f"waitfile\t{code}\t60", f"drop\t{code}"]
    if dark:
        # Each is told the code's picture first; then the relay is gone. Neither may open.
        one += ["sleep\t45", "state", "tree", "press\tCancel", "wait\tlocked\t10"]; two = two[:2] + ["sleep\t3"] + two[2:] + ["sleep\t40", "state", "tree"]
    else: one += [f"wait\tunlocked\t{most}"] + both(h, o, True) + lock; two += [f"wait\tunlocked\t{most}"] + both(o, h, False) + lock
    t = time.time(); p, q = start(h, one), start(o, two)
    if net in ("hole", "away"):
        while not (x / code).exists() and p.poll() is None: time.sleep(0.02)
        if dark: front.on = False; front.end()
        else: time.sleep(0.4); front.silence()
    ok = end(f"{net}: " + ("neither opens, and nothing is said to be wrong with the vault" if dark else f"both open, each has what the other saved, and the change"), p, q, most=4 * most + 60)
    if dark: said = [r.log.read_text(encoding="utf-8", errors="replace") for r in (p, q)]; check(not any("screen unlocked" in s for s in said), "away: " + "; ".join(l[5:200].strip() for s in said for l in s.splitlines() if l.startswith("ok   state")))
    # After a bad round too: what was saved has to be on both in the end.
    else: have.update({new[w]: word[w] for w in "ab"}); have["shared.example"] = changed; have[f"done{k}.example"] = "said"; have[f"got{k}.example"] = "thanks"
    print(f"      {net}: {time.time() - t:.0f} s in all, {front.n} connections to the relay, {front.resets} reset", flush=True)
    if not ok:
        for r in (p, q): print(f"---- {r.log.name}\n" + r.log.read_text(encoding="utf-8", errors="replace")[-2500:])
    front.end(); time.sleep(1)
def sockets(p):
    """Copies of the UDP sockets of a process: what is done to one is done to its own."""
    if os.name != "nt":
        # Under Wine they are its server's, and so of both apps.
        import ctypes; C = ctypes.CDLL(None, use_errno=True); out = []
        for pid in subprocess.run(["pgrep", "-x", "wineserver64"], capture_output=True, text=True).stdout.split() or [p.pid]:
            h = os.pidfd_open(int(pid))
            for f in os.listdir(f"/proc/{pid}/fd"):
                try: s = os.readlink(f"/proc/{pid}/fd/{f}").startswith("socket:")
                except OSError: continue
                k = C.syscall(438, h, int(f), 0) if s else -1
                if k < 0: continue
                s = socket.socket(fileno=k); (out.append if s.type & 15 == socket.SOCK_DGRAM and s.family in (socket.AF_INET, socket.AF_INET6) else socket.socket.close)(s)
            os.close(h)
        return out
    import ctypes; from ctypes import wintypes as W
    K, S = ctypes.WinDLL("kernel32", use_last_error=True), ctypes.WinDLL("ws2_32"); out = []; told = {}
    K.DuplicateHandle.argtypes = [W.HANDLE, W.HANDLE, W.HANDLE, ctypes.POINTER(W.HANDLE), W.DWORD, W.BOOL, W.DWORD]; S.getsockopt.argtypes = [W.HANDLE, ctypes.c_int, ctypes.c_int, ctypes.c_void_p, ctypes.c_void_p]
    def ask(h, said):
        kind, size = ctypes.c_int(0), ctypes.c_int(4); r = S.getsockopt(h, 0xffff, 0x1008, ctypes.byref(kind), ctypes.byref(size)); said.append(kind.value if r == 0 else -S.WSAGetLastError())
    for v in range(4, 16384, 4):
        h = W.HANDLE()
        if not K.DuplicateHandle(W.HANDLE(int(p._handle)), W.HANDLE(v), W.HANDLE(-1), ctypes.byref(h), 0, False, 2): e = f"not copied, {ctypes.get_last_error()}"; told[e] = told.get(e, 0) + 1; continue
        # A pipe that somebody reads answers only when that read is over: such a question is left alone.
        said = []; t = threading.Thread(target=ask, args=(h, said), daemon=True); t.start(); t.join(0.3); e = said[0] if said else "no answer"; told[e] = told.get(e, 0) + 1
        if e == 2: out.append(h)
        # Winsock remembers a socket by its handle's number: one of TCP stays open here, or the next copy with that number would be taken for it. (closesocket might end the app's.)
        elif said and e != 1: ctypes.WinDLL("kernel32").CloseHandle(h)
    if not out: print(f"      no UDP socket found in {p.pid}: {told}; Windows' own list has {listed(p.pid)}", flush=True)
    return out
def listed(pid):
    """How many UDP sockets Windows says a process has."""
    r = subprocess.run(["netstat", "-ano", "-p", "udp"], capture_output=True, text=True).stdout + subprocess.run(["netstat", "-ano", "-p", "udpv6"], capture_output=True, text=True).stdout
    return sum(l.split()[-1:] == [str(pid)] for l in r.splitlines())
def shut(p):
    all_ = sockets(p); said = []
    for s in all_:
        if os.name == "nt":
            import ctypes; S = ctypes.WinDLL("ws2_32"); said.append(0 if S.shutdown(s, 2) == 0 else S.WSAGetLastError()); S.closesocket(s)
        else:
            try: s.shutdown(socket.SHUT_RDWR)
            except OSError: pass      # Linux says ENOTCONN of UDP, and does it
            s.close(); said.append(0)
    return said
def names(p):
    """Where each of them listens: 0.0.0.0:50123 or [::]:50124."""
    out = []
    for s in sockets(p):
        if os.name == "nt":
            import ctypes; S = ctypes.WinDLL("ws2_32"); S.getsockname.argtypes = [ctypes.c_void_p] * 3; a, n = ctypes.create_string_buffer(128), ctypes.c_int(128); r = S.getsockname(s, a, ctypes.byref(n)); b = a.raw; port = int.from_bytes(b[2:4], "big")
            out.append("?" if r else f"{socket.inet_ntoa(b[4:8])}:{port}" if b[0] == socket.AF_INET else f"[{socket.inet_ntop(socket.AF_INET6, b[8:24])}]:{port}"); S.closesocket(s)
        else: a = s.getsockname(); out.append(f"{a[0]}:{a[1]}" if s.family == socket.AF_INET else f"[{a[0]}]:{a[1]}"); s.close()
    return sorted(out)
ours = lambda all_: [x for x in all_ if x.startswith(("0.0.0.0:", "[::]:"))]
def used(p):
    """Seconds of a processor."""
    if os.name != "nt": f = open(f"/proc/{p.pid}/stat").read().rsplit(")", 1)[1].split(); return (int(f[11]) + int(f[12])) / os.sysconf("SC_CLK_TCK")
    import ctypes; t = [ctypes.c_ulonglong() for _ in range(4)]; ctypes.WinDLL("kernel32").GetProcessTimes(ctypes.c_void_p(int(p._handle)), *(ctypes.byref(x) for x in t)); return (t[2].value + t[3].value) / 1e7
def share(ps, secs):
    was, t = [used(p) for p in ps], time.time(); time.sleep(secs); return [(used(p) - w) / (time.time() - t) for p, w in zip(ps, was)]
def gone(what, ways, k):
    """Both are open and at rest; then their sockets or the card go; then each saves a login and gets the other's. A script waits half a minute for a file, so there are three."""
    h, o = "a", "b"; code, go = f"g{k}.png", f"go{k}"; front.net, front.on = NET["good"], True
    word = {f"{w}{k}{j}.example": f"{w}{k}{j} {random.getrandbits(40):x}" for w in "ab" for j in "xy"}; get = lambda w, j, most: [f"waitentry\t{w}{k}{j}.example\t{word[f'{w}{k}{j}.example']}\t{most}"]; put = lambda w, j: add(f"{w}{k}{j}.example", word[f"{w}{k}{j}.example"])
    def rest(w, other): return ["wait\tunlocked\t60"] + put(w, "x") + get(other, "x", 60) + [f"waitfile\t{go}{j}" for j in "123"] + put(w, "y") + get(other, "y", 90) + ["sleep\t8", "lock", "wait\tlocked\t10"]
    p = start(h, ["wait\tlocked\t20", "press\tUnlock", "wait\tnamefalse\t10", f"type\tVault name\t{V}", "press\tUnlock", "wait\thosting\t20", f"savekey\t{code}"] + rest(h, o), ways); q = start(o, ["wait\tlocked\t20", f"waitfile\t{code}\t60", f"drop\t{code}"] + rest(o, h), ways); both = (p, q)
    def has(r, j): return f"{'b' if r is p else 'a'}{k}{j}.example" in "".join(l for l in r.log.read_text(encoding="utf-8", errors="replace").splitlines() if "waitentry" in l)
    t = time.time()
    while time.time() - t < 120 and not all(has(r, "x") for r in both) and all(r.poll() is None for r in both): time.sleep(0.1)
    time.sleep(3); name = f"{what} ({ways})"; before = share(both, 4); was = [names(r) for r in both]; had = [len(ours(x)) for x in was]; check(min(had) > 0, f"{name}: both are open, with {had} UDP sockets for the network: {was}")
    (x / f"{go}1").write_text("")
    if what == "shut": said = [shut(r) for r in both]; check(all(x and not any(x) for x in said), f"{name}: each of them is shut: {said}")
    else:
        r = subprocess.run(["powershell", "-NoProfile", "-c", "$c = @(Get-NetAdapter -Physical | ? Status -eq Up); if (!$c) { exit 3 }; $c | Disable-NetAdapter -Confirm:$false -ErrorAction Stop; Start-Sleep 4; $off = @(Get-NetAdapter -Name $c.Name | ? Status -eq Up).Count; $c | Enable-NetAdapter -Confirm:$false -ErrorAction Stop; \"$($c.Count) off, $off of them still up\"; for ($i = 0; $i -lt 60; $i++) { if (Get-NetRoute -DestinationPrefix 0.0.0.0/0 -ErrorAction SilentlyContinue) { \"a way out after $i s\"; break }; Start-Sleep 1 }"], capture_output=True, text=True)
        check(r.returncode == 0 and " 0 of them still up" in r.stdout and "a way out" in r.stdout, f"{name}: the card was off and is on: {' '.join((r.stdout + r.stderr).split())[:300]}")
    (x / f"{go}2").write_text(""); at_once = share(both, 2); after = share(both, 6); there = [names(r) for r in both]; now = [len(ours(x)) for x in there]; told = lambda x: "/".join(f"{100 * y:.1f}" for y in x)
    print(f"      {name}: of a processor, in %: before {told(before)}, the first 2 s {told(at_once)}, then {told(after)}; sockets {had} before, {now} after: {there}", flush=True)
    check(max(after) < 0.1, f"{name}: neither works on and on for it"); check(now == had, f"{name}: each has as many sockets for the network as before")
    new = [not set(ours(a)) & set(ours(b)) for a, b in zip(was, there)]
    # Real Windows wakes nobody for a socket that was shut, so an app learns of it only when it sends there; nothing on Windows does that to an app by itself. Linux, and so Wine, calls it ready for ever.
    if what == "shut" and os.name == "nt": print(f"      {name}: new ones: {new}", flush=True)
    elif what == "shut": check(all(new), f"{name}: and they are new ones")
    (x / f"{go}3").write_text(""); t = time.time()
    while time.time() - t < 120 and not all(has(r, "y") for r in both) and all(r.poll() is None for r in both): time.sleep(0.05)
    t = time.time() - t; ok = end(f"{name}: what each saves after it the other gets, in {t:.1f} s", p, q, most=150)
    if ok: have.update(word)
    else:
        for r in both: print(f"---- {r.log.name}\n" + r.log.read_text(encoding="utf-8", errors="replace")[-2500:])
    front.end(); time.sleep(1)
try:
    if "MADE" not in os.environ or os.environ["MADE"] != "0": make("tr", 0); make("t", int(os.environ.get("MADE", "20")))
    (d / "a").mkdir(); create = (pathlib.Path(__file__).resolve().parents[2] / "blood/ui_app/scripts/create.txt").read_text(encoding="utf-8").splitlines()
    subprocess.run([*by, *([f"WENV=A=1", os.environ["WINE_BY"]] if by else []), str(app), "plain", theirs(d / "a/42-totp.png")], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    made = start("a", [l for l in create if l != "end"]); made.wait()
    for f in [*(d / "a").glob("*.png"), *x.glob("*.png")]: f.parent == x or shutil.copy(f, x)
    if end("a vault with one login", start("a", ALONE + add("shared.example", "first word") + ["waitentries\t1\t8", "sleep\t1", "press\tLock", "wait\tlocked\t5"])) and \
       end("its second device, by the relay", start("a", ALONE + ["waitquick\t10", "sleep\t0.6", "press\tAdd device", "press\tDevice. ", "wait\tshowqr\t10", "savekey\tadd.png", "wait\temergencyformtrue\t60", "sleep\t1", "state"]),
           start("b", ["wait\tlocked\t8", "waitfile\tadd.png\t60", "drop\tadd.png", "wait\temergencyformtrue,unlocked,finished,failed\t90", "sleep\t1", "state"])):
        for k, net in enumerate(which):
            if net in GONE: gone(net, "t", f"{k}t"); gone(net, "ti", f"{k}i")
            else: round_(net, k)
        front.net, front.on = NET["good"], True; k = len(which); round_("good", k)
        last = [f"compare\t{h}\tada\t{w}\t" for h, w in have.items()]
        p = start("a", ["wait\tlocked\t20", "press\tUnlock", "wait\tnamefalse\t10", f"type\tVault name\t{V}", "press\tUnlock", "wait\thosting\t20", "savekey\tlast.png", "wait\tunlocked\t60", "sleep\t3", f"waitentries\t{len(have)}\t30"] + last + ["lock", "wait\tlocked\t10"])
        q = start("b", ["wait\tlocked\t20", "waitfile\tlast.png\t60", "drop\tlast.png", "wait\tunlocked\t60", "sleep\t3", f"waitentries\t{len(have)}\t30"] + last + ["lock", "wait\tlocked\t10"]); end(f"at the end both hold all {len(have)} logins, each with what was last saved", p, q)
finally:
    relay.stdin.close()
    try: relay.wait(10)
    except subprocess.TimeoutExpired: relay.kill(); relay.wait()
    if "KEEP" not in os.environ: shutil.rmtree(d, ignore_errors=True)
print(f"{good} good, {bad} bad"); sys.exit(bad > 0)
