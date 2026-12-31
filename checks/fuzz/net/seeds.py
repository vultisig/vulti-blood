#!/usr/bin/env python3
"""A first corpus for the network targets, made by hand from the protocols: seeds.py CORPUS [REPO]"""
import json, os, re, struct, sys
out, repo = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../..")
def put(t, *all):
    os.makedirs(f"{out}/{t}", exist_ok=True)
    for i, b in enumerate(all, len(os.listdir(f"{out}/{t}"))): open(f"{out}/{t}/hand-{i:03}", "wb").write(b)
def step(k, b=b""): return bytes([k]) + struct.pack(">H", len(b)) + b
def name(s): return b"".join(bytes([len(l)]) + l.encode() for l in s.split(".")) + b"\0"
def rr(n, kind, data, cls=0x8001, ttl=120): return name(n) + struct.pack(">HHIH", kind, cls, ttl, len(data)) + data
def msg(flags, q=(), an=(), au=(), ad=()): return struct.pack(">6H", 0, flags, len(q), len(an), len(au), len(ad)) + b"".join([*q, *an, *au, *ad])
T, I = "_vulti._tcp.local", "Bob's Mac._vulti._tcp.local"
q = lambda n, k, c=1: name(n) + struct.pack(">HH", k, c)
found = msg(0x8400, an=[rr(T, 12, name(I), 1, 4500), rr(I, 33, struct.pack(">HHH", 0, 0, 47823) + name("bob.local")), rr(I, 16, b"\x06auto=1")], ad=[rr("bob.local", 1, b"\x0a\0\0\2"), rr("bob.local", 28, b"\xfe\x80" + bytes(14))])
squeezed = struct.pack(">6H", 0, 0x8400, 0, 2, 0, 0) + rr(T, 12, b"\x03Bob\xc0\x0c", 1) + b"\x03Bob\xc0\x0c" + struct.pack(">HHIH", 16, 1, 9, 1) + b"\0"
probe = msg(0, q=[q("Ann's Mac._vulti._tcp.local", 255), q("ann.local", 255)], au=[rr("ann.local", 1, b"\x0a\0\0\3", 1)])
taken = msg(0x8400, an=[rr("ann.local", 1, b"\x0a\0\0\3"), rr("Ann's Mac._vulti._tcp.local", 33, bytes(6) + name("x.local"))])
nsec = msg(0x8400, an=[rr("bob.local", 47, name("bob.local") + b"\0\4\x40\0\0\x08")])
bye = msg(0x8400, an=[rr(T, 12, name(I), 1, 0)])
ask = msg(0, q=[q(T, 12), q("ann.local", 1, 0x8001)])
dns = [found, squeezed, probe, taken, nsec, bye, ask, msg(0x8400, an=[b"\xc0\x0c" + bytes(10)])]
put("dns", *dns); put("bonjour", *[step(0, d) for d in dns], b"".join(step(0x20, d) for d in dns), b"".join(step(0xf0, d) for d in dns), step(0xf0) * 4 + step(1, ask) + step(0, found) + step(0xf0, bye))
info = b'{"version":2,"TokenBucketBytesPerSecond":1000,"TokenBucketBytesBurst":2000}'
put("derp", step(1) + step(2, info), step(3, info) + step(4, b"\5" + bytes(32) + b"hello") + step(4, b"\x12" + b"12345678") + step(4, b"\x08" + bytes(32) + b"\1") + step(4, b"\x14bad") + step(4, b"\x15" + struct.pack(">II", 5, 9)) + step(4, b"\x06"),
    step(0, b"HTTP/1.1 101 Switching Protocols\r\nUpgrade: DERP\r\nX: y\r\n\r\n"), step(0, b"HTTP/1.0 403 No\r\n\r\n"), step(0xf9) + step(0x82, info))
near = "vn" + "03a107bff3ce10be1d70dd18e74bc09967e4d6309ba50d5f1ddc8664125531b8" + ","
put("irohaddress", *[x.encode() for x in (near + "https://use1-1.relay.n0.iroh.link./", near + "http://127.0.0.1:3340/", near + "http://[::1]:3340/a/b", "https://user:pw@relay.example:8443/x?y#z", "wss://[2001:db8::1]/", "https://a.example/%0d%0aX:y")],
    b"HTTP/1.1 200 OK\r\nAccess-Control-Allow-Origin: *\r\n\r\npong", b"HTTP/1.0 503 no\r\nA:\tb\r\n\r\n")
