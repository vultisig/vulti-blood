"""See between.sh. between.py GO.so RELAY_JSON HOST_COMMAND GUEST_COMMAND SECONDS"""
import pathlib
import shutil
import signal
import subprocess
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent / "../libtailcat"))
import live
from live import *

go, relay, host, guest, patience = Lib(sys.argv[1]), json.load(open(sys.argv[2])), sys.argv[3], sys.argv[4], float(sys.argv[5])
here = pathlib.Path.cwd()
(here / "region.json").write_text(json.dumps(region(relay["derp_tls_port"])))
(here / "roots.pem").write_text(relay["derp_tls_cert"])
PORTS = (47823, 47824)


def pump(a, b, count):
    while True:
        s, d, _ = go.read(a, NONE, 65536)
        if s != OK or go.write_all(b, NONE, d)[0] != OK:
            break
        count[0] += len(d)
    go.plain("conn_close_write", U64(b), NONE)


def between(address, seen):
    """The address of a server of Go's that hands on to the one at `address`."""
    s, mine = server(go, relay["derp_tls_port"])
    c = U64(need(go.handle("client_new", J({"address": address}))))

    def one(a, port):
        st, b = go.handle("client_dial", c, go.token(15), port, 1)
        if st != OK:
            seen.append(f"the host did not take a connection to {port}: {b}")
            go.close(a)
            return
        up, down = [0], [0]
        ts = [threading.Thread(target=pump, args=x) for x in ((a, b, up), (b, a, down))]
        for t in ts:
            t.start()
        for t in ts:
            t.join()
        seen.append(f"{port}: {up[0]} bytes to the host, {down[0]} back")
        go.close(a), go.close(b)

    def takes(port):
        ln = U64(need(go.handle("server_listen", s, NONE, port, 1)))
        while True:
            st, a = go.handle("listener_accept", ln, NONE)
            if st != OK:
                return
            threading.Thread(target=one, args=(a, port), daemon=True).start()

    for p in PORTS:
        threading.Thread(target=takes, args=(p,), daemon=True).start()
    time.sleep(1)
    return mine


def end(p):
    try:
        os.killpg(p.pid, signal.SIGKILL)
    except ProcessLookupError:
        pass
    p.wait()


def run(name, way, through):
    d = here / name
    shutil.rmtree(d, ignore_errors=True)
    names = {"region": here / "region.json", "roots": here / "roots.pem", "address": d / "address", "dial": d / "dial", "way": way}
    ps, seen = {}, []

    def begin(who, command):
        (d / who).mkdir(parents=True)
        for k, v in names.items():
            command = command.replace("{" + k + "}", str(v))
        ps[who] = subprocess.Popen(["sh", "-c", command], cwd=d / who, stdout=open(d / f"{who}.txt", "w"), stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL, start_new_session=True)

    said = lambda who: (d / f"{who}.txt").read_text()[-400:].strip()
    begin("host", host)
    until = time.monotonic() + 20
    while not (d / "address").exists() or not (d / "address").read_text().strip():
        if time.monotonic() > until or ps["host"].poll() is not None:
            end(ps["host"])
            return ok(name, False, f"the host wrote no address: {said('host')}")
        time.sleep(0.05)
    time.sleep(0.3)
    address = (d / "address").read_text().strip()
    (d / "dial").write_text(between(address, seen) if through else address)
    began = time.monotonic()
    begin("guest", guest)
    try:
        g = ps["guest"].wait(patience)
    except subprocess.TimeoutExpired:
        g = f"still there after {patience:.0f} s"
        end(ps["guest"])
    took = time.monotonic() - began
    try:
        h = ps["host"].wait(5 if g == 0 else 1)
    except subprocess.TimeoutExpired:
        h = "stopped by this script"
        end(ps["host"])
    time.sleep(0.5)
    ok(name, g == 0 and h in (0, "stopped by this script") and (not through or any("bytes" in x for x in seen)), f"guest {g}, host {h}, {took:.1f} s; " + "; ".join(seen))
    if g != 0 or h not in (0, "stopped by this script"):
        print("  host:", said("host"), "\n  guest:", said("guest"))


for name, way, through in (("relay", "relay", False), ("any", "any", False), ("go-relay", "relay", True), ("go-any", "any", True)):
    run(name, way, through)
print("all as expected" if live.bad == 0 else f"{live.bad} FAILED; what each said is in {here}", flush=True)
os._exit(live.bad > 0)
