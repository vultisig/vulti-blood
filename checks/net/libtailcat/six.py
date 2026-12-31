"""Direct paths by IPv6, Blood to Blood: six.py BLOOD.so PEER [CASE ...], under live.sh (`six`), as root in its namespace.
The kernel of the machine this was written on has no IPv6. So the sockets are six.c's: what the library asks of the system for IPv6 is all real,
and goes over IPv4 below. Go asks the kernel by itself and cannot be had this way: with it, on a Mac (reports/net/direct.md)."""
import fcntl
import socket
import struct
import subprocess

import live
from live import *

RELAY, SERVER, CLIENT, STUN6 = "10.9.1.1", "10.9.1.2", "10.9.1.3", "10.9.1.4"
six = lambda ip: socket.inet_ntop(socket.AF_INET6, bytes.fromhex("20010db800000000") + socket.inet_aton(ip) + b"wwww")
STRAY = socket.inet_ntoa(b"wwww")  # what an IPv6 address here is if its end is taken for IPv4


def side(what, path, *a):
    l = Lib(path)
    if what == "serve":
        s, address = server(l, json.loads(a[0]))
        ln = U64(need(l.handle("server_listen", s, NONE, 47823, 1)))
        threading.Thread(target=echoes, args=(l, ln), daemon=True).start()
        print(address, flush=True)
        sys.stdin.readline()
    else:
        c = U64(need(l.handle("client_new", J({"address": a[0]}))))
        st, h = l.handle("client_dial", c, l.token(15), 47823, 1)
        good = st == OK and there_and_back(l, h, 300_000) is not None
        end, began = "", time.monotonic()
        while good and not end and time.monotonic() - began < float(a[1]):
            r = l.text("client_disco_ping", c, l.token(2))
            end = json.loads(r[1])["endpoint"] if r[0] == OK else ""
            there_and_back(l, h, 1000)
            time.sleep(0.05)
        took = there_and_back(l, h, 16 << 20) if good else None
        print(json.dumps([good, end, time.monotonic() - began, took]), flush=True)
    os._exit(0)


if sys.argv[1] == "side":
    side(*sys.argv[2:])
lib, peer = sys.argv[1:3]
other = os.environ.get("VN_CLIENT", lib)  # the client by another build
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
for i, ip in enumerate((RELAY, SERVER, CLIENT, STUN6), 1):
    for n, x in ((0x8916, ip), (0x891C, "255.255.255.255")):
        fcntl.ioctl(s, n, struct.pack("16sH2s4s8s", f"lo:{i}".encode(), socket.AF_INET, b"", socket.inet_aton(x), b""))
shim = os.path.abspath("six.so")
subprocess.run(["cc", "-shared", "-fPIC", "-O1", "-Wall", "-Werror", "-o", shim, os.path.join(os.path.dirname(os.path.abspath(__file__)), "six.c"), "-ldl"], check=True)
p = subprocess.Popen([peer, "serve", "-file", "six.json"], stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, env=dict(os.environ, VN_RELAY_IP=RELAY))
while not (os.path.exists("six.json") and os.path.getsize("six.json")):
    time.sleep(0.05)
time.sleep(0.3)
r = json.load(open("six.json"))
open("six.pem", "w").write(r["derp_tls_cert"])
asked = []


def stun():
    """Tells who asks by IPv6 its address, as the relay's would."""
    u = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    u.bind((STUN6, r["stun_port"]))
    while True:
        d, (ip, port) = u.recvfrom(2048)
        if len(d) < 20 or d[:2] != b"\0\1":
            continue
        asked.append(ip)
        mask = d[4:20]
        a = bytes(x ^ y for x, y in zip(socket.inet_pton(socket.AF_INET6, six(ip)), mask))
        u.sendto(b"\1\1" + struct.pack(">H", 24) + mask + struct.pack(">HHBBH", 0x20, 20, 0, 2, port ^ 0x2112) + a, (ip, port))


threading.Thread(target=stun, daemon=True).start()
# What each side has, the relay's addresses, what the direct address has to begin with ("" for none), and whether STUN is asked by IPv6.
CASES = {
    "IPv6 alone gets through directly": ({"SIX_NO4": "1"}, {"SIX_NO4": "1"}, RELAY, "[" + six(SERVER) + "]:", True),
    "the same, and only STUN tells the address": ({"SIX_NO4": "1", "SIX_UNTOLD": "1"}, {"SIX_NO4": "1", "SIX_UNTOLD": "1"}, RELAY, "[" + six(SERVER) + "]:", True),
    "both do": ({}, {}, RELAY, "", True),
    "a network with IPv6 alone, the relay too": ({"SIX_NO4": "1"}, {"SIX_NO4": "1"}, "none", "[" + six(SERVER) + "]:", True),
    "the client has no IPv6 and is told of the server's": ({}, {"SIX_NONE": "1"}, RELAY, "10.9.1.", True),
    "neither has IPv6": ({"SIX_NONE": "1"}, {"SIX_NONE": "1"}, RELAY, "1", False),  # 10.9.1.1 or 127.0.0.1: here all is on the loopback interface
    "nothing in common: by the relay": ({"SIX_NO4": "1"}, {"SIX_NONE": "1"}, RELAY, None, True),
}
if __name__ == "__main__":
    for case in sys.argv[3:] or CASES:
        a, b, v4, want, stuns = CASES[case]
        asked.clear()
        node = {"Name": "900a", "RegionID": 900, "HostName": RELAY, "IPv4": v4, "IPv6": six(STUN6 if v4 != "none" else RELAY), "STUNPort": r["stun_port"] if v4 != "none" else -1, "DERPPort": r["derp_tls_port"]}
        area = {"RegionID": 900, "RegionCode": "test", "Nodes": [node]}

        def start(ip, more, *x):
            for f in (f"log-{ip}",):
                if os.path.exists(f):
                    os.unlink(f)
            return subprocess.Popen([sys.executable, os.path.abspath(__file__), "side", *x], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True,
                                    env=dict(os.environ, SSL_CERT_FILE=os.path.abspath("six.pem"), LD_PRELOAD=shim, SIX_IP=ip, SIX_LOG=os.path.abspath(f"log-{ip}"), **more))
        x = start(SERVER, a, "serve", lib, json.dumps(area))
        y = start(CLIENT, b, "dial", other, x.stdout.readline().strip(), "3" if want is None else "8")
        good, end, after, took = json.loads(y.communicate(timeout=60)[0] or "[false, null, 0, null]")
        x.stdin.write("\n"), x.stdin.flush(), x.wait(10)
        strays = [f for f in (f"log-{SERVER}", f"log-{CLIENT}") if os.path.exists(f) and STRAY in open(f).read()]
        ok(case, good and took and (end == "" if want is None else end.startswith(want) and end != "" and after < 3) and not strays and (v4 == "none" or bool(asked) == stuns),
           f"{end or 'by the relay'} after {after:.2f} s, 16 MiB in {took and round(took, 2)} s; STUN by IPv6 {len(asked)} times; sent to nobody's address: {strays or 'nothing'}")
    p.stdin.close()
    sys.exit(live.bad != 0)