stun = bytes.fromhex("010100102112a442") + bytes(12) + bytes.fromhex("002000080001a147e112a643")
ping, pong = b"\1\0" + bytes(range(12)) + b"\x33" * 32, b"\2\0" + bytes(range(12)) + bytes(10) + b"\xff\xff\x0a\0\0\2" + b"\x0f\xa0"
call = b"\3\0" + bytes(10) + b"\xff\xff\x0a\0\0\2\x0f\xa0"
put("disco", stun, ping, pong, call, b"\1\0", b"\4\0")
ip6 = b"\x60\0\0\0\0\4\6\x40" + bytes(32) + b"data"
put("wireguard", step(0, ip6) + step(3) + step(5) + step(0, ip6) + step(3) + step(11) + step(1, ip6) + step(13), step(0, ip6) + step(3, b"\0\x70\1") + step(5, b"\0\x20\1") + step(7, b"12345") + step(3), step(1, ip6) + step(5) + step(3) + step(7, bytes(200)) + step(0, ip6),
    step(2, b"\1\0\0\0" + bytes(144)) + step(2, b"\4\0\0\0" + bytes(28)) + step(2, b"\3\0\0\0" + bytes(60)))
seg = lambda flags, *r, data=b"": bytes([flags, 0, 255, *r]) + data
put("tcp", step(0, bytes(8) + b"\xfd" + bytes(31) + struct.pack(">HHIIBBHHH", 1000, 80, 1, 0, 0x50, 2, 65535, 0, 0) + b"data"), step(1, seg(2, 0, 0, 0)) + step(1, seg(16, 0, 0, 0)) + step(4) + step(1, seg(24, 0, 0, 0, data=b"hello")) + step(5, b"answer") + step(1, seg(17, 0, 0, 3)) + step(6),
    step(1 | 1 << 4, seg(2, 0, 0, 0, data=b"\2\4\5\0\4\2\1\1")) + step(1, seg(16, 0, 0, 0)) + step(4) + step(3, seg(24, 9, 0, 0, data=b"later")) + step(1, seg(24, 0, 0, 0, data=b"012345678")) + step(5, bytes(3000)) + step(7, bytes(40)) + step(1, seg(4, 0, 0, 0)), step(0, ip6))
put("node", b"".join(step(12, b"hello")for _ in range(3)) + step(8, ping) + step(8, call) + step(9, b"\1\0\1\0") + step(9, b"\2\0\x90\1") + step(10, b"12") + step(11, b"1"),
    step(1, stun) + step(2, b"\4\0\0\0" + bytes(40)) + step(3, b"meow" + b"\1" + bytes(range(64))) + step(4, b"meow\1" + bytes(32) + b"\7" * 32) + step(5, b"meow\2") + step(7, b"\x15" + bytes(8)), step(14) + step(11, bytes(9)) + step(15), step(6, b"\5\0\0\0\x24" + bytes(36)) + step(12))
