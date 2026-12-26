"""The example between itself and Tailscale's own library: direct.py GO.so WAY RELAY_JSON (../libtailcat/live.sh ... direct WAY)."""
import base64
import pathlib
import subprocess

sys_path = str(pathlib.Path(__file__).resolve().parent / "../libtailcat")
import sys
sys.path.insert(0, sys_path)
import live
from live import *

go, way, relay = Lib(sys.argv[1]), sys.argv[2], json.load(open(sys.argv[3]))
roots = os.environ["SSL_CERT_FILE"]
open("region.json", "w").write(json.dumps(region(relay["derp_tls_port"])))


def serve(seconds, *more):
    if os.path.exists("address"):
        os.unlink("address")
    p = subprocess.Popen([way, "serve", "region.json", roots, "address", str(seconds), *more], stdout=subprocess.PIPE, text=True)
    while not os.path.exists("address") or not open("address").read():
        time.sleep(0.05)
    time.sleep(0.5)
    return p


def call(frames, size, *more, address="address"):
    try:
        p = subprocess.run([way, "call", address, roots, str(frames), str(size), *more], stdout=subprocess.PIPE, text=True, timeout=60)
    except subprocess.TimeoutExpired:
        ok("the example comes to its end", False, "not after 60 s")
        os._exit(1)
    return p.returncode, p.stdout.strip()


for more in ((), ("relay",)):
    s = serve(16, *more)
    rs = [call(300, 20_000, *more), call(1, 0, *more), call(3, 1 << 20, *more)]
    ts = []
    for i in range(6):
        t = threading.Thread(target=lambda: ts.append(call(50, 5000, *more)))
        t.start()
    for t in threading.enumerate()[1:]:
        t.join()
    p = subprocess.run([way, "stop", "address", roots, "60", "0", *more], stdout=subprocess.PIPE, text=True, timeout=60)
    ok(f"hung up in the middle of a dial, 60 times{' ' + more[0] if more else ''}; and the route", p.returncode == 0 and ('"endpoint":""' in p.stdout) == bool(more), p.stdout.strip())
    # An address with an iroh part, as the apps give out: one more pair at the end of the CBOR map.
    a = open("address").read()
    raw = bytearray(base64.urlsafe_b64decode(a[2:] + "=="))
    assert raw[0] >> 5 == 5 and raw[0] & 31 < 23
    raw[0] += 1
    vn = b"vn" + b"ab" * 32 + b",https://relay.example/"
    open("joined", "w").write("tc" + base64.urlsafe_b64encode(bytes(raw) + b"\x62vn\x78" + bytes([len(vn)]) + vn).decode().rstrip("="))
    r = call(5, 100, *more, address="joined")
    ok("  an address with an iroh part in it", r[0] == 0, r[1])
    c = U64(need(go.handle("client_new", J({"address": open("address").read()}))))
    d = go.handle("client_dial", c, go.token(10), 47823, 1)
    good = d[0] == OK
    for size in (1, 70_000, 1 << 20):
        f = size.to_bytes(4, "big") + os.urandom(size)
        good = good and go.write_all(d[1], NONE, f)[0] == OK and go.read_all(d[1], go.token(20), len(f))[1] == f
    ok(f"Go's client to the example{' ' + more[0] if more else ''}: frames back", good)
    go.close(d[1])
    big = go.handle("client_dial", c, go.token(10), 47823, 1)
    go.write_all(big[1], NONE, ((1 << 20) + 1).to_bytes(4, "big"))
    ok("  a frame that is too long ends the connection", go.read(big[1], go.token(5), 10)[0] not in (OK, TIMEOUT))
    go.close(c)
    out = s.communicate()[0].strip()
    for r in rs + ts:
        ok(f"the example to itself{' ' + more[0] if more else ''}", r[0] == 0, r[1])
    ok("  its server", s.returncode == 0, out)

g, address = server(go, relay["derp_tls_port"])
open("go", "w").write(address)
ln = U64(need(go.handle("server_listen", g, NONE, 47823, 1)))
threading.Thread(target=echoes, args=(go, ln), daemon=True).start()
r = call(100, 9_000, address="go")
ok("the example to Go's server", r[0] == 0, r[1])
hold = U64(need(go.handle("server_listen", g, NONE, 47824, 1)))
kept = []
threading.Thread(target=lambda: [kept.append(go.handle("listener_accept", hold, NONE)) for _ in range(10)], daemon=True).start()


def held(what, times, wait):
    try:
        p = subprocess.run([way, "hold", "go", roots, str(times), str(wait)], stdout=subprocess.PIPE, text=True, timeout=40)
        ok(what, p.returncode == 0, p.stdout.strip())
    except subprocess.TimeoutExpired as e:
        ok(what, False, "not over after 40 s: " + (e.stdout or b"").decode().strip())


held("hung up at once on one who never ends: over at once", 10, 0)
go.close(g)
held("hung up while it dials nobody: over at once", 5, 301)
held("  and before the dial began", 5, 1)
began = time.monotonic()
r = call(1, 10, address="go")
ok("nobody there: told after 10 s", r[0] == 1 and "over: 3" in r[1] and time.monotonic() - began < 12, r[1])
print("all as expected" if live.bad == 0 else f"{live.bad} FAILED", flush=True)
os._exit(live.bad > 0)
