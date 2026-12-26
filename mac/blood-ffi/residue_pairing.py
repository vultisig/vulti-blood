#!/usr/bin/env python3
"""The file residue_pairing.c reads (residue_look.h): a handshake of the case
program, with what was drawn in it, and patterns of all that is secret in it,
worked out here. The device's key and what is sealed to it are made up here.

  vb-mac-cases 1 1 pairing | residue_pairing.py > file"""
import hashlib, hmac, struct, sys

P3 = 2**384 - 2**128 - 2**96 + 2**32 - 1
B3 = 0xb3312fa7e23ee7e4988e056be3f82d19181d9c6efe8141120314088f5013875ac656398d8a2ed19d2a85c8edd3ec2aef
N3 = 0xffffffffffffffffffffffffffffffffffffffffffffffffc7634d81f4372ddf581a0db248b0a77aecec196accc52973
P2 = 2**256 - 2**224 + 2**192 + 2**96 - 1
N2 = 0xffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551
G2 = (0x6b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c296, 0x4fe342e2fe1a7f9b8ee7eb4a7c0f9e162bce33576b315ececbb6406837bf51f5)


def add(a, b, p):
    if a is None: return b
    if b is None: return a
    if a[0] == b[0]:
        if (a[1] + b[1]) % p == 0: return None
        s = (3 * a[0] * a[0] - 3) * pow(2 * a[1], -1, p) % p
    else: s = (b[1] - a[1]) * pow(b[0] - a[0], -1, p) % p
    x = (s * s - a[0] - b[0]) % p
    return x, (s * (a[0] - x) - a[1]) % p


def mul(k, a, p):
    r = None
    while k:
        if k & 1: r = add(r, a, p)
        a = add(a, a, p); k >>= 1
    return r