region = {"Regions": {"1": {"RegionID": 1, "RegionCode": "nyc", "RegionName": "New York", "Nodes": [{"Name": "1a", "RegionID": 1, "HostName": "derp1.example.com", "IPv4": "192.0.2.1", "IPv6": "2001:db8::1", "STUNPort": 3478, "DERPPort": 443}]}, "2": {"RegionID": 2, "Avoid": True, "Nodes": None}}}
m = json.dumps(region).encode(); one = json.dumps(region["Regions"]["1"]).encode()
put("relaymap", m, one, b'{"regions":{}}', b'{"Regions":{"900":{"RegionID":900,"Nodes":[{"HostName":"a","InsecureForTests":true}]}}}')
put("fetch", b"HTTP/1.1 200 OK\r\nContent-Length: %d\r\n\r\n" % len(m) + m, b"HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n5;x=y\r\nhello\r\n0\r\nA: b\r\n\r\n", b"HTTP/1.0 200 OK\r\n\r\nto the end", b"https://user@host.example:8443/a/b?c", b"http://[::1]:80/", b"HTTP/1.1 204 No Content\r\n\r\n")
texts = [open(os.path.join(r, f), errors="ignore").read() for d in ("blood/net", "checks/net", "reports/net") for r, _, fs in os.walk(f"{repo}/{d}") for f in fs if f.endswith((".blood", ".go", ".md", ".txt"))]
put("tcaddr", *[a.encode() for a in sorted(set(re.findall(r"\btc[A-Za-z0-9_-]{80,}", "\n".join(texts))))[:60]])
certs = [bytes.fromhex(h) for h in sorted(set(re.findall(r'"(3082[0-9a-f]{200,})"', "\n".join(texts))))]
leaf = [c for c in certs if b"example.test" in c][:1] or certs[:1]; root = [c for c in certs if c not in leaf][:1]
long = lambda c: len(c).to_bytes(3, "big") + c
put("cert", *certs[:40], *[long(c) for c in certs[:20]], b"".join(map(long, leaf + root)))
hs = lambda k, b: bytes([k]) + long(b)
ee, cert = hs(8, b"\0\0"), hs(11, b"\0" + long(b"".join(long(c) + b"\0\0" for c in leaf + root)))
cv, fin = hs(15, b"\x08\x07\0\x40" + bytes(64)), hs(20, bytes(32))
put("tls", step(1) + step(2, ee) + step(2, cert) + step(2, cv) + step(2, fin), step(1) + step(2, ee + cert + cv + fin), step(1) + step(2, hs(8, b"\0\x0c\0\x0a\0\4\0\2\0\x1d\0\x10\0\0") + hs(13, b"\0\0\x08\0\x0d\0\4\0\2\4\3")), step(1) + step(5, b"\2\x28"), step(0, b"\x15\3\3\0\2\2\x46"), step(1) + step(6, b"x"), step(7, hs(2, bytes(70))), step(1) + step(2, ee[:3]) + step(2, ee[3:] + cert[:200]) + step(2, cert[200:]))
fr = lambda b: struct.pack(">I", len(b)) + b
hello = b'{"t":"hello","sid":"00112233445566778899aabbccddeeff","v":1,"name":"Ann\\u0027s Mac","id":2}'
put("hello", hello, b'{"t":"msg","c":"AAEC","l":["a",null,{"b":[1.5e3]}]}', b"{}", b'{"a":1,"a":2}', b'{"\\ud83d\\ude00":"\\u0000"}'); put("frames", fr(hello), fr(hello) + fr(b"{}") * 6, b"\1\0\0\5hello", fr(b""))
put("proxy", b"HTTP/1.1 200 Connection established\r\n\r\n", b"HTTP/1.0 407 no\r\nA: b\r\n\r\n", b"http://me:p%40ss@proxy.example:3128\nlocalhost,.example.org,10.0.0.0/8,*.x:443", b"https://[::1]:8080/\n*", b"10.0.0.1\n::/0,fe80::/10,10.0.0.0/8", b"::1\n10.0.0.0/8,::ffff:0:0/96,1.2.3.4:443", b"proxy:8080\nderp1.example.com:443,fe80::/10,[::1]:80")
f = lambda c, sig, v: bytes([c]) + bytes([len(sig)]) + sig + b"\0" + v
def dbus(sig, body):
    st = lambda t: struct.pack("<I", len(t)) + t + b"\0"
    fs = b""
    for x in (f(1, b"o", st(b"/x")), f(3, b"s", st(b"M")), f(8, b"g", bytes([len(sig)]) + sig + b"\0")): fs += bytes(-len(fs) % 8) + x
    return b"l\1\0\1" + struct.pack("<III", len(body), 9, len(fs)) + fs + bytes(-len(fs) % 8) + body
