"""What a switch from Go's library to Blood's could change, each case with both: parity.py GO.so BLOOD.so RELAY_JSON CASE [PAIR]
PAIR: server-client, as go-blood. Under live.sh: `live.sh GO.so BLOOD.so PEER SCRATCH with python3 .../parity.py GO.so BLOOD.so real.json CASE PAIR`.
Prints figures, and FAILED only where nothing came back; which library is better is for the reader.

  restart   the server ends and starts again with its stored keys: how long until the same client, and a new one, reach it
  many      60 clients at once, 100 kB there and back each, all held open
  hold      a line a second for 200 s: past two renewals of the tunnel's keys
  mute      the relay's connections stay open and carry nothing any more; new ones are good
  asleep    the client's process stands still for 200 s in the middle of a connection, as a machine that sleeps
  idle      an open connection with nothing to say for 60 s: processor time and wakeups of server and client together
  reset     300 connections, one after another, each hung up by the client over what it was sent; then a good one
  proxy     the way out is an HTTP proxy (HTTPS_PROXY), as in some companies: is it taken?
  oldtls    the relay speaks TLS 1.2 and nothing later (as some companies' filters in the way do)
  quiet     what a run writes to standard output and error, and whether a key or an address is in it
"""
import resource
import signal
import socket
import subprocess
import tempfile

import live
from live import *

GO, BLOOD, RELAY, case = sys.argv[1:5]
pair = sys.argv[5] if len(sys.argv) > 5 else "blood-blood"
relay = json.load(open(RELAY))
if os.environ.get("VN_AGAIN") != "1":
    # Go reads its environment when it is loaded: set before the process.
    env = dict(os.environ, VN_AGAIN="1")
    if case in ("mute", "proxy"):
        env["TS_DEBUG_NEVER_DIRECT_UDP"] = "1"
    os.execve(sys.executable, [sys.executable, *sys.argv], env)
paths = {"go": GO, "blood": BLOOD}
sn, cn = pair.split("-")
opened = {}


def lib(name):
    if name not in opened:
        opened[name] = Lib(paths[name])
    return opened[name]


def keys(l):
    k = json.loads(need(l.text("key_generate")))
    return {"key": k["private_key"], "preshared_key": k["preshared_key"]}


def serve(l, k, where=None):
    s, address = server(l, where or relay["derp_tls_port"], **k)
    ln = U64(need(l.handle("server_listen", s, NONE, 47823, 1)))
    threading.Thread(target=echoes, args=(l, ln), daemon=True).start()
    return s, address


def client(l, address, **k):
    return U64(need(l.handle("client_new", J({"address": address, **k}))))


def until(l, c, most):
    """Dials as the app does, 10 s each, until something comes back: the seconds, or None."""
    began = time.monotonic()
    while time.monotonic() - began < most:
        r = l.handle("client_dial", c, l.token(10), 47823, 1)
        if r[0] == OK:
            if there_and_back(l, r[1], 1000):
                return round(time.monotonic() - began, 2)
            l.close(r[1])
        else:
            time.sleep(0.2)
    return None


def restart():
    sl, cl = lib(sn), lib(cn)
    k = keys(sl)
    s, address = serve(sl, k)
    ck = keys(cl)["key"]
    c = client(cl, address, key=ck)
    first = until(cl, c, 20)
    need(sl.close(s))
    time.sleep(1)
    s, again = serve(sl, k)
    ok(f"{pair}: the stored keys give the same address", again == address)
    c2 = client(cl, address)
    new = until(cl, c2, 60)
    same = until(cl, c, 90)
    ok(f"{pair}: server started again", new is not None, f"first {first} s, a new client {new} s, the client from before {same if same is not None else 'not within 90'} s")
    cl.close(c)
    c3 = client(cl, address, key=ck)
    r = until(cl, c3, 60)
    ok(f"{pair}: a client started again with its own key", r is not None, f"{r} s")


def many():
    sl, cl = lib(sn), lib(cn)
    s, address = serve(sl, {})
    out = []

    def one():
        c = client(cl, address)
        r = cl.handle("client_dial", c, cl.token(25), 47823, 1)
        out.append((there_and_back(cl, r[1], 100_000) if r[0] == OK else None, c, r))

    began = time.monotonic()
    ts = [threading.Thread(target=one) for _ in range(60)]
    [t.start() for t in ts], [t.join() for t in ts]
    took = time.monotonic() - began
    good = [x for x in out if x[0]]
    held = sum(there_and_back(cl, x[2][1], 100) is not None for x in good)
    ok(f"{pair}: 60 clients at once", len(good) == 60 and held == 60, f"{len(good)} of 60 in {took:.1f} s, {held} still answer after it")


