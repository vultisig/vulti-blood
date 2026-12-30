#!/usr/bin/env python3
"""Marked copies of blood/seal, for the times of `deal` and `sum` (EXPERIMENT,
reports/crypto/passkey-scrub.md). `mark_seal.py <new folder> <none|middle|few>`:
middle is the list of reports/fork/scrub.md with the layer above the field;
few leaves out the small functions on scalars and polynomials.
`random_scalar` needs its mark in middle: without it a whole coefficient of the
polynomial stays on the stack after `deal` and `reshare_part`."""
import os, re, shutil, sys

SEAM = {"seam.blood": ["vs_seal", "vs_open_secret", "vs_open_shared", "vs_open_x", "vs_public_of_secret", "vs_random_scalar", "vs_deal", "vs_reshare_part", "vs_sum", "vs_interpolate", "put_shares"],
        "seal.blood": ["seal", "cipher", "open_with_shared", "open_with_x", "open_with_secret", "PublicKey.of_secret"],
        "p256_point.blood": ["mul", "mul_base", "add_affine", "times_16", "to_affine", "add", "double"], "p256_mont.blood": ["minv", "divsteps"], "pq_share.blood": ["deal", "reshare_part", "sum", "interpolate"]}
SMALL = {"seal.blood": ["times", "PublicKey.from_bytes", "PublicKey.put"], "rng.blood": ["Scalar.from_bytes", "Scalar.limbs", "Scalar.to_bytes", "random_scalar"],
         "p256_mont.blood": ["from_mont", "to_mont", "limbs_of", "bytes_of"], "p256_point.blood": ["scalar_into", "secret_into", "decode", "decode_key", "fsqrt"],
         "pq_share.blood": ["coeff", "eval", "Poly.new", "Poly.share_for", "set_coeff", "lagrange_at_zero"]}
out, level = sys.argv[1:]
root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
os.makedirs(out)
for f in os.listdir(os.path.join(root, "blood/seal")):
    if f.endswith(".blood") and f != ".blood": shutil.copy(os.path.join(root, "blood/seal", f), out)
for group in {"none": [], "few": [SEAM], "middle": [SEAM, SMALL]}[level]:
    for f, names in group.items():
        for n in names:
            p = os.path.join(out, f)
            lines = open(p).read().split("\n")
            at = [i for i, l in enumerate(lines) if re.match(r"(pub )?fn " + re.escape(n) + r"\(", l)]
            if not at:
                print("not there:", f, n)
                continue
            assert len(at) == 1, (f, n)
            i = j = at[0]
            while lines[j - 1].startswith("@"):  # @scrub refuses @inline beside it
                j -= 1
                lines[j] = re.sub(r"@inline(\(\w+\))?\s*", "", lines[j])
            lines[i:i] = ["@scrub"]
            lines[j:i] = [l for l in lines[j:i] if l.strip()]
            open(p, "w").write("\n".join(lines))