put("dbus", dbus(b"s", b"\2\0\0\0hi\0"), dbus(b"a{sv}", b"\x10\0\0\0\0\0\0\0\1\0\0\0k\0\1u\0\0\0\0\7\0\0\0"), dbus(b"(y(bn))ay", b"\7\0\0\0\0\0\0\0\1\0\0\0\5\0\0\0\2\0\0\0ab"), dbus(b"v", b"\5a(yv)\0\0\0\0\0"), dbus(b"xtd", bytes(24)))
# iroh: addresses with an answer to the ping, the relay's words, QUIC's frames and packets, two ends that talk
ok = b"HTTP/1.1 204 No Content\r\nServer: x\r\n\r\n"
put("relayurl", *[u + b"\n" + ok for u in (b"https://euw1-1.relay.n0.iroh.link./", b"http://127.0.0.1:3340", b"wss://a.b:443/x/y?q#f", b"https://[2001:db8::1]:8443/p/", b"ws://[::1]/", b"https://u:p@h.example/%20/", b"HTTPS://EXAMPLE.org:80")], b"\nHTTP/1.0 503 No\r\n\r\n", b"\nHTTP/1.1 200 \r\na:\tb\r\n\r\nmore")
idk = bytes.fromhex("8a88e3dd7409f195fd52db2d3cba5d72ca6709bf1d94121bf3748801b40f6f5c")
up = step(1 | 2 << 3) + step(2) + step(3)
words = [b"\x06" + idk + b"\1hello", b"\x07" + idk + b"\0\0\3abcdefgh", b"\x08" + idk, b"\x09" + bytes(8), b"\x0a" + bytes(8), b"\x0bnot well", b"\x0c" + struct.pack(">II", 5, 9), b"\x0d\0", b"\x0d\1", b"\x0d\2", b"\x0b"]
put("irohrelay", up + b"".join(step(4, w) for w in words), step(1) + step(2) + step(4, b"\x03\5go on"), step(1 | 1 << 3) + step(2) + step(3) + step(6 | 2 << 3, words[0][:20]) + step(0x86, words[0][20:]), up + step(0x86 | 9 << 3, b"ping") + step(0x86 | 10 << 3) + step(0x86 | 8 << 3, b"\3\xe8"), step(0, b"HTTP/1.1 426 Upgrade Required\r\n\r\n"), up + step(4, words[0] + bytes(300)))
fs = [b"\0\0\0", b"\1", b"\2\5\0\0\5", b"\2\x40\x64\3\2\1\1\1\0\1", b"\3\5\0\0\0\1\2\3", b"\4\4\1\5", b"\5\4\1", b"\6\0\3abc", b"\7\3tok", b"\x08\0hi", b"\x09\0fin", b"\x0a\0\2hi", b"\x0b\4\2hi", b"\x0c\0\2hi", b"\x0d\0\2hi", b"\x0e\0\2\2hi", b"\x0f\0\2\2hi", b"\x10\x80\1\0\0", b"\x11\0\x80\1\0\0", b"\x12\x10", b"\x13\x10", b"\x14\5", b"\x15\0\5", b"\x16\5", b"\x17\5",
      b"\x18\1\0\x08abcdefgh" + bytes(range(16)), b"\x19\0", b"\x1a12345678", b"\x1b12345678", b"\x1c\x0a\6\2no", b"\x1d\5\3bye", b"\x1e", b"\x30msg", b"\x31\3msg", b"\x0e\0\xff\xff\xff\xff\xff\xff\xff\xfd\2hi", b"\x18\2\2\x08hgfedcba" + bytes(16), b"\6\x44\0\3abc"]
