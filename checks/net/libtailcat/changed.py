"""The system says that the network has changed: changed.py GO.so BLOOD.so RELAY_JSON, under live.sh (`changed`), as root in its namespace.
A server of each library behind a forwarder that counts its connections to the relay; then this machine gets another address, loses it, and gets
one by a call from the app (VN_ROAD: ../road's program). How soon the library goes to the relay anew, as from the new network. The time until data
flows again between two homes, all four pairings: `MOVES=1 homes.sh`."""
import resource
import signal
import socket
import subprocess

import live
import netlink
from live import *

if sys.argv[1] == "one":
    l = Lib(sys.argv[2])
    s, address = server(l, json.loads(sys.argv[3]))
    print("on", flush=True)
    sys.stdin.readline()
    u = resource.getrusage(resource.RUSAGE_SELF)
    print(json.dumps([u.ru_utime + u.ru_stime, u.ru_nvcsw]), flush=True)
    os._exit(0)
paths = {"go": sys.argv[1], "blood": sys.argv[2]}
relay = json.load(open(sys.argv[3]))["derp_tls_port"]
met = []


def pump(a, b):
    try:
        while d := a.recv(65536):
            b.sendall(d)
    except OSError:
        pass
    for x in (a, b):
        try:
            x.shutdown(socket.SHUT_RDWR)
        except OSError:
            pass


at = socket.create_server(("127.0.0.1", 0), backlog=64)


def forward():
    while True:
        a = at.accept()[0]
        met.append(time.monotonic())
        b = socket.create_connection(("127.0.0.1", relay))
        for x, y in ((a, b), (b, a)):
            threading.Thread(target=pump, args=(x, y), daemon=True).start()


threading.Thread(target=forward, daemon=True).start()
WHERE = region(at.getsockname()[1])


def add(ip):
    netlink.up("lo", ip, 32)


def after(f, most):
    """f, and how long until the next connection to the relay; None: none came."""
    n, began = len(met), time.monotonic()
    f()
    while time.monotonic() - began < most:
        if len(met) > n:
            return met[n] - began
        time.sleep(0.01)
    return None


def said(x):
    return "none" if x is None else f"{x:.2f} s"


# ../road/broken.py gives one library twice: the road alone then.
for name in paths if sys.argv[1] != sys.argv[2] else ():
    p = subprocess.Popen([sys.executable, os.path.abspath(__file__), "one", paths[name], json.dumps(WHERE)], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
    p.stdout.readline()
    time.sleep(3)
    ours = name == "blood"
    a = after(lambda: add("10.9.7.1"), 8)
    ok(f"{name}: another address", not ours or a is not None and a < 0.5, f"to the relay anew: {said(a)}")
    time.sleep(2)
    # Two at once: the first is followed, the second within the second after it.
    b = after(lambda: (netlink.forget("lo", "10.9.7.1", 32), add("10.9.7.2")), 8)
    ok(f"{name}: one goes and another comes", not ours or b is not None and b < 1.5, said(b))
    time.sleep(3)
    # A route that is none of ours, eight times: words, and nothing for the relay to know.
    n = len(met)
    for _ in range(8):
        netlink.nl(24, 0x400 | 0x200, netlink.route_of("10.77.0.0", 16))
        netlink.nl(25, 0, netlink.route_of("10.77.0.0", 16))
        time.sleep(0.3)
    ok(f"{name}: words that change nothing", not ours or len(met) == n, f"{len(met) - n} new connections")
    p.stdin.write("\n"), p.stdin.flush()
    cpu, waits = json.loads(p.stdout.readline())
    print(f"        {name}: {cpu:.3f} s of processor, {waits} waits in all")
    p.wait(20)
    netlink.forget("lo", "10.9.7.2", 32)
if "VN_ROAD" in os.environ:
    open("area.json", "w").write(json.dumps(WHERE))
    for how in ("told", "not told", "no such word"):
        hears, says = socket.socketpair()
        env = dict(os.environ)
        if how != "no such word":
            env["ROAD_CHANGES"] = str(hears.fileno())
        p = subprocess.Popen([os.environ["VN_ROAD"], "Mac", "_vbroad._tcp", "0", "none", "area.json", os.environ["SSL_CERT_FILE"], "t"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, env=env, pass_fds=[hears.fileno()])
        p.stdout.readline()
        p.stdin.write("address 8000 changed-address\n"), p.stdin.flush()
        p.stdout.readline()
        time.sleep(3)
        if how == "told":
            a = after(lambda: (add("10.9.7.3"), says.send(b"xyz")), 8)
            ok("road: another address, and the app says so", a is not None and a < 0.5, said(a))
            time.sleep(2)
            # Nothing new, said often: nothing is done.
            n = len(met)
            [(says.send(b"x"), time.sleep(0.05)) for _ in range(40)]
            time.sleep(1.5)
            ok("road: said forty times for nothing", len(met) == n, f"{len(met) - n} new connections")
        elif how == "no such word":
            a = after(lambda: add("10.9.7.3"), 8)
            ok("road: nobody says so: it looks every 5 s", a is not None and a < 5.5, said(a))
        else:
            says.send(b"x")
            time.sleep(1.5)
            a = after(lambda: add("10.9.7.3"), 8)
            ok("road: once it was told, it looks seldom by itself", a is None, said(a))
        p.stdin.write("end\n"), p.stdin.flush()
        p.wait(20)
        netlink.forget("lo", "10.9.7.3", 32)
sys.exit(live.bad != 0)
