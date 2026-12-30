#!/usr/bin/env python3
"""Writes the end of blood/p384/params.blood: the multiples of G that `mul_base` adds up.
From the published p, b and G alone (SP 800-186); every point is checked to
be on the curve, and the Blood test "the table of multiples of G" and the
differential against the p384 crate check it again.

    python3 -I harness/p384/gen-base.py >> blood/p384/params.blood     (after taking the old table out)"""
P = 2**384 - 2**128 - 2**96 + 2**32 - 1
B = 0xb3312fa7e23ee7e4988e056be3f82d19181d9c6efe8141120314088f5013875ac656398d8a2ed19d2a85c8edd3ec2aef
G = (0xaa87ca22be8b05378eb1c71ef320ad746e1d3b628ba79b9859f741e082542a385502f25dbf55296c3a545e3872760ab7,
     0x3617de4a96262c6f5d9e98bf9292dc29f8f41dbd289a147ce9da3113b5f0b8c00a60b1ce1d7e819d7a431d7c90ea0e5f)

def add(p, q):
    (x1, y1), (x2, y2) = p, q
    if x1 == x2:
        assert y1 == y2
        l = (3 * x1 * x1 - 3) * pow(2 * y1, -1, P) % P
    else:
        l = (y2 - y1) * pow(x2 - x1, -1, P) % P
    x3 = (l * l - x1 - x2) % P
    return x3, (l * (x1 - x3) - y1) % P

print("""
/// Multiples of G, written by harness/p384/gen-base.py: do not edit.
/// BASE[i][j] is the point (j + 1) 2^(16 i) G, for i in 0..25 and j in 0..8:
/// x, then y, six limbs each in Montgomery form. `mul_base` (point.blood)
/// says how they are read.
pub const BASE: [[[u64; 12]; 8]; 25] = [""")
row = G
for i in range(25):
    print("    [")
    t = row
    for j in range(8):
        x, y = t
        assert (y * y - x**3 + 3 * x - B) % P == 0
        limbs = [(v * 2**384 % P) >> (64 * k) & (2**64 - 1) for v in (x, y) for k in range(6)]
        print("        [" + ", ".join(f"0x{l:016x}" for l in limbs) + "],")
        t = add(t, row) if j < 7 else t
    print("    ],")
    for _ in range(16):
        row = add(row, row)
print("]")