put("quicframes", *[b"\2" + f for f in fs], b"\2" + b"".join(f for f in fs if f[0] not in (8, 9, 0x0c, 0x0d, 0x30)), b"\0" + fs[7] + fs[2] + fs[0], b"\1" + fs[2] + fs[29])
long_head = lambda t, body: bytes([0xc0 | t << 4]) + b"\0\0\0\1\x08abcdefgh\x08hgfedcba" + body
put("quicpackets", b"\x08" + long_head(0, b"\0\x40\x20" + bytes(32)), b"\x08" + long_head(0, b"\3tok\x20" + bytes(32)) + long_head(2, b"\x20" + bytes(32)) + b"\x40abcdefgh" + bytes(30), b"\x08" + long_head(3, b"token" + bytes(16)), b"\x08\x80\0\0\0\0\4abcd\4dcba\0\0\0\1\x6b\x33\x43\xcf", b"\0\xff\xfa\xce\xb0\x0c\2ab\2cd")
# The frames for several paths and for addresses, and what the node does with them (iroh/quic_door.blood, `Two.drive`); a forged packet's first byte says by which path and from where.
pv = lambda t: struct.pack(">I", 0x80000000 | t)
lo = bytes([127, 0, 0, 1])
ws = [pv(0x3e)[2:] and b"\x40\x3e" + b"\1\0\0\0\0", b"\x40\x3f" + b"\1\0\0\0\0\1\1\1", pv(0x3e75) + b"\1\0", pv(0x3e75) + b"\7\5", pv(0x3e76) + b"\1\5", pv(0x3e77) + b"\0\6", pv(0x3e78) + b"\1\2\0\x08abcdefgh" + bytes(range(16)),
      pv(0x3e78) + b"\5\0\0\x08hgfedcba" + bytes(range(16, 32)), pv(0x3e79) + b"\1\0", pv(0x3e79) + b"\1\1", pv(0x3e7a) + b"\x09", pv(0x3e7b) + b"\3", pv(0x3e7c) + b"\2\0", pv(0x3d7f90) + b"\1" + lo + struct.pack(">H", 4434), pv(0x3d7f91) + b"\2" + bytes(15) + b"\1" + struct.pack(">H", 4435),
      pv(0x3d7f92) + b"\1" + lo + struct.pack(">H", 5004), pv(0x3d7f92) + b"\2" + b"\x09\1\2\3\0\x50", pv(0x3d7f93) + b"\1" + bytes(15) + b"\1" + struct.pack(">H", 5005), pv(0x3d7f94) + b"\1", pv(0x9f81a6) + b"\1" + lo + struct.pack(">H", 5003), pv(0x9f81a7) + b"\1" + bytes(15) + b"\1\x13\x8b"]
put("quicframes", *[b"\2" + f for f in ws], b"\2" + b"".join(ws))
two = step(11, b"\0\1") + step(14, bytes(20)) + step(11, b"\2\x10") + step(11, b"\x82\x10") + step(8, bytes(200))
reach = step(11, b"\x83\1\2\3") + step(11, b"\3\1\2") + step(14, bytes(9)) + step(11, b"\4\0") + step(14, bytes(40))
put("quicways", b"\0" + two + step(14, bytes(50)) + step(8, bytes(99)) + step(11, b"\1\1") + step(14, bytes(99)) + step(8, bytes(9)) + step(11, b"\0\2") + step(14, bytes(30)), b"\0" + reach + step(11, b"\2\x10") + step(8, bytes(200)) + step(15, bytes(20)), b"\0" + two + step(15, bytes(20)) + step(11, b"\7\0") + step(8, bytes(99)) + step(11, b"\5\0"),
    *[b"\0" + b + step(k, h + f) + step(8, bytes(9)) + step(14, bytes(9)) for f in ws for k in (5, 21) for h in (b"\0", b"\x11") for b in (b"", two)], b"\0" + two + step(5, b"\0" + b"".join(ws[2:])) + step(21, b"\0" + b"".join(ws[2:])),
    b"\0" + step(5, b"\0" + b"".join(pv(0x3d7f92) + bytes([r]) + bytes([9, 1, 2, r]) + b"\0\x50" for r in range(1, 60))) + step(14, bytes(9)), b"\0" + step(5, b"\0" + b"".join(pv(0x3e75) + pv(p) + b"\0" for p in range(2, 100))), b"\0" + step(0x85, b"\0" + ws[15]) + step(0x95, b"\0" + ws[13]))
# Everybody asked again and again; more addresses than were agreed on, by the server's node and by hand; one path after the other.
ask = lambda r, n: b"\0" + b"".join(pv(0x3d7f92) + struct.pack(">H", 0x4000 | r) + bytes([9, 1, 2, a]) + b"\0\x50" for a in range(n))
put("quicways", b"\0" + b"".join(step(5, ask(r, 30)) for r in range(1, 60)), b"\0" + step(11, b"\x83" + bytes(range(130, 169))) + step(14, bytes(9)) + step(11, b"\3\1") + step(11, b"\4\0") + step(14, bytes(30)),
    b"\0" + step(21, b"\0" + b"".join(pv(0x3d7f90) + bytes([a, 9, 1, 2, a]) + b"\0\x50" for a in range(1, 41))), b"\0" + b"".join(step(11, bytes([0, k % 4])) + step(14, bytes(30)) + step(11, bytes([1, k])) + step(14, bytes(60)) for k in range(1, 12)),
    b"\0" + b"".join(step(5, b"\0" + b"".join(pv(0x3e75) + pv(p) + b"\0" for p in range(2 + 120 * k, 122 + 120 * k))) for k in range(36)))
