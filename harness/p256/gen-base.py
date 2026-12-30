#!/usr/bin/env python3
"""The table BASE of blood/p256/params.blood: (j + 1) 256^i G for i from 0 to 32
and j from 0 to 7, affine, in Montgomery form, by schoolbook arithmetic. Prints
what the file should have; --check compares. p256_tests.blood works the rows
out again in Blood.
    python3 -I harness/p256/gen-base.py [--check]"""
import os, sys
N = 4
q = 2**256 - 2**224 + 2**192 + 2**96 - 1
g = (0x6b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c296,
     0x4fe342e2fe1a7f9b8ee7eb4a7c0f9e162bce33576b315ececbb6406837bf51f5)

def add(a, b):
    if a == b: l = (3 * a[0] * a[0] - 3) * pow(2 * a[1], -1, q) % q
    else: l = (b[1] - a[1]) * pow(b[0] - a[0], -1, q) % q
    x = (l * l - a[0] - b[0]) % q
    return x, (l * (a[0] - x) - a[1]) % q

rows = []
for i in range(8 * N + 1):
    c = g
    for j in range(8):
        rows.append(c)
        c = add(c, g)
    for _ in range(8): g = add(g, g)
limbs = lambda v: ", ".join("0x%016x" % ((v << 64 * N) % q >> 64 * i & 2**64 - 1) for i in range(N))
text = "pub const BASE: [[u64; %d]; %d] = [\n" % (2 * N, len(rows)) + "".join(f"    [{limbs(x)}, {limbs(y)}],\n" for x, y in rows) + "]\n"
if "--check" in sys.argv:
    have = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../blood/p256/params.blood")).read()
    sys.exit(0 if text in have else "blood/p256/params.blood has another table")
print(text, end="")
