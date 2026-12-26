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
    # A kept half-byte of the key decides a branch, beside those on how many were kept.
    "mldsa-eta-value": ("mldsa", "poly.blood", [("        let z: i32 = kept[k & 511].to_i32()\n", "        let z: i32 = kept[k & 511].to_i32()\n        if z == 8 { std.mem.volatile_zero(mut kept) }\n")], "libvd_mldsa.a"),
    # The stack below signing is not written over, as the compiler drops the call
    # of a wipe that gives nothing: for `residue.sh`, not check.sh.
    "p256-frame-kept": ("p256", "ecdsa.blood", [("    if clear_below() != 0 { fail .BadScalar }\n", "    clear_below()\n"), ("fn clear_below() -> u64 {", "fn clear_below() {"), ("    a[639].black_box()\n", "")], "libvp_p256.a"),
    "p256-ecdh-frame-kept": ("p256", "point.blood", [("    if clear_ecdh() != 0 { fail .BadPoint }\n", "    clear_ecdh()\n"), ("fn clear_ecdh() -> u64 {", "fn clear_ecdh() {"), ("    a[639].black_box()\n", "")], "libvp_p256.a"),
    "frost-frame-kept": ("frost", "frost.blood", [("    if clear_below() != 0 { fail .BadScalar }\n", "    clear_below()\n"), ("fn clear_below() -> u64 {", "fn clear_below() {"), ("    a[1279].black_box()\n", "")], "libvf_frost.a"),
    "frost-table-index": ("frost", "edwards.blood", [("    for j in 0..8 {\n        let m = 0 - std.crypto.ct_is_zero_u64(n ^ (j + 1))\n        yp", "    for _ in 0..1 {\n        let j = (n - 1) & 7\n        let m = none ^ 0xffffffffffffffff\n        yp")], "libvf_frost.a"),
    # Carries and signs that the optimiser made branches of, before they were
    # hidden from it (reports/crypto/frost.md, p256.md, "Speed against Rust").
    "frost-carry": ("frost", "field.blood", [("    let (x, _) = std.u64.borrowing_sub(0, 0, k)\n    x.black_box() & 38", "    let (x, _) = std.u64.carrying_add(0, 0, k)\n    x * 38")], "libvf_frost.a"),
    "p256-inverse-sign": ("p256", "mont.blood", [(f"let {v} = sign_of({w}[4]).black_box()", f"let {v} = sign_of({w}[4])") for v, w in (("s1", "d"), ("flip", "f"), ("s2", "d"))], "libvp_p256.a"),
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
