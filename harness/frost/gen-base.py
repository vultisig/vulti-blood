#!/usr/bin/env python3
"""The tables BASE and ODD of blood/frost/edwards.blood, by schoolbook
arithmetic: (j + 1) 256^i B for i from 0 to 31 and j from 0 to 7, and
(2 j + 1) B for j from 0 to 63, each point as y + x, y - x and 2 d x y mod p
in four words. Prints what the file should have; --check compares.
frost_tests.blood works the points out again in Blood.
    python3 -I harness/frost/gen-base.py [--check]"""
import os, sys
p = 2**255 - 19
d = -121665 * pow(121666, -1, p) % p
y = 4 * pow(5, -1, p) % p
x = 15112221349535400772501151409588531511454012693041857206046113283949847762202

def add(a, b):
    t = d * a[0] * b[0] * a[1] * b[1]
    return ((a[0] * b[1] + b[0] * a[1]) * pow(1 + t, -1, p) % p,
            (a[1] * b[1] + a[0] * b[0]) * pow(1 - t, -1, p) % p)

assert (-x * x + y * y - 1 - d * x * x * y * y) % p == 0 and x % 2 == 0
rows, g = [], (x, y)
for i in range(32):
    c = g
    for j in range(8):
        rows.append(c)
        c = add(c, g)
    for _ in range(8): g = add(g, g)
odd = [(x, y)]
for _ in range(63): odd.append(add(odd[-1], add((x, y), (x, y))))
def words(v): return ", ".join("0x%016x" % (v % p >> 64 * i & 2**64 - 1) for i in range(4))
def table(name, l):
    return "const %s: [[u64; 12]; %d] = [\n" % (name, len(l)) + "".join(
        f"    [{words(y + x)}, {words(y - x)}, {words(2 * d * x * y)}],\n" for x, y in l) + "]\n"
text = table("BASE", rows) + "\n/// (2 j + 1) B for j from 0 to 63, in the same form.\n" + table("ODD", odd)
if "--check" in sys.argv:
    have = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../blood/frost/edwards.blood")).read()
    sys.exit(0 if text in have else "blood/frost/edwards.blood has another table")
print(text, end="")
