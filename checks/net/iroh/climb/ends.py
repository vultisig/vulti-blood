#!/usr/bin/env python3
"""One end of a link by iroh, ours or the released app's, driven by the same calls (reports/net/climb-iroh.md):
  ends.py serve WHO LIB RELAYS CA ADDRESS_FILE            takes whoever comes and does what it is asked, until it is killed
  ends.py dial WHO LIB RELAYS CA ADDRESS_FILE|- WHAT ...  prints a line of JSON for each value
WHO: ours or before (libclimb.so, climb.blood) | ways (the same, with several paths in a connection) | rust (libvulti_net.so, ../app/released.sh: it goes direct where it can) | rustrelay (the same, by the relay alone). RELAYS: with commas. CA: a file, or "" for the system's.
WHAT: links=N  a node made, linked, asked once and ended, N times: start, dial, first (ms)      asks=N,BYTES  asks on an open link, each answered with as many bytes
      down=N,BYTES  up=N,BYTES  in ms      steady=SECONDS  a stream down: MB/s and what it took      drop=N  links made and dropped by one node
      pulse=SECONDS,BYTES  an ask after the other; a link that ends is dialled again: the longest time without an answer, and how many links it took. A SIGUSR1 says that the network is another.      wait=SECONDS  way  says whether it is direct"""
import ctypes as C, json, os, resource, signal, struct, sys, threading, time

