#!/usr/bin/env python3
"""relay.py IROH_CHECK.EXE CERTS       whom the network's code trusts on this Windows, against a TLS server of this machine's own: by the system's roots, with nothing given.
CERTS: checks/net/iroh/relay/certs.sh's folder. Its CA goes into this machine's Root store, and once into Disallowed, and out of both again: for a machine that is
thrown away, by an administrator. `Trusted` is a TLS handshake that the client has ended: it does so only after it has judged the certificate."""
import os, socket, ssl, subprocess, sys, threading
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../net/iroh/app"))
import node
exe, certs = sys.argv[1], os.path.abspath(sys.argv[2]); node.Blood.program = exe; good = bad = 0

def store(*a): return subprocess.run(["certutil", "-f", *a], capture_output=True, text=True).returncode == 0
def tried(name):
    """How many connections came, and how many of them the client ended well."""
    c = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); c.load_cert_chain(os.path.join(certs, name + ".pem"), os.path.join(certs, name + ".key"))
    s = socket.create_server(("127.0.0.1", 0)); s.settimeout(0.5); came, trusted, over = [0], [0], threading.Event()
    def one(k):
        k.settimeout(5)
        # In TLS 1.3 the server knows that the client agreed only by its Finished, which the handshake waits for; a client that refuses sends an alert or goes.
        try: t = c.wrap_socket(k, server_side=True); trusted[0] += 1; t.close()
        except OSError: k.close()
    def serve():
        while not over.is_set():
            try: k, _ = s.accept()
            except OSError: continue
            came[0] += 1; threading.Thread(target=one, args=(k,), daemon=True).start()
    threading.Thread(target=serve, daemon=True).start()
    n = node.Blood([f"https://localhost:{s.getsockname()[1]}/"]); n.address(4000); n.close(); over.set(); s.close()
    return came[0], trusted[0]
def case(what, name, want):
    global good, bad
    came, trusted = tried(name); ok = came > 0 and (trusted == came if want else trusted == 0)
    if ok: good += 1
    else: bad += 1
    print(("ok   " if ok else "FAIL ") + f"{what}: {'trusted' if want else 'refused'} ({trusted} of {came} connections)", flush=True)

ca = os.path.join(certs, "ca.pem")
try:
    case("a certificate of a CA that this Windows does not know", "good", False)
    assert store("-addstore", "Root", ca), "the CA does not go into the store"
    case("the same, the CA being in its Root store", "good", True)
    case("another name", "other", False); case("one that is over", "old", False); case("one signed by nobody known", "self", False)
    assert store("-addstore", "Disallowed", ca), "nor into Disallowed"
    case("the good one, its CA being in Disallowed too", "good", False)
    assert store("-delstore", "Disallowed", "test ca")
    case("and out of Disallowed again", "good", True)
finally:
    store("-delstore", "Disallowed", "test ca"); store("-delstore", "Root", "test ca")
case("the CA is out of the store", "good", False)
print(f"{good} good, {bad} bad"); sys.exit(bad > 0)
