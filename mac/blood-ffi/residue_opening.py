#!/usr/bin/env python3
"""The file residue_opening.c reads: patterns (residue_look.h) of the vault that
its random bytes make. Worked out here from those draws: nobody's keys.

  residue_opening.py > file

Draws, in order: the setups of devices 1 (x x n k k e e e), 4 and 5 (x x n e e e),
then the vault secret m. The vault's keys are vault3.rs's, made of m."""
import base64, hashlib, hmac

P = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFC7634D81F4372DDF581A0DB248B0A77AECEC196ACCC52973
K = 0xFFFFFFFF00000000FFFFFFFFFFFFFFFFBCE6FAADA7179E84F3B9CAC2FC632551


def drawn(c, n): return bytes(((256 * c + j + 1) * 0x9E3779B1 & 0xFFFFFFFF) >> 23 & 255 for j in range(n))
def plain(name, b): print(name, bytes(b).hex())
# The allocator writes over the first 16 bytes of a freed block: `tail` lies wholly after them.
def pair(name, b): plain(name, b[8:24]); plain(name + ",tail", b[-16:])


def scalar(name, v, order):
    size = 48 if order == P else 32
    plain(name + ",hex", v.to_bytes(size, "big").hex().upper().encode()[-24:-8])
    pair(name + ",big", v.to_bytes(size, "big"))
    pair(name + ",little", v.to_bytes(size, "little"))
    pair(name + ",montgomery", (v * 2 ** (8 * size) % order).to_bytes(size, "little"))


def number(c, order):
    v = int.from_bytes(drawn(c, 48 if order == P else 32), "big")
    assert 0 < v < order, "a draw that is refused"
    return v


def hkdf(m, label, n):
    prk, t, out = hmac.new(bytes(32), m, "sha256").digest(), b"", b""
    while len(out) < n: t = hmac.new(prk, t + label + bytes([len(out) // 32 + 1]), "sha256").digest(); out += t
    return out[:n]


def to_scalar(m, dst):
    h = hashlib.sha384()
    for p in (dst, m): h.update(len(p).to_bytes(4, "big") + p)
    return int.from_bytes(h.digest(), "big") % P


x = [(number(a, P), number(a + 1, P)) for a in (0, 8, 14)]
k = number(3, K), number(4, K)
for c in (2, 10, 16): number(c, P)
scalar("k", k[0], K)
for i in (1, 4, 5):
    scalar(f"share{i}.x", sum(a + b * i for a, b in x) % P, P)
    scalar(f"share{i}.k", (k[0] + k[1] * i) % K, K)
m = drawn(20, 32)
number(21, P)
plain("m,start", m[:16]); plain("m,end", m[16:])
for name, label, n in (("author", "author-key", 32), ("codes", "code-piece-key", 32), ("entry.kem", "entry-kem", 64), ("retire.pq", "retire-pq", 32)):
    b = hkdf(m, b"vulti/" + label.encode() + b"/v3", n)
    plain(name + ",start", b[:16]); plain(name + ",end", b[-16:])
scalar("entry.ec", to_scalar(m, b"vulti/entry-key/v3"), P)
scalar("retire.ec", to_scalar(m, b"vulti/retire-ec/v3"), P)
password = b"a password that no one has, made up"
plain("password,start", password[:16]); plain("password,end", password[-16:]); plain("password", password)
code = base64.b32encode(hashlib.sha512(b"a code").digest()[:35])
plain("code", code); pair("code,text", code); pair("code,bytes", base64.b32decode(code))
passphrase = b"nine lives of a grey cat, and a tail"
plain("passphrase,start", passphrase[:16]); plain("passphrase,end", passphrase[-16:]); plain("passphrase", passphrase)
