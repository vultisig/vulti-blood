"""A relay that is not trusted: refused.py GO.so BLOOD.so RELAY_JSON, SSL_CERT_FILE its root (written over here).
Each case in a process of its own for each library: the same statuses, and what Blood says besides."""
import subprocess

import live
from live import *

CASES = {
    "another root": "not trusted here",
    "an empty file": "no root certificates",
    "no file": "no root certificates",
    "a root nobody may use": "no root certificates",
    "a relay that is not there": None,
    "a relay that is trusted": None,
    "a relay or filter with TLS 1.2 alone": "speaks no TLS 1.3",
    "a relay or filter that hangs up": "ended the connection before it was secured",
    "a relay or filter that cuts": "ended the connection before it was secured",
}
CALLS = ("start", "info", "listen", "accept", "ping", "disco_ping", "dial")


def made(bits, days=9):
    return subprocess.run(f"openssl req -x509 -newkey rsa:{bits} -nodes -keyout /dev/null -days {days} -subj /CN=other", shell=True, capture_output=True, text=True).stdout


def old():
    """A TLS server on this machine that speaks 1.2 at most."""
    import socket
    import ssl
    subprocess.run("openssl req -x509 -newkey rsa:2048 -nodes -keyout old.key -out old.pem -days 9 -subj /CN=old", shell=True, check=True, capture_output=True)
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.load_cert_chain("old.pem", "old.key")
    ctx.maximum_version = ssl.TLSVersion.TLSv1_2
    at = socket.create_server(("127.0.0.1", 0), backlog=64)

    def run():
        while True:
            c = at.accept()[0]
            try:
                ctx.wrap_socket(c, server_side=True).close()
            except OSError:
                c.close()

    threading.Thread(target=run, daemon=True).start()
    return at.getsockname()[1]


def deaf(cut):
    """A server that reads the greeting and hangs up without a word of TLS."""
    import socket
    import struct
    at = socket.create_server(("127.0.0.1", 0), backlog=64)

    def run():
        while True:
            c = at.accept()[0]
            try:
                c.recv(65536)
                if cut:
                    c.setsockopt(socket.SOL_SOCKET, socket.SO_LINGER, struct.pack("ii", 1, 0))
            except OSError:
                pass
            c.close()

    threading.Thread(target=run, daemon=True).start()
    return at.getsockname()[1]


def one(lib, relay, case):
    """Prints what each call gave, as JSON."""
    l, file = Lib(lib), os.environ["SSL_CERT_FILE"]
    C.CDLL(None).setenv(b"TS_DEBUG_NEVER_DIRECT_UDP", b"1", 1)
    good = relay["derp_tls_cert"]
    if case == "no file":
        pass  # it was never made
    else:
        open(file, "w").write({"another root": made(2048), "an empty file": "", "a root nobody may use": made(1024)}.get(case, good))
    out = {}
    s = U64(need(l.handle("server_new", J({"region": region(9 if case == "a relay that is not there" else old() if "TLS 1.2" in case else deaf("cuts" in case) if "that " in case and "filter" in case else relay["derp_tls_port"])}))))
    out["start"] = l.plain("server_start", s, l.token(5))
    time.sleep(1)
    st, t = l.text("info", s, NONE)
    out["info"] = st, json.loads(t).get("relay_error")
    address = json.loads(t)["address"]
    st, ln = l.handle("server_listen", s, l.token(5), 47823, 1)
    out["listen"] = st, None
    c = U64(need(l.handle("client_new", J({"address": address}))))
    out["ping"] = l.number("client_ping", c, l.token(4))[::2]
    out["disco_ping"] = l.text("client_disco_ping", c, l.token(2))
    out["disco_ping"] = out["disco_ping"][0], None if out["disco_ping"][0] == OK else out["disco_ping"][1]
    st, t = l.handle("client_dial", c, l.token(2), 47823, 1)
    out["dial"] = st, t if st else None
    st, t = l.handle("listener_accept", U64(ln), l.token(1))
    out["accept"] = st, t if st else None
    if case == "another root" and "blood" in sys.argv[2]:
        open(file, "w").write(good)
        time.sleep(4)
        out["mended"] = json.loads(l.text("info", s, NONE)[1]).get("relay_error"), l.number("client_ping", c, l.token(5))[0]
    print("GOT " + json.dumps(out), flush=True)
    os._exit(0)


if sys.argv[1] == "one":
    one(sys.argv[3], json.load(open(sys.argv[4])), sys.argv[5])

running = {}
for case in CASES:
    for k, lib in (("go", sys.argv[1]), ("blood", sys.argv[2])):
        env = dict(os.environ, SSL_CERT_FILE=f"{os.getcwd()}/{k}-{len(running)}.pem", SSL_CERT_DIR="/nonexistent")
        running[case, k] = subprocess.Popen([sys.executable, __file__, "one", k, lib, sys.argv[3], case], env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
for case, says in CASES.items():
    got, err = {}, {}
    for k in ("go", "blood"):
        o, err[k] = running[case, k].communicate(timeout=60)
        got[k] = json.loads(next((x[4:] for x in o.splitlines() if x.startswith("GOT ")), "null"))
    if not got["go"] or not got["blood"]:
        ok(case, False, err)
        continue
    a, b = ([(n, got[k][n][0]) for n in CALLS] for k in ("go", "blood"))
    ok(f"{case}: the statuses are Go's", a == b, "" if a == b else (a, b))
    b = got["blood"]
    if says:
        late = [n for n in CALLS if b[n][0] == TIMEOUT]
        ok(f"{case}: told by {', '.join(late)} and info", len(late) == 4 and says in (b["info"][1] or "") and all(b[n][1].startswith("context deadline exceeded: ") and says in b[n][1] for n in late), b)
        ok(f"{case}: and once by each side on stderr", err["blood"].count("tailcat: ") == 2 and says in err["blood"], err["blood"])
    else:
        ok(f"{case}: nothing more than Go", all(b[n][1] in (None, got["go"][n][1]) for n in CALLS) and "tailcat: " not in err["blood"], (b, err["blood"]))
    if "mended" in b:
        ok(f"{case}: with the right one there it is over", b["mended"] == [None, OK], b["mended"])
print("all as expected" if not live.bad else "FAILED")
sys.exit(live.bad > 0)
