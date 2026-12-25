#!/usr/bin/env python3
"""Deliberately broken copies of the primitive ports, built outside the
repository: each must be caught by the port's own harness. The changes are
those described in reports/crypto/<port>.md, kept in step with the source.
    python3 -I harness-ct/tools/broken.py <repo root> <output dir> [name part]
Library of each: <output dir>/<name>/lib (for V?_BLOOD_LIB_DIR)."""
import os, subprocess, sys
root, dst = map(os.path.abspath, sys.argv[1:3])
only = sys.argv[3] if len(sys.argv) > 3 else ""
LIB = {"p256": "vp", "p384": "vq", "mlkem": "vb", "mldsa": "vd", "frost": "vf"}
def curve(pkg):
    return {
        f"{pkg}-carry": (pkg, "mont.blood", [("    csel(mask_of(hi | (bw ^ 1)), r, t)", "    csel(mask_of(bw ^ 1), r, t)")]),
        f"{pkg}-off-curve": (pkg, "point.blood", [("if eq(fsqr(y), curve_rhs(x)) == 0 { fail .BadPoint }", "if false { fail .BadPoint }")]),
        f"{pkg}-rfc6979": (pkg, "ecdsa.blood", [("    drbg_step(mut kk, mut v, 1, d, h1)\n", "")]),
        f"{pkg}-sig-range": (pkg, "ecdsa.blood", [("if lt(r, FQ.m) == 0 || lt(s, FQ.m) == 0 { fail .BadSignature }", "")]),
    }
COPIES = {
    **curve("p256"), **curve("p384"),
    "p256-sswu-sign": ("p256", "h2c.blood", [("csel(mask_of(same), y3, mneg(y3, FP))", "y3")]),
    "mlkem-rounding": ("mlkem", "poly.blood", [("(x << d) + 1664", "(x << d) + 1665")]),
    "mlkem-short-copy": ("mlkem", "mlkem.blood", [("ct_copy_if(bad, mut g[0..32], kbar)", "ct_copy_if(bad, mut g[0..31], kbar[0..31])")]),
    "mldsa-decompose": ("mldsa", "field.blood", [("a1 * 1025", "a1 * 1024")]),
    "mldsa-hint-repeat": ("mldsa", "poly.blood", [("src[idx - 1] >= src[idx]", "src[idx - 1] > src[idx]")]),
    "mldsa-verify-bound": ("mldsa", "mldsa.blood", [("vec_exceeds(z, L, GAMMA1 - BETA) != 0", "vec_exceeds(z, L, GAMMA1 - BETA + 1) != 0")]),
    "mldsa-low-bits": ("mldsa", "mldsa.blood", [("vec_exceeds(w0, K, GAMMA2 - BETA)", "vec_exceeds(w0, K, GAMMA2 - BETA + 1)")]),
    "mldsa-context": ("mldsa", "mldsa.blood", [("CTX_MAX { fail .Context }", "CTX_MAX + 1000 { fail .Context }")]),
}
bad = 0
for name, (pkg, file, changes) in COPIES.items():
    if only not in name: continue
    src, d = f"{root}/blood/{pkg}", f"{dst}/{name}"
    os.makedirs(f"{d}/src", exist_ok=True); os.makedirs(f"{d}/lib", exist_ok=True)
    for f in os.listdir(src):
        if f.endswith(".blood") and os.path.isfile(f"{src}/{f}"):
            t = open(f"{src}/{f}").read()
            if f == file:
                for a, b in changes:
                    if a not in t: sys.exit(f"{name}: the text to change is gone: {a}")
                    t = t.replace(a, b)
            open(f"{d}/src/{f}", "w").write(t)
    r = subprocess.run(["blood", "build", pkg, "--release", "--emit", "staticlib", "-o", f"{d}/lib/lib{LIB[pkg]}_{pkg}.a"], cwd=f"{d}/src", stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    if r.returncode: bad = 1
    print(name, "built" if r.returncode == 0 else r.stdout[-600:])
sys.exit(bad)