def hold():
    sl, cl = lib(sn), lib(cn)
    s, address = serve(sl, {})
    c = client(cl, address)
    h = need(cl.handle("client_dial", c, cl.token(10), 47823, 1))
    t = []
    for _ in range(200):
        t.append(there_and_back(cl, h, 60))
        if t[-1] is None:
            break
        time.sleep(1)
    good = [x for x in t if x is not None]
    ok(f"{pair}: a line a second for 200 s", len(good) == 200, f"{len(good)} of 200, slowest {max(good) * 1000:.0f} ms")


class Middle:
    """A relay's address of its own; `mute`: what is open stays open and carries nothing."""

    def __init__(self):
        self.l = socket.create_server(("127.0.0.1", 0), backlog=64)
        self.port, self.old, self.made = self.l.getsockname()[1], set(), 0
        threading.Thread(target=self.run, daemon=True).start()

    def run(self):
        while True:
            a, _ = self.l.accept()
            self.made += 1
            n = self.made
            b = socket.create_connection(("127.0.0.1", relay["derp_tls_port"]))
            for x, y in ((a, b), (b, a)):
                threading.Thread(target=self.carry, args=(n, x, y), daemon=True).start()

    def carry(self, n, a, b):
        try:
            while d := a.recv(65536):
                if n not in self.old:
                    b.sendall(d)
            b.shutdown(socket.SHUT_WR)
        except OSError:
            pass

    def mute(self):
        self.old = set(range(1, self.made + 1))


def mute():
    sl, cl = lib(sn), lib(cn)
    m = Middle()
    s, address = serve(sl, {}, m.port)
    c = client(cl, address)
    h = need(cl.handle("client_dial", c, cl.token(10), 47823, 1))
    assert there_and_back(cl, h, 1000)
    before = m.made
    m.mute()
    began = time.monotonic()
    took = [None]
    t = threading.Thread(target=lambda: took.__setitem__(0, there_and_back(cl, h, 1000)), daemon=True)
    t.start()
    t.join(290)
    ok(f"{pair}: the relay goes mute", took[0] is not None, f"the same connection goes on after {took[0] and round(took[0])} s; {m.made - before} new connections to the relay")


