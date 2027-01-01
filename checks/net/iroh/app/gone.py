#!/usr/bin/env python3
"""gone.py IROH_CHECK IROH_RELAY [BEFORE]: the system takes a running node's sockets back, as iOS does from an app that sleeps. Run it by ../../tailcat-peer/loopback.sh in an empty folder, as root.
The sockets are shut from here (pidfd_getfd): on Linux poll then calls a UDP socket ready for ever, a read says that there is nothing, and a send that the pipe is broken. While there is a file
`gone` in the node's folder its reads of UDP say ENOTCONN instead (main.blood), as an iPhone is thought to. One line for each check; the exit code is the number of bad ones."""
import ctypes, os, socket, struct, subprocess, sys, threading, time
sys.dont_write_bytecode = True; here = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, here)
from node import Blood, Relay
Blood.program, Relay.program = (os.path.abspath(p) for p in sys.argv[1:3]); bad = 0; C = ctypes.CDLL(None, use_errno=True)
def ok(what, good, seen=""):
    global bad; bad += not good; print(("ok: " if good else "BAD: ") + what + ("" if good else f"   {seen}"), flush=True)
def sockets(pid, kind):
    """Copies of its sockets of this kind: what is done to one is done to the process' own."""
    out = []; p = os.pidfd_open(pid)
    for f in os.listdir(f"/proc/{pid}/fd"):
        try:
            if not os.readlink(f"/proc/{pid}/fd/{f}").startswith("socket:"): continue
        except OSError: continue
        n = C.syscall(438, p, int(f), 0)
        if n < 0: continue
        s = socket.socket(fileno=n)
        if s.type & 15 == kind and s.family in (socket.AF_INET, socket.AF_INET6): out.append(s)
        else: s.close()
    os.close(p); return out
def shut(x, kind):
    all_ = sockets(x.p.pid, kind)
    for s in all_:
        try: s.shutdown(socket.SHUT_RDWR)
        except OSError: pass           # Linux says ENOTCONN of UDP, and does it.
        s.close()
    return len(all_)
def used(x): f = open(f"/proc/{x.p.pid}/stat").read().rsplit(")", 1)[1].split(); return (int(f[11]) + int(f[12])) / os.sysconf("SC_CLK_TCK")
def share(x, secs): a, t = used(x), time.time(); time.sleep(secs); return (used(x) - a) / (time.time() - t)
def both(*calls):
    out = [None] * len(calls); ts = [threading.Thread(target=lambda i=i: out.__setitem__(i, calls[i]())) for i in range(len(calls))]
    [t.start() for t in ts]; [t.join() for t in ts]; return out
def pair(r, **env):
    a, b = Blood([r.url], PATHS="7", NO_DIRECT="1", **env), Blood([r.url], PATHS="7", NO_DIRECT="1", **env); of, at = a.address(), b.address(); a(f"known {a.node} {at}"); b(f"known {b.node} {of}")
    c, d = both(lambda: a.dial(at, 1), lambda: b.accept(1)); return a, b, c, d
def direct(a, b, c, d, most):
    t = time.time()
    while time.time() - t < most:
        if a.direct(c) and b.direct(d): return time.time() - t
        time.sleep(0.02)
def through(a, b, c, d): x = both(lambda: a.write(c, 300_000, 1), lambda: b.read(d, 300_000, 1), lambda: b.write(d, 300_000, 2), lambda: a.read(c, 300_000, 2)); return x[1].startswith("right") and x[3].startswith("right")
r = Relay(4300); time.sleep(0.5)
for who in ("dialler", "other", "both"):
    a, b, c, d = pair(r); t = direct(a, b, c, d, 5); some = {"dialler": (a,), "other": (b,), "both": (a, b)}[who]; n = f"UDP of {who} shut"; ok(f"{n}: direct before", t is not None); time.sleep(0.5)
    k = [shut(x, socket.SOCK_DGRAM) for x in some]; t = time.time(); went = through(a, b, c, d); t = time.time() - t; ok(f"{n}: {k} sockets; 300 KB each way all the same, in {t:.1f} s", min(k) > 0 and went and t < 6, (k, went, t))
    back = direct(a, b, c, d, 8); time.sleep(1); p = [share(x, 2) for x in some]; ok(f"{n}: the thread rests, {max(p) * 100:.0f} % of a processor", max(p) < 0.1, p)
    ok(f"{n}: new sockets, and directly again", back is not None and [len(sockets(x.p.pid, socket.SOCK_DGRAM)) for x in some] == k and a.direct(c) and b.direct(d), back); ok(f"{n}: and all goes through", through(a, b, c, d)); a.close(); b.close()
a, b, c, d = pair(r); direct(a, b, c, d, 5); time.sleep(1); shut(a, socket.SOCK_DGRAM); p = share(a, 1.5); ok(f"UDP shut while nobody says anything: the thread rests, {p * 100:.0f} %", p < 0.1, p); ok("  and there is a new one", len(sockets(a.p.pid, socket.SOCK_DGRAM)) == 1); ok("  and all goes through", through(a, b, c, d)); a.close(); b.close()
a, b, c, d = pair(r); direct(a, b, c, d, 5); ports = lambda: sorted(x.getsockname()[1] for x in sockets(a.p.pid, socket.SOCK_DGRAM)); mine = ports(); raw = socket.socket(socket.AF_INET, socket.SOCK_RAW, socket.IPPROTO_UDP)
def empty(port, sender): raw.sendto(struct.pack("!HHHH", sender, port, 8, 0), ("127.0.0.1", port))
for sender in (0, 999):
    for n, rest in ((17, 0), (120, 0), (200, 0.004)):
        for _ in range(n):
            for m in mine: empty(m, sender)
            time.sleep(rest)
        time.sleep(0.5); ok(f"{n} empty datagrams from port {sender} of somebody, {rest * 1000:.0f} ms apart: the socket stays", ports() == mine and a.direct(c), (ports(), mine))
a.close(); b.close()
a, b, c, d = pair(r); direct(a, b, c, d, 5); k = shut(a, socket.SOCK_STREAM); t = time.time(); ok(f"the relay's TCP shut ({k}): all goes through", k > 0 and through(a, b, c, d)); p = share(a, 2); ok(f"  and the thread rests, {p * 100:.0f} %", p < 0.1, p); a.close(); b.close()
os.makedirs("away", exist_ok=True); gone = "away/gone"; a, b, c, d = pair(r, cwd="away"); direct(a, b, c, d, 5); f = open(gone, "w"); f.write("yes"); f.close(); k = shut(a, socket.SOCK_DGRAM); time.sleep(0.2); p = share(a, 6)
ok(f"reads say ENOTCONN for 6 s, of new sockets too: the thread rests, {p * 100:.0f} %", p < 0.1, p); ok("  and all goes through by the relay", through(a, b, c, d) and not a.direct(c)); os.remove(gone); t = direct(a, b, c, d, 12)
ok(f"  over: directly after {t or 0:.1f} s", t is not None, t); a.close(); b.close()
r.down(); print(f"{bad} bad"); sys.exit(bad)