def pattern(n): return (bytes((i * 31 + (i >> 8) * 7) & 255 for i in range(65536)) * (n // 65536 + 1))[:n]
class Ours:
    def __init__(s, lib, relays, ca, ways):
        L = s.L = C.CDLL(lib); u, z, q = C.c_uint64, C.c_size_t, C.c_int64
        for f, r, a in (("open_ways" if ways else "open", u, [C.c_char_p, z, C.c_char_p, z]), ("close", None, [u]), ("start", u, [u, C.c_char_p, z]), ("address", u, [u, u, C.c_void_p, z]), ("dial", u, [u, u, C.c_char_p, z, C.c_uint8, u]), ("accept", u, [u, u, C.c_uint8]),
                        ("read", q, [u, u, C.c_void_p, z]), ("write", C.c_bool, [u, u, C.c_void_p, z]), ("finish", None, [u, u]), ("changed", None, [u, u]), ("end", None, [u, u])):
            x = getattr(L, "climb_" + f); x.restype, x.argtypes = r, a
        s.new = hasattr(L, "climb_direct")
        if s.new: L.climb_direct.restype, L.climb_direct.argtypes = C.c_bool, [u, u]
        s.b = (L.climb_open_ways if ways else L.climb_open)(relays.encode(), len(relays), ca.encode(), len(ca)); assert s.b
    def node(s, key): n = s.L.climb_start(s.b, key, 32); assert n; return n
    def address(s, n, wait=15):
        b = C.create_string_buffer(500); end = time.monotonic() + wait
        while time.monotonic() < end:
            k = s.L.climb_address(s.b, n, b, 500)
            if k: return b.raw[:k].decode()
            time.sleep(0.0005)
        return ""
    def dial(s, n, to, ms): return s.L.climb_dial(s.b, n, to.encode(), len(to), 0, ms)
    def accept(s, n): return s.L.climb_accept(s.b, n, 0)
    def read(s, c, p, n): return s.L.climb_read(s.b, c, p, n)
    def write(s, c, p, n): return s.L.climb_write(s.b, c, p, n)
    def end(s, c): s.L.climb_end(s.b, c)
    def changed(s, n): s.L.climb_changed(s.b, n)
    def end_node(s, n): s.L.climb_end(s.b, n)
    def direct(s, c): return s.new and s.L.climb_direct(s.b, c)
class Rust:
    def __init__(s, lib, relays, ca, alone):
        os.environ["VN_RELAYS"] = relays
        if ca: os.environ["VN_CA"] = ca
        s.alone = alone; L = s.L = C.CDLL(lib); P, I = C.c_void_p, C.c_uint32
        for f, r, a in (("vn_node_start", P, [C.c_char_p, C.c_bool]), ("vn_node_address", P, [P, I]), ("vn_node_dial", P, [P, C.c_char_p, C.c_uint8, I, P]), ("vn_node_accept", P, [P, C.c_uint8, I]), ("vn_node_network_changed", None, [P]), ("vn_node_free", None, [P]),
                        ("vn_conn_read", C.c_ssize_t, [P, P, C.c_size_t, I]), ("vn_conn_write", C.c_bool, [P, P, C.c_size_t]), ("vn_conn_close", None, [P]), ("vn_conn_free", None, [P]), ("vn_conn_is_direct", C.c_bool, [P]), ("vn_string_free", None, [P])):
            x = getattr(L, f); x.restype, x.argtypes = r, a
    def node(s, key): n = s.L.vn_node_start(key, s.alone); assert n; return n
    def address(s, n, wait=15):
        p = s.L.vn_node_address(n, wait * 1000)
        if not p: return ""
        t = C.string_at(p).decode(); s.L.vn_string_free(p); return t
    def dial(s, n, to, ms): return s.L.vn_node_dial(n, to.encode(), 0, ms, None) or 0
    def accept(s, n):
        while True:
            c = s.L.vn_node_accept(n, 0, 3_600_000)
            if c: return c
    def read(s, c, p, n): return s.L.vn_conn_read(c, p, n, 120_000)
    def write(s, c, p, n): return s.L.vn_conn_write(c, p, n)
    def end(s, c): s.L.vn_conn_close(c); s.L.vn_conn_free(c)
    def changed(s, n): s.L.vn_node_network_changed(n)
    def end_node(s, n): s.L.vn_node_free(n)
    def direct(s, c): return bool(s.L.vn_conn_is_direct(c))

ROOM = 65536; DATA = C.create_string_buffer(pattern(1 << 20), 1 << 20); BASE = C.addressof(DATA)
def give(x, c, n):
    at = 0
    while at < n:
        k = min(ROOM, n - at)
        if not x.write(c, BASE + at % (1 << 20 - 0) if at % (1 << 20) + k <= 1 << 20 else BASE, k): return False
        at += k
    return True
def take(x, c, n, buf=None):
    """The bytes themselves up to 64 KB; of more, how many."""
    b = buf or C.create_string_buffer(ROOM); got = 0; out = b""
    while got < n:
        k = x.read(c, b, min(ROOM, n - got))
        if k <= 0: return None
        if n <= ROOM: out += b.raw[:k]
        got += k
    return out if n <= ROOM else got
def cpu(): return time.process_time()
def rss(): return resource.getrusage(resource.RUSAGE_SELF).ru_maxrss // 1024
def wire():
    t = 0
    for l in open("/proc/net/dev"):
        n, _, v = l.partition(":")
        if v and (n.strip() != "lo" or os.environ.get("LO")): f = v.split(); t += int(f[0]) + int(f[8])
    return t

def serve(x, n):
    """An ask is a letter and a number: e that many bytes follow, back they go; d send that many; u take that many, then one byte; s send for that many ms, then the end is told; c what this side has used."""
    def one(c):
        buf = C.create_string_buffer(ROOM)
        while (h := take(x, c, 9, buf)) is not None:
            op, k = h[:1], struct.unpack(">Q", h[1:])[0]
            if op == b"e":
                d = take(x, c, k, buf)
                if d is None or not x.write(c, d, k): break
            elif op == b"d":
                if not give(x, c, k): break
            elif op == b"u":
                if take(x, c, k, buf) is None or not x.write(c, b"!", 1): break
            elif op == b"s":
                end = time.monotonic() + k / 1000
                while time.monotonic() < end and x.write(c, BASE, ROOM): pass
                break
            elif op == b"c": x.write(c, struct.pack(">dQQ", cpu(), rss(), wire()), 24)
        if op == b"s": time.sleep(3)
        x.end(c)
    while True: threading.Thread(target=one, args=(x.accept(n),), daemon=True).start()

def say(**k): print(json.dumps(k), flush=True)
def ms(t): return round((time.monotonic() - t) * 1000, 2)
def ask(x, c, op, k, more=b""): return x.write(c, op + struct.pack(">Q", k) + more, 9 + len(more))
def main():
    role, who, lib, relays, ca, file, *what = sys.argv[1:]; n = 0
    signal.pthread_sigmask(signal.SIG_BLOCK, [signal.SIGUSR1])
    def news():
        while True:
            signal.sigwait([signal.SIGUSR1])
            if n: x.changed(n)
    threading.Thread(target=news, daemon=True).start()
    x = Ours(lib, relays, ca, who == "ways") if who in ("ours", "before", "ways") else Rust(lib, relays, ca, who == "rustrelay")
    if role == "serve":
        n = x.node(os.urandom(32)); a = x.address(n, 30); assert a; open(file + ".new", "w").write(a); os.rename(file + ".new", file); print("up", flush=True); serve(x, n)
    to = open(file).read().strip(); c = 0; assert to, "no address to dial"
    def linked():
        nonlocal n, c
        if not n: n = x.node(os.urandom(32)); x.address(n)
        if not c: c = x.dial(n, to, 30_000)
        return c
    for w in what:
        name, _, a = w.partition("="); a = [float(v) for v in a.split(",")] if a else []
        if name == "wait": time.sleep(a[0])
        elif name == "way": say(what="way", direct=x.direct(linked()))
        elif name == "links":
            for _ in range(int(a[0])):
                t = time.monotonic(); m = x.node(os.urandom(32)); ok = x.address(m); s = ms(t); t = time.monotonic(); k = x.dial(m, to, 30_000); d = ms(t); t = time.monotonic()
                f = k and ask(x, k, b"e", 1, b"x") and take(x, k, 1); f_ = ms(t); direct = bool(k and x.direct(k)); say(what="link", ok=bool(ok and f), start=s, dial=d, first=f_, direct=direct)
                if k: x.end(k)
                x.end_node(m)
        elif name == "drop":
            linked(); good = 0; t = time.monotonic(); all_ = []
            for _ in range(int(a[0])):
                t1 = time.monotonic(); k = x.dial(n, to, 30_000); good += bool(k and ask(x, k, b"e", 1, b"x") and take(x, k, 1)); all_.append(ms(t1))
                if k: x.end(k)
            all_.sort(); say(what="drop", of=int(a[0]), good=good, median=all_[len(all_) // 2], worst=all_[-1])
        elif name == "pulse":
            linked(); k = int(a[1]); more = DATA.raw[:k]; t0 = last = time.monotonic(); gap = at = 0; links, good, slow = 1, 0, []
            while time.monotonic() < t0 + a[0]:
                t = time.monotonic()
                if c and ask(x, c, b"e", k, more) and take(x, c, k) == more:
                    now = time.monotonic(); good += 1; slow.append((now - t) * 1000)
                    if now - last > gap: gap, at = now - last, last - t0
                    last = now; time.sleep(0.02); continue
                if c: x.end(c)
                c = x.dial(n, to, 5000)
                if c: links += 1
                else: time.sleep(0.1)
            if time.monotonic() - last > gap: gap, at = time.monotonic() - last, last - t0
            slow.sort(); say(what="pulse", bytes=k, longest_s=round(gap, 2), from_s=round(at, 2), links=links, answers=good, median=round(slow[len(slow) // 2], 2) if slow else None, direct=bool(c and x.direct(c)))
        elif name in ("asks", "down", "up"):
            k = int(a[1]); buf = C.create_string_buffer(ROOM); more = bytes(DATA.raw[:min(k, ROOM)])
            for _ in range(int(a[0])):
                if not linked(): say(what=name, bytes=k, ok=False); continue
                t = time.monotonic()
                if name == "asks": good = ask(x, c, b"e", k, more) and take(x, c, k, buf) == more
                elif name == "down": good = ask(x, c, b"d", k) and take(x, c, k, buf) is not None
                else: good = ask(x, c, b"u", k) and give(x, c, k) and take(x, c, 1, buf) is not None
                say(what=name, bytes=k, ok=bool(good), ms=ms(t))
                if not good: x.end(c); c = 0
        elif name == "steady":
            linked(); ask(x, c, b"c", 0); u = struct.unpack(">dQQ", take(x, c, 24)); m, w0, got = cpu(), wire(), 0; buf = C.create_string_buffer(ROOM); t = time.monotonic(); ask(x, c, b"s", int(a[0] * 1000)); marks = []
            while (k := x.read(c, buf, ROOM)) > 0:
                got += k; last = time.monotonic()
                if not marks or last - marks[-1][0] >= 1: marks.append((last, got))
            took = last - t; per = [round((q[1] - p[1]) / (q[0] - p[0]) / 1e6, 2) for p, q in zip(marks, marks[1:])]
            m, w1 = cpu() - m, wire(); x.end(c); c = x.dial(n, to, 30_000); ask(x, c, b"c", 0); v = struct.unpack(">dQQ", take(x, c, 24)); mb = got / 1e6
            say(what="steady", MBs=round(mb / took, 3), worst_second=min(per or [0]), cpu_ms_per_MB_down=round(m * 1000 / mb, 2), cpu_ms_per_MB_up=round((v[0] - u[0]) * 1000 / mb, 2), MB_mem_down=rss(), MB_mem_up=v[1], wire_per_byte=round((w1 - w0) / got, 3))
    os._exit(0)
main()
