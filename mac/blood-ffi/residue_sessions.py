#!/usr/bin/env python3
"""The file residue_sessions.c reads: the random bytes it gives the library, and
what every secret made of them looks like.

  residue_sessions.py > plan

Devices 1, 2 and 3 set up a vault, then 1 and 2 reshare it, and 1 unlocks. All of it is worked out here
from the draws, which are made of a counter: nobody's keys. Lines: `draw <hex>`, `<kind> <16 bytes, hex>`."""
import hashlib

P = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFC7634D81F4372DDF581A0DB248B0A77AECEC196ACCC52973
K = 0xFFFFFFFF00000000FFFFFFFFFFFFFFFFBCE6FAADA7179E84F3B9CAC2FC632551
E = 2**252 + 27742317777372353535851937790883648493
count, seen = 0, set()


def draw(n):
    global count
    count += 1
    b = hashlib.shake_256(b"residue_sessions %d" % count).digest(n)
    print("draw", b.hex())
    return b


def show(kind, b):
    assert len(b) == 16
    if (b not in seen): seen.add(b); print(kind, b.hex())


def ends(kind, b):
    """The middle, and the last 16 bytes: the allocator writes over the first 16 of a freed block."""
    middle = len(b) // 2 - 8
    show(kind, b[middle:middle + 16]); show(kind, b[-16:])


def forms(kind, v, order):
    size = 48 if order == P else 32
    if order == E:
        text = "[%s]" % ",".join(map(str, v.to_bytes(32, "little")))
        show(kind + ",text", text.encode()[40:56])
    else:
        show(kind + ",text", v.to_bytes(size, "big").hex().upper().encode()[-24:-8])
        ends(kind + ",big", v.to_bytes(size, "big"))
    ends(kind + ",little", v.to_bytes(size, "little"))
    ends(kind + ",montgomery", (v * 2 ** (8 * size) % order).to_bytes(size, "little"))


def scalar(kind, order):
    if order == E:
        b = draw(64); show(kind + ",drawn", b[8:24]); show(kind + ",drawn", b[-16:]); v = int.from_bytes(b, "little") % E
    else:
        v = int.from_bytes(draw(48 if order == P else 32), "big"); assert v < order
    forms(kind, v, order)
    return v


def at(c, x, order): return (c[0] + c[1] * x) % order


def setup(ids):
    all = {}
    for i in ids:
        x = [scalar("poly.x", P), scalar("poly.x", P)]; scalar("nonce.x", P)
        k = [scalar("k", K), scalar("poly.k", K)] if i == 1 else None
        e = [scalar("poly.root", E), scalar("poly.root", E)]; scalar("nonce.root", E)
        all[i] = x, k, e
    return all


def parts(all, ids):
    got = {}
    for m in ids:
        sums = [0, 0, 0]
        for x, k, e in all.values():
            for n, (c, o, name) in enumerate([(x, P, "part.x"), (k, K, "part.k"), (e, E, "part.root")]):
                if c: v = at(c, m, o); forms(name, v, o); sums[n] = (sums[n] + v) % o
        got[m] = sums
        for v, o, name in zip(sums, (P, K, E), ("share.x", "share.k", "share.root")): forms(name, v, o)
    return got


held = parts(setup([1, 2, 3]), [1, 2, 3])
again = {}
for i, other in (1, 2), (2, 1):
    c = []
    # The weighted share, and one coefficient drawn.
    for v, o, name in zip(held[i], (P, K, E), ("x", "k", "root")):
        w = v * other * pow(other - i, -1, o) % o
        forms("poly." + name, w, o)
        c.append([w, scalar("poly." + name, o)])
    again[i] = c
parts(again, [1, 2, 3])
scalar("nonce.unlock", P)
# A setup whose last draw is a zero: refused when all else is drawn.
scalar("poly.x", P); scalar("poly.x", P); scalar("nonce.x", P); scalar("k", K); scalar("poly.k", K); scalar("poly.root", E); scalar("poly.root", E)
print("draw", "00" * 64)