def asleep():
    if len(sys.argv) > 6:
        l = lib(cn)
        c = client(l, open(sys.argv[6]).read())
        h = need(l.handle("client_dial", c, l.token(10), 47823, 1))
        assert there_and_back(l, h, 1000)
        print("open", flush=True)
        for line in sys.stdin:
            began = time.monotonic()
            out = [None]
            t = threading.Thread(target=lambda: out.__setitem__(0, there_and_back(l, h, 1000)), daemon=True)
            t.start()
            t.join(60)
            same = out[0]
            new = until(l, c, 60)
            other = until(l, client(l, open(sys.argv[6]).read()), 60)
            print(json.dumps([same, new, other]), flush=True)
        os._exit(0)
    s, address = serve(lib(sn), {})
    open("asleep-address", "w").write(address)
    p = subprocess.Popen([sys.executable, *sys.argv, "asleep-address"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
    assert p.stdout.readline() == "open\n"
    os.kill(p.pid, signal.SIGSTOP)
    time.sleep(200)
    os.kill(p.pid, signal.SIGCONT)
    p.stdin.write("now\n"), p.stdin.flush()
    same, new, other = json.loads(p.stdout.readline())
    ok(f"{pair}: the client awake after 200 s", other is not None, f"the same connection {same and round(same, 2)} s, a new one of the same client {new} s, a new client {other} s")
    p.kill()


def idle():
    sl, cl = lib(sn), lib(cn)
    s, address = serve(sl, {})
    c = client(cl, address)
    h = need(cl.handle("client_dial", c, cl.token(10), 47823, 1))
    assert there_and_back(cl, h, 1000)
    time.sleep(50)  # what follows a dial is over

    def used():
        r = resource.getrusage(resource.RUSAGE_SELF)
        n = sum(int(re.search(r"voluntary_ctxt_switches:\s+(\d+)", open(f"/proc/self/task/{t}/status").read())[1]) for t in os.listdir("/proc/self/task"))
        return r.ru_utime + r.ru_stime, n

    a = used()
    time.sleep(60)
    b = used()
    rss = int(re.search(r"VmRSS:\s+(\d+)", open("/proc/self/status").read())[1])
    ok(f"{pair}: 60 s with nothing to say", True, f"{(b[0] - a[0]) * 1000:.0f} ms of processor, {b[1] - a[1]} waits, {len(os.listdir('/proc/self/task'))} threads, {rss // 1024} MB with Python")


def reset():
    sl, cl = lib(sn), lib(cn)
    s, address = server(sl, relay["derp_tls_port"], **keys(sl))
    ln = U64(need(sl.handle("server_listen", s, NONE, 47823, 1)))
    seen, good = {}, []

    def one(h):
        # Told by its first byte: g is echoed, x gets more than it will read.
        first = sl.read_all(h, NONE, 1)
        if first[1] == b"g":
            sl.write_all(h, NONE, b"g")
        else:
            sl.write_all(h, NONE, b"y" * 1000)
        r = sl.read_all(h, NONE, 1)
        seen[r[0]] = seen.get(r[0], 0) + 1
        sl.close(h)

    def serve():
        while True:
            r, h = sl.handle("listener_accept", ln, NONE)
            if r != OK:
                return
            threading.Thread(target=one, args=(h,), daemon=True).start()
    threading.Thread(target=serve, daemon=True).start()
    c = client(cl, address)
    done = 0
    for i in range(301):
        r = cl.handle("client_dial", c, cl.token(10), 47823, 1)
        if r[0] != OK:
            break
        cl.write_all(r[1], NONE, b"x" if i < 300 else b"g")
        if i < 300:
            # Some of it has come and is not read.
            cl.read_all(r[1], NONE, 1)
            done += 1
        else:
            good.append(cl.read_all(r[1], NONE, 1)[1])
        cl.close(r[1])
    time.sleep(1)
    ok(f"{pair}: 300 hung up over what they were sent, and then a good one", done == 300 and good == [b"g"], f"{done}, {good}; how the server's reads ended: {seen}")


def proxy():
    import fcntl
    ip = "10.9.1.1"
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    for n, x in ((0x8916, ip), (0x891C, "255.255.255.0")):
        fcntl.ioctl(s, n, struct_req("lo:1", x))
    seen = []
    l = socket.create_server((ip, 8899), backlog=16)

    def one(a):
        head = b""
        while b"\r\n\r\n" not in head:
            d = a.recv(4096)
            if not d:
                return
            head += d
        seen.append(head.split(b"\r\n")[0].decode())
        host, port = head.split(b" ")[1].decode().rsplit(":", 1)
        b = socket.create_connection((host, int(port)))
        a.sendall(b"HTTP/1.1 200 OK\r\n\r\n")
        for x, y in ((a, b), (b, a)):
            threading.Thread(target=pump, args=(x, y), daemon=True).start()

    def run():
        while True:
            threading.Thread(target=one, args=(l.accept()[0],), daemon=True).start()

    threading.Thread(target=run, daemon=True).start()
    p = subprocess.Popen([sys.argv[6], "serve", "-file", "proxied.json"], stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, env=dict(os.environ, VN_RELAY_IP=ip))
    for _ in range(200):
        if os.path.exists("proxied.json") and os.path.getsize("proxied.json"):
            break
        time.sleep(0.05)
    time.sleep(0.3)
    r = json.load(open("proxied.json"))
    where = {"RegionID": 900, "RegionCode": "test", "Nodes": [{"Name": "900a", "RegionID": 900, "HostName": ip, "IPv4": ip, "IPv6": "none", "STUNPort": -1, "DERPPort": r["derp_tls_port"]}]}
    open("proxied.pem", "w").write(r["derp_tls_cert"])
    code = f"import sys; sys.path.insert(0, {os.path.dirname(os.path.abspath(__file__))!r}); sys.argv = ['x']\nfrom live import *\nl = Lib({paths[cn]!r}); s, a = server(l, {where!r})\nln = U64(need(l.handle('server_listen', s, NONE, 47823, 1)))\nthreading.Thread(target=echoes, args=(l, ln), daemon=True).start()\nc = U64(need(l.handle('client_new', J({{'address': a}}))))\nr = l.handle('client_dial', c, l.token(10), 47823, 1)\nprint(r[0] == OK and there_and_back(l, r[1], 1000) is not None, flush=True)\nos._exit(0)"
    out = subprocess.run([sys.executable, "-c", code], capture_output=True, text=True, env=dict(os.environ, SSL_CERT_FILE=os.path.abspath("proxied.pem"), HTTPS_PROXY=f"http://{ip}:8899", https_proxy="", NO_PROXY="", no_proxy=""))
    print(f"{cn:6} came through: {out.stdout.strip() or out.stderr[-200:]}; asked the proxy {len(seen)} times {seen[:1]}", flush=True)
    p.stdin.close()


def oldtls():
    """sys.argv[6]: tailcat-peer. Its relay's plain port, behind TLS 1.2 made here."""
    import ssl
    p = subprocess.Popen([sys.argv[6], "serve", "-plain", "-relayed", "-file", "plain.json"], stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    for _ in range(200):
        if os.path.exists("plain.json") and os.path.getsize("plain.json"):
            break
        time.sleep(0.05)
    time.sleep(0.3)
    plain = json.load(open("plain.json"))["derp_plain_port"]
    x = lambda c: subprocess.run(c, shell=True, check=True, capture_output=True)
    x("openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -keyout oca.key -out oca.pem -days 9 -subj /CN=test-ca")
    x("openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -keyout old.key -out old.csr -subj /CN=127.0.0.1")
    x("printf 'subjectAltName=IP:127.0.0.1' > old.ext && openssl x509 -req -in old.csr -CA oca.pem -CAkey oca.key -CAcreateserial -days 9 -extfile old.ext -out old.pem")
    for most in (ssl.TLSVersion.TLSv1_3, ssl.TLSVersion.TLSv1_2):
        ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        ctx.load_cert_chain("old.pem", "old.key")
        ctx.maximum_version = most
        l = socket.create_server(("127.0.0.1", 0), backlog=16)

        def one(a):
            try:
                a = ctx.wrap_socket(a, server_side=True)
            except (ssl.SSLError, OSError):
                return
            b = socket.create_connection(("127.0.0.1", plain))
            threading.Thread(target=pump, args=(a, b), daemon=True).start(), pump(b, a)

        def run():
            while True:
                threading.Thread(target=one, args=(l.accept()[0],), daemon=True).start()

        threading.Thread(target=run, daemon=True).start()
        port = l.getsockname()[1]
        code = f"import sys; sys.path.insert(0, {os.path.dirname(os.path.abspath(__file__))!r}); sys.argv = ['x']\nfrom live import *\nl = Lib({paths[cn]!r}); s, a = server(l, {port})\nln = U64(need(l.handle('server_listen', s, NONE, 47823, 1)))\nthreading.Thread(target=echoes, args=(l, ln), daemon=True).start()\nc = U64(need(l.handle('client_new', J({{'address': a}}))))\nr = l.handle('client_dial', c, l.token(10), 47823, 1)\nprint(r[0] == OK and there_and_back(l, r[1], 1000) is not None or r, flush=True)\nos._exit(0)"
        out = subprocess.run([sys.executable, "-c", code], capture_output=True, text=True, env=dict(os.environ, SSL_CERT_FILE=os.path.abspath("oca.pem")))
        print(f"{cn:6} relay up to {most.name}: {out.stdout.strip() or out.stderr[-300:]}", flush=True)
    p.stdin.close()


def struct_req(name, ip):
    import struct
    return struct.pack("16sH2s4s8s", name.encode(), socket.AF_INET, b"\0\0", socket.inet_aton(ip), b"")


def pump(a, b):
    try:
        while d := a.recv(65536):
            b.sendall(d)
        b.shutdown(socket.SHUT_WR)
    except OSError:
        pass


def quiet():
    """Run in a process of its own whose two outputs are kept; the harness's own lines are not among them."""
    if len(sys.argv) > 6:
        l = lib(cn)
        k = keys(l)
        s, address = serve(l, k)
        ck = keys(l)
        c = client(l, address, key=ck["key"])
        h = need(l.handle("client_dial", c, l.token(10), 47823, 1))
        assert there_and_back(l, h, 1000)
        l.text("client_disco_ping", c, l.token(3))
        # A relay that is refused, one that is not there, and an address that is none.
        for where in ({"RegionID": 900, "Nodes": [{"Name": "x", "RegionID": 900, "HostName": "127.0.0.1", "IPv4": "127.0.0.1", "IPv6": "none", "STUNPort": -1, "DERPPort": 9}]},):
            x = U64(need(l.handle("server_new", J({"region": where, **keys(l)}))))
            l.plain("server_start", x, l.token(3)), time.sleep(2)
        l.handle("client_new", J({"address": address[:-5]}))
        l.close(c), l.close(s)
        json.dump([k["key"], k["preshared_key"], ck["key"], address], open(sys.argv[6], "w"))
        os._exit(0)
    p = subprocess.run([sys.executable, *sys.argv, "quiet-secrets"], capture_output=True, text=True)
    out = p.stdout + p.stderr
    secrets = json.load(open("quiet-secrets"))
    os.unlink("quiet-secrets")
    found = [i for i, s in enumerate(secrets) if s in out or s.split(":")[-1] in out or s.split(":")[-1][:20] in out]
    ok(f"{cn}: nothing secret is written", not found and p.returncode == 0, f"{len(out)} bytes written, secrets in it: {found}; {out[:300]!r}")


globals()[case]()
os._exit(live.bad > 0)
