"""Two homes (netlab.py) and a device in each, by either library: homes.py LIB server|client MODE FOLDER"""
import signal

from live import *

lib, role, mode, d = sys.argv[1:5]
os.chdir(d)
name = os.environ["NAME"]


def wait_for(f):
    for _ in range(400):
        if os.path.exists(f) and os.path.getsize(f):
            return time.sleep(0.2)
        time.sleep(0.05)
    sys.exit(f"{role}: no {f} after 20 s")


wait_for("real.json")
if os.environ.get("VN_ROOT") != role:
    open(f"{role}.pem", "w").write(json.load(open("real.json"))["derp_tls_cert"])
    os.environ["SSL_CERT_FILE"] = os.path.abspath(f"{role}.pem")
    os.environ["VN_ROOT"] = role
    os.execv(sys.executable, [sys.executable, *sys.argv])
relay = json.load(open("real.json"))
SLOW = 4430
IP = "198.51.100.1"
if role == "slow":
    code = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "dialtime.py")).read()
    exec("import collections\nimport socket\n" + code[code.index("dead = set()"):code.index("def host(l, ln)")])
    proxy(int(os.environ["MS"]) / 2000, IP, SLOW, IP)
    time.sleep(1000)
REGION = {"RegionID": 900, "RegionCode": "test", "Nodes": [
    {"Name": "900a", "RegionID": 900, "HostName": IP, "IPv4": IP, "IPv6": "none", "STUNPort": relay["stun_port"], "DERPPort": SLOW if os.environ.get("MS") else relay["derp_tls_port"]}]}
