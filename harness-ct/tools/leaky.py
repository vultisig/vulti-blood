#!/usr/bin/env python3
"""Copies of the ports with one leak put in, built outside the repository, to
show that the check sees one.
    python3 -I harness-ct/tools/leaky.py <repo root> <output dir>"""
import os, re, subprocess, sys
root, dst = map(os.path.abspath, sys.argv[1:3])
LT = ("@inline(never)\npub fn lt(", "pub fn lt("), ("sub_limbs(a, b, mut r).black_box()", "sub_limbs(a, b, mut r)")
COPIES = {
    # The state before the fix of p256.md, "The finding that matters most".
    "p256-lt": ("p256", "mont.blood", LT, "libvp_p256.a"),
    "p384-lt": ("p384", "mont.blood", LT, "libvq_p384.a"),
    "mlkem-early-exit": ("mlkem", "mlkem.blood", [("        acc = (acc | (std.bytes.load_u64_le(a, 8 * i) ^ std.bytes.load_u64_le(b, 8 * i))).black_box()", "        if std.bytes.load_u64_le(a, 8 * i) != std.bytes.load_u64_le(b, 8 * i) { return 1 }")], "libvb_mlkem.a"),
    "mldsa-norm-early-exit": ("mldsa", "field.blood", [("        acc = acc | ((bound - 1 - t) >> 31)", "        if t >= bound { return -1 }")], "libvd_mldsa.a"),
    "frost-table-index": ("frost", "edwards.blood", [("        acc = add(acc, pick)", "        acc = add(acc, table[w])")], "libvf_frost.a"),
}
for name, (pkg, file, changes, lib) in COPIES.items():
    src, d = f"{root}/blood/{pkg}", f"{dst}/{name}"
    os.makedirs(f"{d}/src", exist_ok=True); os.makedirs(f"{d}/lib", exist_ok=True)
    for f in os.listdir(src):
        if f.endswith(".blood") and os.path.isfile(f"{src}/{f}"):
            t = open(f"{src}/{f}").read()
            if f == file:
                for a, b in changes:
                    assert t.count(a) == 1, (name, a, t.count(a))
                    t = t.replace(a, b)
            open(f"{d}/src/{f}", "w").write(t)
    r = subprocess.run(["blood", "build", pkg, "--release", "--emit", "staticlib", "-o", f"{d}/lib/{lib}"], cwd=f"{d}/src", stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    print(name, "built" if r.returncode == 0 else r.stdout[-600:])
