"""The released app's iroh (released.sh) by relay alone, the relay some ms away: released_time.py LIBVULTI_NET.so IROH_RELAY ROUNDS MS...
MS: a round trip between a device and the relay. The rows of ../../libtailcat/dialtime.py, medians in ms. Run it by ../../tailcat-peer/loopback.sh. Test keys alone."""
import ctypes as C
import collections
import json
import os
import socket
import statistics
import subprocess
import sys
import tempfile
import threading
import time

HERE = os.path.dirname(os.path.abspath(__file__))
lib, relay_bin, rounds, all_ms = sys.argv[1], os.path.abspath(sys.argv[2]), int(sys.argv[3]), [int(x) for x in sys.argv[4:]]
NEAR = 3443
if "VN_RELAYS" not in os.environ:
    # The library reads its relay once for each node: a process for each distance.
    with tempfile.TemporaryDirectory() as t:
        subprocess.run(["sh", f"{HERE}/../relay/certs.sh", t], check=True)
        for ms in all_ms:
            at = 4000 + ms
            open(f"{t}/r.toml", "w").write(f"""enable_relay = true
http_bind_addr = "127.0.0.1:{at + 1000}"
enable_metrics = false
enable_quic_addr_discovery = false
relay_urls = ["https://localhost:{at}./"]
[tls]
https_bind_addr = "127.0.0.1:{NEAR}"
hostname = "localhost"
cert_mode = "Manual"
manual_cert_path = "{t}/good.pem"
manual_key_path = "{t}/good.key"
prod_tls = false
""".replace("./", "/"))
            r = subprocess.Popen([relay_bin, "--config-path", f"{t}/r.toml"], stdout=open(f"{t}/log", "wb"), stderr=subprocess.STDOUT)
            time.sleep(0.7)
            if r.poll() is not None:
                sys.exit("the relay did not start: " + open(f"{t}/log").read()[-800:])
            env = {k: v for k, v in os.environ.items() if not k.lower().endswith("_proxy")}
            bad = subprocess.run([sys.executable, *sys.argv[:4], str(ms)], env={**env, "VN_RELAYS": f"https://localhost:{at}/", "VN_CA": f"{t}/ca.pem"}).returncode
            r.terminate(), r.wait()
            if bad:
                sys.exit(bad)
    sys.exit(0)

ms = all_ms[0]
relay = {"derp_tls_port": NEAR}
code = open(f"{HERE}/../../libtailcat/dialtime.py").read()
exec(code[code.index("dead = set()"):code.index("def host(l, ln)")])
proxy(ms / 2000, port=4000 + ms)
v = C.CDLL(os.path.abspath(lib))
for name, result, *args in (("vn_key_generate", None, C.c_char_p), ("vn_node_start", C.c_void_p, C.c_char_p, C.c_bool), ("vn_node_address", C.c_void_p, C.c_void_p, C.c_uint32), ("vn_node_dial", C.c_void_p, C.c_void_p, C.c_char_p, C.c_uint8, C.c_uint32, C.c_void_p),
                            ("vn_node_accept", C.c_void_p, C.c_void_p, C.c_uint8, C.c_uint32), ("vn_node_free", None, C.c_void_p), ("vn_conn_read", C.c_ssize_t, C.c_void_p, C.c_char_p, C.c_size_t, C.c_uint32),
                            ("vn_conn_write", C.c_bool, C.c_void_p, C.c_char_p, C.c_size_t), ("vn_conn_is_direct", C.c_bool, C.c_void_p), ("vn_conn_close", None, C.c_void_p), ("vn_conn_free", None, C.c_void_p), ("vn_last_error", C.c_void_p), ("vn_node_is_closed", C.c_bool, C.c_void_p)):
    f = getattr(v, name)
    f.restype, f.argtypes = result, args


def key():
    b = C.create_string_buffer(32)
    v.vn_key_generate(b)
    return b.raw


def read(c, n):
    out, b = b"", C.create_string_buffer(65536)
    while len(out) < n:
        k = v.vn_conn_read(c, b, min(65536, n - len(out)), 0)
        if k <= 0:
            return out
        out += b.raw[:k]
    return out


def talk(c):
    v.vn_conn_write(c, b"o" * 100, 100)
    while len(h := read(c, 9)) == 9:
        n = int.from_bytes(h[1:], "big")
        if h[:1] == b"u":
            read(c, n), v.vn_conn_write(c, b"k", 1)
        else:
            v.vn_conn_write(c, b"d" * n, n)


def serve(node):
    while not v.vn_node_is_closed(node):
        if c := v.vn_node_accept(node, 1, 500):
            threading.Thread(target=talk, args=(c,), daemon=True).start()


def started(k):
    n = v.vn_node_start(k, True)
    assert n
    return n


def reach(n):
    a = v.vn_node_address(n, 20000)
    assert a, "no address after 20 s"
    return C.string_at(a)


def dial(n, a, most=20000):
    c = v.vn_node_dial(n, a, 1, most, None)
    if not c:
        raise SystemExit("dial: " + C.string_at(v.vn_last_error()).decode()[:60])
    return c


clock = lambda: time.monotonic() * 1000
got = collections.defaultdict(list)
host_key = key()
for _ in range(rounds):
    t = clock()
    host = started(host_key)
    a = reach(host)
    got["a node's start until it has its relay"].append(clock() - t)
    threading.Thread(target=serve, args=(host,), daemon=True).start()
    time.sleep(1)
    t = clock()
    guest = started(key())
    c = dial(guest, a)
    got["dial by a node just begun"].append(clock() - t)
    read(c, 100)
    got["  and the host's first 100 bytes"].append(clock() - t)
    v.vn_conn_close(c)
    time.sleep(1)
    t = clock()
    c = dial(guest, a)
    got["dial by a node that stands"].append(clock() - t)
    read(c, 100)
    got["  and the host's first 100 bytes again"].append(clock() - t)
    assert not v.vn_conn_is_direct(c)
    for op, n in ((b"u", 100), (b"d", 100), (b"u", 100_000), (b"d", 100_000), (b"u", 1_000_000), (b"d", 1_000_000)):
        t = clock()
        v.vn_conn_write(c, op + n.to_bytes(8, "big") + (b"u" * n if op == b"u" else b""), 9 + (n if op == b"u" else 0))
        assert len(read(c, 1 if op == b"u" else n)) == (1 if op == b"u" else n)
        got[f"{'up' if op == b'u' else 'down'} {n}"].append(clock() - t)
    v.vn_conn_close(c)
    v.vn_node_free(host)
    time.sleep(1)
    # The device is off when it is dialled, and there again 4 s later.
    box = []
    d = threading.Thread(target=lambda: box.append((v.vn_node_dial(guest, a, 1, 10000, None), clock())))
    d.start()
    time.sleep(4)
    t = clock()
    host = started(host_key)
    threading.Thread(target=serve, args=(host,), daemon=True).start()
    d.join()
    got["dialled while off, back 4 s later: from then"].append(box[0][1] - t if box[0][0] else float("inf"))
    # Its server is dialled as it starts.
    v.vn_node_free(host)
    time.sleep(1)
    host = started(host_key)
    threading.Thread(target=serve, args=(host,), daemon=True).start()
    t = clock()
    dial(guest, a)
    got["dialled as it starts"].append(clock() - t)
    v.vn_node_free(host), v.vn_node_free(guest)
    time.sleep(0.5)
for k, x in got.items():
    print(f"{ms:4} ms  {k:46} {statistics.median(x):7.0f} = {statistics.median(x) / ms:5.1f}   ({min(x):.0f} to {max(x):.0f})", flush=True)
os._exit(0)