if not lib.endswith(".so"):
    # The road's own program (../road/main.blood), as two apps: automatic sync, and nothing is said on the session but its first word.
    import subprocess
    json.dump(REGION, open(f"{role}.area", "w"))
    p = subprocess.Popen([lib, role, "Mac", "47823", "none", f"{role}.area", f"{role}.pem", "t"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=open(f"{role}.err", "wb"), text=True)

    def tell(line):
        p.stdin.write(line + "\n")
        p.stdin.flush()
        return p.stdout.readline().strip()

    p.stdout.readline()
    if role == "server":
        tell("address 9000 address.tmp")
        tell("auto 1 0 1 0")
        os.rename("address.tmp", "address")
        sid = tell("met 60000").split()[1]
        up = time.monotonic()
        tell(f"keep {sid}:0"), tell(f"send {sid} h 0 100")
        said = tell(f"way {sid} direct 25000")
        open("host.tmp", "w").write(f"the host's {said} after {time.monotonic() - up:.2f} s")
        os.rename("host.tmp", "host")
        time.sleep(1000)
    wait_for("address")
    began = time.monotonic()
    tell("auto 0 1 1 1 2:address")
    sid = tell("met 60000").split()[1]
    up = time.monotonic()
    tell(f"keep {sid}:0")
    direct = tell(f"way {sid} direct 30000")
    took = time.monotonic() - up
    wait_for("host")
    hard = "hard" in mode and "cone" not in mode or "noudp" in mode
    ok(f"{mode}, {os.environ.get('MS', 0)} ms, road to road: a direct way within a second, or none where Go finds none", hard or direct == "way direct" and took < 1, f"session after {up - began:.2f} s, {direct} after {took:.2f} s, {open('host').read()}")
    os._exit(bad)
l = Lib(lib)
if role == "server":
    s, address = server(l, REGION)
    ln = U64(need(l.handle("server_listen", s, NONE, 47823, 1)))
    open("address.tmp", "w").write(address)
    os.rename("address.tmp", "address")
    echoes(l, ln)
wait_for("address")
c = U64(need(l.handle("client_new", J({"address": open("address").read()}))))
h = need(l.handle("client_dial", c, l.token(15), 47823, 1))
if os.environ.get("QUIET"):
    # Nothing is said but 100 bytes there and back at once, and again after each of these pauses: how long that takes tells which way it went.
    out = [there_and_back(l, h, 100)]
    for pause in map(float, os.environ["QUIET"].split(",")):
        time.sleep(pause)
        out.append(there_and_back(l, h, 100))
    print(f"{mode:10} {os.environ.get('MS', 0)} ms  {name:28} " + " ".join(f"{t * 1000:.0f}" for t in out), flush=True)
    os._exit(0)
if os.environ.get("SOON"):
    began, at = time.monotonic(), ""
    while time.monotonic() - began < 30 and not at:
        r = l.text("client_disco_ping", c, l.token(2))
        at = json.loads(r[1])["endpoint"] if r[0] == OK else ""
        there_and_back(l, h, 100)
        time.sleep(0.02)
    took = time.monotonic() - began
    t = there_and_back(l, h, 100)
    print(f"{mode:10} {os.environ.get('MS', 0)} ms  {name:28} {f'direct after {took:.2f} s' if at else 'the relay carries on, 30 s'}, then 100 B there and back in {t * 1000:.0f} ms", flush=True)
    os._exit(0)
want = mode in ("nat", "open", "lossy")
began, at = time.monotonic(), ""
while time.monotonic() - began < (15 if want else 8) and not at:
    r = l.text("client_disco_ping", c, l.token(2))
    at = json.loads(r[1])["endpoint"] if r[0] == OK else ""
    if there_and_back(l, h, 1000) is None:
        break
    time.sleep(0.02)
took = time.monotonic() - began
if want:
    host = "10.1.0.2" if mode == "open" else "198.51.100.2"
    ok(f"{mode}, {name}: a direct path", at.startswith(host + ":"), f"{at} after {took:.2f} s")
else:
    ok(f"{mode}, {name}: the relay carries on, no direct path in {took:.0f} s", at == "", at)
took = there_and_back(l, h, 16 << 20)
ok(f"{mode}, {name}: 16 MiB there and back", took, took and f"{(32 << 20) * 8 / took / 1e6:.0f} Mbit/s, both ways together")
if want:
    time.sleep(1 if os.environ.get("QUICK") else 35)
    # Longer than a router keeps a port nobody uses (30 s for one that was answered once).
    r = there_and_back(l, h, 1000)
    x = l.text("client_disco_ping", c, l.token(5))
    ok(f"{mode}, {name}: after silence", r is not None and x[0] == OK, f"{r and round(r, 3)} s, {json.loads(x[1])['endpoint'] if x[0] == OK else x}")
    if os.environ.get("RELAY_DIES"):
        open("stop", "w").write("x")
        time.sleep(3)
        import socket
        try:
            socket.create_connection((IP, relay["derp_tls_port"]), 2).close()
            ok("the relay is gone", False)
        except OSError:
            pass
        took = there_and_back(l, h, 4 << 20)
        ok(f"{mode}, {name}: the relay is gone, 4 MiB there and back", took, took and f"{took:.2f} s")
        time.sleep(9)
        r = l.handle("client_dial", c, l.token(5), 47823, 1)
        took = there_and_back(l, r[1], 1 << 20) if r[0] == OK else None
        ok(f"{mode}, {name}: a new connection 12 s later", took, "" if took else r)
    if os.environ.get("MOVES"):
        import netlink
        # The old address goes, and the relay's connection with it; the router gives another port.
        netlink.forget("eth", "10.2.0.2", 24)
        netlink.up("eth", "10.2.0.7", 24)
        netlink.default("10.2.0.1")
        began = time.monotonic()
        took = there_and_back(l, h, 1 << 20)
        ok(f"{mode}, {name}: another address, the same connection", took, f"1 MiB there and back {time.monotonic() - began:.1f} s after the change")
        at = ""
        while took and time.monotonic() - began < 40 and not at:
            r = l.text("client_disco_ping", c, l.token(2))
            at = json.loads(r[1])["endpoint"] if r[0] == OK else ""
            there_and_back(l, h, 1000)
            time.sleep(0.05)
        ok(f"{mode}, {name}: direct again", at != "", f"after {time.monotonic() - began:.1f} s")
os._exit(bool(bad) or __import__("live").bad > 0)