def point384(b):
    x = int.from_bytes(b[1:], "big"); y = pow((x**3 - 3 * x + B3) % P3, (P3 + 1) // 4, P3)
    return x, y if y & 1 == b[0] & 1 else P3 - y


def plain(name, b): print(name, bytes(b).hex())
# The allocator writes over the first 16 bytes of a freed block: `tail` lies wholly after them.
def pair(name, b): plain(name, b[8:24]); plain(name + ",tail", b[-16:])
def secret(name, b):
    plain(name + ",start", b[:16])
    if len(b) >= 32: plain(name + ",end", b[-16:])
def scalar(name, v, order, size):
    pair(name + ",big", v.to_bytes(size, "big"))
    pair(name + ",little", v.to_bytes(size, "little"))
    pair(name + ",montgomery", (v * 2 ** (8 * size) % order).to_bytes(size, "little"))


def mac(k, m): return hmac.new(k, m, "sha256").digest()


# ------------------------------------------------------------ the cases
data = sys.stdin.buffer.read(); at = 0; cases = []
while True:
    n, = struct.unpack_from("<I", data, at); at += 4
    if not n: break
    r = data[at:at + n]; at += n
    def take(k):
        global q
        q += k; return r[q - k:q]
    q = 0; name = take(take(1)[0] & 127).decode()
    args = [take(struct.unpack("<I", take(4))[0]) for _ in range(take(1)[0])]
    take(8 * take(1)[0]); random = take(struct.unpack("<I", take(4))[0]); take(4)
    cases.append((name, args, random, r[q:]))


def pick(start, names):
    """The first run of cases from `start` on with the names, each answered with u8 0; others lie between."""
    out = []
    for i in range(start, len(cases)):
        if len(out) == len(names): return out
        if cases[i][0] == names[len(out)] and cases[i][3][:1] == b"\0": out.append(cases[i])
        elif cases[i][0] == names[0]: out = [cases[i]]
    raise SystemExit("no handshake among the cases")


HAND = ["session_initiator_new", "session_responder_new_begin", "session_responder_new_sign", "session_responder_new_end",
        "session_initiator_finish_begin", "session_initiator_finish_sign", "session_initiator_finish_end", "session_responder_complete"]
new, begin, rsign, rend, fbegin, fsign, fend, comp = pick(0, HAND)
for name, b in (("purpose", new[1][0]), ("key_a", new[1][1]), ("draws_new", new[2]), ("key_b", rsign[1][0]), ("seed_b", rsign[1][1]), ("draws_b", rsign[2]), ("sig_b", rend[1][0]),
                ("peers", fbegin[1][1]), ("seed_a", fsign[1][0]), ("draws_a", fsign[2]), ("sig_a", fend[1][0]), ("peers_b", begin[1][1])): plain(name, b)
eph_a, sid, qrs = new[2][-80:-32], new[2][-32:-16], new[2][-16:]
eph_b, kem = rsign[2][-144:-96], rsign[2][-96:-32]
m = fsign[2][:32]
resp, fin = fbegin[1][0], comp[1][0]
if len(fsign[2]) != 64: raise SystemExit("other draws")
scalar("ephemeral.a", int.from_bytes(eph_a, "big"), N3, 48); scalar("ephemeral.b", int.from_bytes(eph_b, "big"), N3, 48)
plain("qr.secret,raw", qrs); secret("qr.secret,hex", qrs.hex().upper().encode())
secret("kem.seed", kem); secret("kem.m", m)
secret("seed.a", fsign[1][0]); secret("seed.b", rsign[1][1])
secret("rnd.a", fsign[2][32:]); secret("rnd.b", rsign[2][-32:])
for who, s in (("a", fsign[1][0]), ("b", rsign[1][1])): secret("mldsa.K." + who, hashlib.shake_256(s + b"\6\5").digest(128)[96:])
x = mul(int.from_bytes(eph_a, "big"), point384(resp[33:82]), P3)[0].to_bytes(48, "big")
secret("shared.x", x)
ek = resp[82:1266]
ss = hashlib.sha3_512(m + hashlib.sha3_256(ek).digest()).digest()[:32]
secret("shared.kem", ss)
qr = begin[1][0].decode().strip(); offer = bytes.fromhex(qr[qr.upper().index("VULTI1:") + 7:])
if offer[100:] != qrs or offer[2:18] != sid: raise SystemExit("not this QR")
DST = b"vulti/handshake/v3"
th1 = hashlib.sha256(DST + offer + resp[:33] + resp[33:82] + ek + resp[1266:3218]).digest()
th2 = hashlib.sha256(DST + th1 + fin[:1088] + fin[1088:3040]).digest()
prk = mac(qrs, x + ss + th2)
if mac(prk, b"vulti/hs2/confirm/i\1") != fin[3040:3072]: raise SystemExit("not these keys")
secret("prk", prk); secret("key.i2r", mac(prk, b"vulti/hs2/key/i2r\1")); secret("key.r2i", mac(prk, b"vulti/hs2/key/r2i\1"))

# --------------------------------------------- what is sealed to a device's key
text = lambda s: struct.pack("<I", len(s)) + s
d = int.from_bytes(hashlib.sha256(b"a device").digest(), "big")
own = mul(d, G2, P2); own = b"\4" + own[0].to_bytes(32, "big") + own[1].to_bytes(32, "big")
r1, r2 = (hashlib.sha256(s).digest() for s in (b"first", b"second"))
password, notes, code, passkey = b"a password that no one has, made up", b"notes that say \xe2\x80\x9cnothing\xe2\x80\x9d, twice", b"JBSWY3DPEHPK3PXPKRSXG5CTMVRXEZLUKN2HE2LO", hashlib.sha256(b"a passkey").digest()
number, site, user = b"4111 1111 1111 1111 made up by us", b"a-site-that-nobody-has-yet.example", b"somebody-made-up@nowhere.example"
zero = lambda n: bytes(n)
def login(password, notes, extra):
    e = text(b"e1") + text(b"bank.com") + text(b"me") + text(password) + text(notes) + b"\1" + zero(17) + b"\0"
    if extra: e += b"\1" + text(code) + text(b"") + text(b"") + b"\6" + struct.pack("<I", 30) + zero(4) + b"\1" + text(b"bank.com") + text(b"\1") + text(b"\2") + text(b"me") + text(b"") + text(passkey) + zero(8) + b"\0" + zero(4) + b"\0"
    else: e += b"\0\0\0" + zero(4) + b"\1" + text(b"card") + text(b"t") + struct.pack("<I", 1) + text(b"number") + text(number) + text(b"")
    return e + b"\0\0" + zero(8) + b"\0\0" + zero(4) + text(b"") + text(b"") + zero(4) + b"\0"
plain("package", text(b"0123456789abcdef") + struct.pack("<QI", 7, 2) + login(password, notes, True) + login(b"", b"", False) + struct.pack("<I", 1) + text(b"e1"))
plain("note", text(site) + text(user) + text(b"add") + struct.pack("<Q", 5) + text(b"a phone made up, and this its name"))
plain("own", own); plain("r1", r1); plain("r2", r2)
for name, r in (("x1", r1), ("x2", r2)):
    v = mul(d * int.from_bytes(r, "big"), G2, P2)[0].to_bytes(32, "big"); plain(name, v); secret("sealed." + name, v)
scalar("sealed.r1", int.from_bytes(r1, "big"), N2, 32); scalar("sealed.r2", int.from_bytes(r2, "big"), N2, 32)
for name, b in (("password", password), ("notes", notes), ("code", code), ("card", number), ("passkey", passkey), ("site", site), ("user", user), ("by", b"a phone made up, and this its name")): secret(name, b)
secret("passkey,hex", passkey.hex().encode())
plain("password", password); plain("message", b"a message between the two devices"); secret("message", b"a message between the two devices")
