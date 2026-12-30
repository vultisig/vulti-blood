#!/usr/bin/env python3
"""Deliberately broken copies of the primitive ports, built outside the
repository: each must be caught by the port's own harness. The changes are
those described in reports/crypto/<port>.md, kept in step with the source.
    python3 -I harness/ct/tools/broken.py <repo root> <output dir> [name part]
Library of each: <output dir>/<name>/lib (for V?_BLOOD_LIB_DIR).
BROKEN_TARGET=aarch64-unknown-linux-gnu builds them for that target."""
import os, subprocess, sys
root, dst = map(os.path.abspath, sys.argv[1:3])
only = sys.argv[3] if len(sys.argv) > 3 else ""
LIB = {"p256": "vp", "p384": "vq", "mlkem": "vb", "mldsa": "vd", "frost": "vf", "keys": "vk", "xchacha": "vx"}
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
    # The frame that signing runs in forgets, or changes, what went wrong inside.
    "p256-frame-error": ("p256", "ecdsa.blood", [("    let .Some(e) = bad else { return }\n    fail e\n", "    let _ = bad\n")]),
    "p256-ecdh-frame-error": ("p256", "point.blood", [("    let .Some(e) = bad else { return }\n    fail e\n", "    let _ = bad\n")]),
    "frost-frame-error": ("frost", "frost.blood", [("    if bad is .Some(e) { fail e }\n", "    let _ = bad\n")]),
    "mlkem-rounding": ("mlkem", "poly.blood", [("(x << d) + 1664", "(x << d) + 1665")]),
    "mlkem-short-copy": ("mlkem", "mlkem.blood", [("ct_copy_if(bad, mut g[0..32], kbar)", "ct_copy_if(bad, mut g[0..31], kbar[0..31])")]),
    "mldsa-decompose": ("mldsa", "field.blood", [("a1 * 1025", "a1 * 1024")]),
    "mldsa-hint-repeat": ("mldsa", "poly.blood", [("src[idx - 1] >= src[idx]", "src[idx - 1] > src[idx]")]),
    "mldsa-verify-bound": ("mldsa", "mldsa.blood", [("vec_exceeds(z, L, GAMMA1 - BETA) != 0", "vec_exceeds(z, L, GAMMA1 - BETA + 1) != 0")]),
    "mldsa-low-bits": ("mldsa", "mldsa.blood", [("vec_exceeds(w0, K, GAMMA2 - BETA)", "vec_exceeds(w0, K, GAMMA2 - BETA + 1)")]),
    "mldsa-context": ("mldsa", "mldsa.blood", [("CTX_MAX { fail .Context }", "CTX_MAX + 1000 { fail .Context }")]),
    "frost-field-carry": ("frost", "field.blood", [("let (r2, c2) = mac(l2, h2, 38, c1)", "let (r2, c2) = mac(l2, h2, 38, 0)")]),
    "frost-second-carry": ("frost", "field.blood", [("Fe { w0: b0 + back(k3), w1: b1", "Fe { w0: b0, w1: b1")]),
    "frost-table": ("frost", "edwards.blood", [("    [0xbf7bbb8a42a975fc, ", "    [0x0000000000000001, ")]),
    "frost-scalar-l": ("frost", "scalar.blood", [("(sub_words(x, l(), mut d), Sc { w: x })", "(sub_words(x, [L0 + 1, L1, L2, L3], mut d), Sc { w: x })")]),
    "frost-sign-of-zero": ("frost", "edwards.blood", [("    let x = frost.field.select(sign, frost.field.neg(r), r)\n", "    if sign != 0 && frost.field.is_zero_mask(r) != 0 { return .None }\n    let x = frost.field.select(sign, frost.field.neg(r), r)\n")]),
    "frost-own-commitment": ("frost", "frost.blood", [("if !std.crypto.ct_eq(s.signers[at].commitment, own) { fail .IncorrectCommitment }", "let _ = own")]),
    "frost-verify-range": ("frost", "ed25519.blood", [("    if ok == 0 { return false }\n", "    let _ = ok\n")]),
    "frost-last-cheater": ("frost", "frost.blood", [("for i in 0..s.signers.len() {\n            let id = s.signers[i].id", "for i0 in 0..s.signers.len() {\n            let i = s.signers.len() - 1 - i0\n            let id = s.signers[i].id")]),
    "keys-hex-g": ("keys", "keys.blood", [("ONES * 25", "ONES * 24")]),
    "keys-hex-pair": ("keys", "keys.blood", [("(v << 4) | (v >> 8)", "v | (v >> 4)")]),
    "keys-hex-out": ("keys", "keys.blood", [("(v + ONES * 118)", "(v + ONES * 117)")]),
    "keys-no-label": ("keys", "keys.blood", [("hkdf_sha256_expand_into(prk, info, mut okm)", "hkdf_sha256_expand_into(prk, none, mut okm)")]),
    "keys-one-more-round": ("keys", "pbkdf2.blood", [("pbkdf2_hmac_sha256_into(passphrase, salt, iterations, mut key)", "pbkdf2_hmac_sha256_into(passphrase, salt, iterations + 1, mut key)")]),
    "keys-short-nonce": ("keys", "keys.blood", [("    fill(mut nonce)?", "    fill(mut nonce[0..23])?")]),
    "xchacha-nine-rounds": ("xchacha", "xchacha.blood", [("for _ in 0..10 {", "for _ in 0..9 {")]),
    "xchacha-wrong-turn": ("xchacha", "xchacha.blood", [("turned(c1, 2)", "turned(c1, 1)")]),
    "xchacha-nonce-place": ("xchacha", "xchacha.blood", [("copy_bytes(mut nonce12[4..12], nonce[16..24])", "copy_bytes(mut nonce12[0..8], nonce[16..24])")]),
    "xchacha-empty-tag": ("xchacha", "xchacha.blood", [("            std.mem.volatile_zero(mut out)\n            fail .Decrypt", "            std.mem.volatile_zero(mut out)\n            if n == 0 { return 0 }\n            fail .Decrypt")]),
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
    out = f"{d}/lib/lib{LIB[pkg]}_{pkg}.a"
    if pkg == "keys":  # the test mode of harness/keys/build-blood.sh
        out = f"{d}/lib/libvk_keys_test.a"
        os.replace(f"{d}/src/stream_tests.blood", f"{d}/src/stream.blood")
        for f in ["testseam.blood", "package.blood"]:
            open(f"{d}/src/{f}", "w").write(open(f"{root}/harness/keys/testmode/{f}").read())
        os.remove(f"{d}/src/keys_tests.blood")
    r = subprocess.run(["blood", "build", pkg, "--release", "--emit", "staticlib", "-o", out] + (["--target", os.environ["BROKEN_TARGET"]] if os.environ.get("BROKEN_TARGET") else []), cwd=f"{d}/src", stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    if r.returncode: bad = 1
    print(name, "built" if r.returncode == 0 else r.stdout[-600:])
sys.exit(bad)