put("quic", b"\0" + step(8, bytes(20)) + step(14) + step(8, bytes(200)) + step(3, b"\0\3") + step(3, b"\0\5\0\x20\1") + step(8, bytes(50)), b"\1" + step(3, b"\0\0\0\x20\1") + step(0) + step(14, bytes(100)) + step(15), *[b"\0" + step(k, f) + step(8, bytes(9)) + step(14, bytes(9)) for f in fs for k in (5, 21)],
    b"\0" + step(10, b"abc") + step(26, b"abcd") + step(11, bytes(900)) + step(12) + step(28) + step(8, bytes(9)) + step(13, b"\0") + step(29, b"\1") + step(14, bytes(50)), b"\0" + step(5, b"\x1a12345678" * 9), b"\0" + step(21, b"".join(b"\x18" + bytes([k, k]) + b"\x08abcdefg" + bytes([k]) + bytes(15) + bytes([k]) for k in range(1, 12))), b"\0" + step(0x85, b"\1") + step(0x95, b"\1") + step(8, bytes(9)), b"\1" + step(7, fs[2]) + step(22, fs[7]) + step(6, fs[29]), b"\0" + step(1, b"\xc0\0\0\0\1" + bytes(1195)) + step(1, bytes(40)) + step(15, bytes(40)))
print(" ".join(f"{t}:{len(os.listdir(f'{out}/{t}'))}" for t in sorted(os.listdir(out))))
# iroh's node: a kind (whose and which half in its high bits), a byte of length, what it carries (iroh/engine_door.blood says what each does).
def nstep(k, *b): return bytes([k, len(b), *b])
IN = nstep(0, 0) + nstep(1, 0, 1, 2) + nstep(4, 0)
SYNC = nstep(16, 1) + nstep(17, 0) + nstep(4, 1)
OUT = nstep(9, 1)
put("irohnode", IN + nstep(2, *[1] * 90) + nstep(5, 0, *[1] * 80) + nstep(6, 0, *[1] * 40) + nstep(3) + nstep(5, 0, *[1] * 99) + nstep(7, 0), SYNC + nstep(18, *[1] * 200) * 5 + nstep(5, 0, *[1] * 100) * 4,
    OUT + nstep(6, 0, 1, 1) + nstep(128 + 2, *[1] * 50) + nstep(5, 0, *[1] * 60) + nstep(7, 0) + nstep(128 + 3), IN + SYNC + OUT + nstep(9 + 16) + nstep(8, 1) + nstep(6, 0, *[1] * 80) * 3, nstep(0, 0) + nstep(15, 1, 1, 1, 1), nstep(0, 0) + nstep(1, 9) + nstep(4, 0),
    nstep(0, 3), nstep(0, 0) + nstep(1, 1), IN + nstep(13, 1, 1, 1) + nstep(2, 1, 1, 1) + nstep(14, *[1] * 100) * 3, *[IN + nstep(2, 1, 1, 1) + nstep(3, h) + nstep(5, 0, *[1] * 90) for h in range(5)], IN + nstep(3) + nstep(6, 0, 1, 1), nstep(10, 1, 2, 3) + nstep(10 + 128, 7, 7, 7), nstep(9, 6),
    *[IN + nstep(11, *f[:200]) + nstep(12, *f[:200]) for f in fs[:30]], OUT + nstep(128 + 11, *fs[2][:200]), IN + nstep(15, *[1] * 9) + nstep(2, 1, 1))
