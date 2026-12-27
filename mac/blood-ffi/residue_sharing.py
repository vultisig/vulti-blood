#!/usr/bin/env python3
"""The file residue_sharing.c reads (residue_look.h): frames of a made-up vault's
entries, and patterns of every secret in them. Nobody's logins.

  residue_sharing.py > file

The package is sealed by the library itself with the program's random bytes: the
ephemeral scalar is its first draw, so the device key's answer is worked out here."""
import struct

P = 0xFFFFFFFF00000001000000000000000000000000FFFFFFFFFFFFFFFFFFFFFFFF
N = 0xFFFFFFFF00000000FFFFFFFFFFFFFFFFBCE6FAADA7179E84F3B9CAC2FC632551
G = (0x6B17D1F2E12C4247F8BCE6E563A440F277037D812DEB33A0F4A13945D898C296, 0x4FE342E2FE1A7F9B8EE7EB4A7C0F9E162BCE33576B315ECECBB6406837BF51F5)


def add(p, q):
    if p is None or q is None: return p or q
    if p[0] == q[0]:
        if (p[1] + q[1]) % P == 0: return None
        m = (3 * p[0] * p[0] - 3) * pow(2 * p[1], -1, P)
    else: m = (q[1] - p[1]) * pow(q[0] - p[0], -1, P)
    x = (m * m - p[0] - q[0]) % P
    return x, (m * (p[0] - x) - p[1]) % P


def times(k, p):
    out = None
    while k:
        if k & 1: out = add(out, p)
        p = add(p, p); k >>= 1
    return out


def drawn(c, n): return bytes(((256 * c + j + 1) * 0x9E3779B1 & 0xFFFFFFFF) >> 23 & 255 for j in range(n))
def x963(p): return b"\4" + p[0].to_bytes(32, "big") + p[1].to_bytes(32, "big")


u32 = lambda n: struct.pack("<I", n)
u64 = lambda n: struct.pack("<Q", n)
b = lambda x: u32(len(x)) + x
s = lambda t: b(t.encode())
texts = lambda all: u32(len(all)) + b"".join(map(s, all))
some = lambda x: b"\0" if x is None else b"\1" + x


def item(kind, title, fields): return s(kind) + s(title) + u32(len(fields)) + b"".join(s(k) + s(v) for k, v in sorted(fields.items())) + s("")
def entry(id, host="", user="", password="", notes="", file=None, totp=None, passkey=None, past=(), item=None, edit_of=None):
    return (s(id) + s(host) + s(user) + s(password) + s(notes) + b"\0" + u64(5) + u64(6) + b"\0" + some(file) + some(totp) + some(passkey) + some(edit_of)
            + u32(len(past)) + b"".join(s(p) + u64(3) for p in past) + some(item) + b"\0" + b"\0" + u64(0) + b"\0\0" + u32(0) + s("") + s("") + u32(0) + b"\0")


SECRET = {
    "password": "correct horse battery staple, long", "short": "Tr0ub4dor&3-mine", "notes": "what the bank asked: the first dog's name", "past": "the password that was here before it",
    "code": "KRSXG5CTMVRXEZLUKN2HE2LOM5GG64TF", "cvv": "731 is the number on the back of it", "number": "4929 1234 5678 9012 3456 7890 1234", "pin": "2468 and 1357 and 9753 are my pins",
    "secret": "sk-live-51Hqzjvkwpxbrnmtyhdgslfca", "passphrase": "nine lives of a grey cat at night", "sshkey": "-----BEGIN OPENSSH PRIVATE KEY-----b3Blb", "wifi": "the network's password is this one",
    "file": "9f86d081884c7d659a2feaa0c55ad015a3bf4f1b", "note": "a secure note whose text is its secret",
}
login = lambda **more: entry("l1", "bank.com", "ann", SECRET["password"], SECRET["notes"], **more)
code = s(SECRET["code"]) + s("i") + s("a") + b"\6" + u32(30) + bytes(4) + b""
code = s(SECRET["code"]) + s("i") + s("a") + b"\6" + u32(30) + b"\0" + b"\0" + b"\0" + b"\0"
key = drawn(900, 32)
passkey = s("bank.com") + b(b"\1") + b(b"\2") + s("u") + s("d") + b(key) + u64(3)
file = s("l") + s("n") + s("m") + u64(9) + s("ab" * 32) + s(SECRET["file"]) + s("")
every = [
    login(totp=code, passkey=passkey, past=[SECRET["past"]]), entry("l2", "news.com", "bob", SECRET["short"]), entry("l3", "shop.com", "bob", SECRET["short"]),
    entry("c", item=item("card", "", {"number": SECRET["number"], "cvv": SECRET["cvv"], "pin": SECRET["pin"]})), entry("n", notes=SECRET["note"], item=item("note", "t", {})),
    entry("k", item=item("secret", "t", {"type": "API key", "secret": SECRET["secret"], "passphrase": SECRET["passphrase"]})),
    entry("h", item=item("ssh", "t", {"private_key": SECRET["sshkey"], "public_key": "ssh-ed25519 A me"})), entry("w", item=item("wifi", "t", {"ssid": "home", "password": SECRET["wifi"]})), entry("f", file=file),
]
grant = s("g") + texts(["l1", "k", "l2"]) + u32(1) + s("use") + u64(1) + u64(99) + b"\0"
def member(id, ask): return s(id) + s("bot") + s("mac") + b(b"") + b(b"") + u32(0) + u64(0) + u64(0) + s("") + s("") + u64(0) + u64(0) + b"\0\0" + u32(0) + u32(0) + bytes([ask, ask]) + u32(0) + (u32(1) + grant if ask else u32(0))
state = b"\1" + u32(0) + u32(2) + member("m1", 1) + member("m2", 0) + u64(1) + u64(1) + s("") + b"\1" + texts(["note", "card", "identity", "wifi", "secret", "ssh", "file"])
granted = s("l1") + s("bank.com") + s("ann") + s(SECRET["password"]) + s(SECRET["notes"]) + s("") * 5 + s("k") + s("") * 2 + s(SECRET["secret"]) + s("") + s("secret") + s("t") + s("API key") + s(SECRET["passphrase"]) + s("")
d = int.from_bytes(drawn(901, 32), "big") % N
own = times(d, G)
r = int.from_bytes(drawn(0, 32), "big")
assert 0 < r < N, "a draw that is refused"
x = times(r, own)[0].to_bytes(32, "big")

for name, v in {
    "entries": u32(len(every)) + b"".join(every), "one": every[0], "key": every[5], "state": state, "own": x963(own), "x": x,
    "grant": s("g") + s("m1") + u64(9) + s("use") + u32(2) + granted, "nogrant": s("g") + s("m1") + u64(9) + s("use") + u32(0),
    # A package but for its vault, which comes before.
    "package": u32(1) + b"\1" + b(x963(own)) + s("f") + s("m1") + u64(5) + u32(len(every)) + b"".join(every) + u64(1) + u32(0) + u32(0),
}.items(): print(name, v.hex())
for name, t in SECRET.items():
    t = t.encode()
    print(name + ",start", t[:16].hex())
    if len(t) > 31: print(name + ",end", t[-16:].hex())
print("passkey,start", key[:16].hex()); print("passkey,end", key[16:].hex())
print("passkey,hex", key.hex()[:16].encode().hex()); print("passkey,hex,end", key.hex()[-16:].encode().hex())
print("x,start", x[:16].hex()); print("x,end", x[16:].hex()); print("x,little", x[::-1][:16].hex()); print("x,little,end", x[::-1][16:].hex())