FULL = nstep(0, 0) + nstep(1, 0) + nstep(2, *[1] * 100) + nstep(2, *[1] * 60) + nstep(3)
for i, b in enumerate((FULL + nstep(3, 4) + nstep(4, 0) + nstep(5, 0, *[1] * 100) * 3, FULL + nstep(4, 0) + nstep(5, 0, *[1] * 100) + nstep(3, 4) + nstep(5, 0, *[1] * 50) * 4, IN + nstep(6, 0, *[1] * 80) * 5 + nstep(7, 0), OUT + nstep(6, 0, *[1] * 79) * 5, IN + nstep(3, 2) + nstep(6, 0, 1, 1) + nstep(2, 1, 1) + nstep(5, 0, *[1] * 50), OUT + nstep(6, 0, 1, 1) + nstep(128 + 3, 2) + nstep(6, 0, 1, 1) + nstep(128 + 2, 1, 1))):
    open(f"{out}/irohnode/full-{i}", "wb").write(b)
# iroh for the wasm app: the same shape of steps (iroh/page_door.blood says what each does). A high bit: the other honest device.
O = 128
P = nstep(0) + nstep(O + 1, 0)
R = nstep(4, 0, 1, 1) + nstep(O + 4, 0, 1, 1)
put("irohpage", P + R + nstep(2, 0, 1, 1) * 3 + nstep(O + 3, 0, *[1] * 200) * 3 + nstep(4, 0, *[1] * 9), P + R + nstep(3, 0, *[1] * 250) * 9 + nstep(O + 5, 0), P + nstep(0x10, 0) + nstep(O + 0x11, 0) + R + nstep(4, 1, 1) + nstep(O + 4, 1, 1) + nstep(2, 1) + nstep(2, 0) + nstep(O + 2, 1),
    nstep(O) + nstep(1, 0) + R + nstep(O + 3, 0, *[1] * 99), nstep(1, 1) + nstep(7, 0) + nstep(0x17, 0) + R, nstep(1, 2) + R, nstep(0) + nstep(6) + nstep(7, 0) + R + nstep(0x47, 0) + nstep(0x27, 0, *b"abc") + nstep(0x19, 0), nstep(0) + nstep(6) + nstep(8, 0, 0, 0xff, 0xff, 0xff, 0xff), nstep(6) + nstep(0x37, 0, *[1] * 230), nstep(0) + nstep(6) + nstep(7, 0) + nstep(4, 0, 1, 1) + nstep(0x37, 0, *[1] * 230) + nstep(15, *[1] * 9) + nstep(4, 0, 1, 1), nstep(0) + nstep(6) + nstep(O + 1, 0) + R, nstep(0x3D, 1) + nstep(15, *[1] * 9), P + R + nstep(2, 0, 1) * 2 + R, nstep(0) + nstep(0x26, 1) + nstep(7, 0) + nstep(0x26, 0x56), nstep(6) * 20,
    nstep(14, 27) + nstep(O + 14, 11) + nstep(15, 1) + nstep(2, 0) + nstep(O + 2, 0) + R + nstep(4, 1, 1), nstep(14, 19) + nstep(0x16) + nstep(0x7F, *[1] * 40), P + nstep(13, *[1] * 9) + nstep(3, 0, *[1] * 99) + R, P + R + nstep(0x1D) + nstep(3, 0, 1, 1) + nstep(0x1F, *[1] * 9) + nstep(0x2D) + nstep(0x1F, *[1] * 20) + R,
    P + R + nstep(0x4D, 200) + nstep(3, 0, 1, 1) + nstep(0x5D, 3) + nstep(0x6D) + nstep(0x3D) + nstep(0x7D), P + nstep(11, *b"\x0d\2") + nstep(11, *b"\x0a12345678") + nstep(11, *b"\x0bno") + nstep(12, 1, 2, 3) + nstep(0x2C, 0x40, *range(60)) + nstep(0x4C, 0xC0, 0, 0, 0, 1, *bytes(90)), *[nstep(0) + nstep(6) + nstep(k, 0, *[1] * h) for k in (0x39,) for h in range(4)],
    *[nstep(6) + nstep(10, *f[:200]) + nstep(0x1A, *f[:200]) for f in fs[:30]], nstep(1, 1) + nstep(10, *fs[2][:200]) + nstep(0x39, 0, 1))
