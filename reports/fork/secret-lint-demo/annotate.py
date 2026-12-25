#!/usr/bin/env python3
"""Copy blood/mldsa or blood/mlkem to a scratch folder and mark its secret-handling functions
@constant_time. The originals are never written.

  annotate.py mldsa|mlkem raw|declassified SRC DST

raw           every parameter that is not a public size, counter or published value is secret,
              and nothing is declassified: shows every place the check objects to.
declassified  the same marks, plus std.crypto.declassify* at each place listed in DECLASS.
"""
import re, shutil, sys
pkg, mode, src, dst = sys.argv[1:]

# function -> parameters that are public (sizes, counters, published values)
MARKS = {
 "mldsa": {
  "mont_reduce": [], "reduce32": [], "caddq": [], "freeze": [], "fqmul": [], "ntt": [], "inv_ntt": [],
  "mul_acc": [], "mul_to": [], "mul_by": [], "add_to": [], "sub_from": [], "reduce": [], "caddq_all": [],
  "power2round": [], "decompose": [], "make_hint": [], "norm_exceeds": ["bound"],
  "Poly.wipe": [], "Poly.copy_from": [], "PolyVec.wipe": [],
  "sample_eta": ["nonce"], "sample_mask": ["nonce"], "sample_in_ball": [],
  "pack": ["d", "base", "sign"], "unpack": ["d", "base", "sign"], "pack_hint": [],
  "keygen_internal": [], "split_t": [], "message_rep": ["prefixed", "ctx", "msg", "tr"],
  "sign": ["msg", "ctx"], "sign_internal": ["mprime"], "sign_mu": [],
  "vec_exceeds": ["n", "bound"], "split_w": [], "hint_poly": [],
 },
 "mlkem": {
  "mont_reduce": [], "barrett_reduce": [], "fqmul": [], "canon": [], "ntt": [], "inv_ntt": [],
  "basemul_acc": [], "reduce": [], "to_mont": [], "add_to": [], "sub_from": [],
  "Poly.wipe": [], "PolyVec.wipe": [], "cbd": ["eta"], "noise": ["nonce", "eta"],
  "compress": ["d"], "decompress": ["d"], "encode_poly": ["d"], "decode_poly": ["d"],
  "kpke_keygen": [], "kpke_encrypt": ["ek"], "kpke_decrypt": ["c"],
  "differ": [], "keygen_internal": [], "encaps": ["ek"], "decaps_internal": ["ct"], "decaps": ["ct"],
  "check_dk": [],
 },
}

# (file, old, new): each old must occur `n` times. The reason is the review note.
DECLASS = {
 "mldsa": [
  ("mldsa.blood", "expand_a(mut a, seeds[0..32])", "expand_a(mut a, std.crypto.declassify_slice(seeds[0..32]))", 1, "rho is published in the public key"),
  ("mldsa.blood", "expand_a(mut a, sk[0..32])", "expand_a(mut a, std.crypto.declassify_slice(sk[0..32]))", 1, "rho is published in the public key"),
  ("mldsa.blood", "message_rep(mut mu, sk[64..128],", "message_rep(mut mu, std.crypto.declassify_slice(sk[64..128]),", 2, "tr is the hash of the public key"),
  ("mldsa.blood", "if bad == 0 {", "if std.crypto.declassify(bad == 0) {", 1, "accept or retry, FIPS 204 3.6.3"),
  ("mldsa.blood", "if ((far | many) & 1) == 0 {", "if std.crypto.declassify(((far | many) & 1) == 0) {", 1, "accept or retry, FIPS 204 3.6.3"),
  ("mldsa.blood", "sample_in_ball(mut c, ctilde[0..CTILDE_LEN])", "sample_in_ball(mut c, std.crypto.declassify_slice(ctilde[0..CTILDE_LEN]))", 1, "challenge hash, Dilithium 5.5"),
  ("poly.blood", "if h.p[i].c[j] != 0 {", "if std.crypto.declassify(h.p[i].c[j] != 0) {", 1, "the hint of an accepted signature is published"),
  ("poly.blood", "if z0 < 15 {", "if std.crypto.declassify(z0 < 15) {", 1, "keep or reject a half-byte"),
  ("poly.blood", "if z1 < 15 && n < 256 {", "if std.crypto.declassify(z1 < 15) && n < 256 {", 1, "keep or reject a half-byte"),
  ("poly.blood", "if z0 < 9 {", "if std.crypto.declassify(z0 < 9) {", 1, "keep or reject a half-byte"),
  ("poly.blood", "if z1 < 9 && n < 256 {", "if std.crypto.declassify(z1 < 9) && n < 256 {", 1, "keep or reject a half-byte"),
 ],
 "mlkem": [
  ("kpke.blood", "gen_matrix(mut a, g[0..32], false)", "gen_matrix(mut a, std.crypto.declassify_slice(g[0..32]), false)", 1, "rho is published in the public key"),
  ("mlkem.blood", "kpke_encrypt(dk[ek_at..h_at],", "kpke_encrypt(std.crypto.declassify_slice(dk[ek_at..h_at]),", 1, "the public key kept inside dk"),
  ("mlkem.blood", "dk[(DK_PKE_LEN + EK_LEN)..(DK_PKE_LEN + EK_LEN + 32)]) == 0\n}", "dk[(DK_PKE_LEN + EK_LEN)..(DK_PKE_LEN + EK_LEN + 32)]) == 0\n}", 1, "(result handled at the caller)"),
  ("mlkem.blood", "if !check_dk(dk) { fail .DecapsKey }", "if !std.crypto.declassify(check_dk(dk)) { fail .DecapsKey }", 1, "whether the stored hash of the public key matches"),
 ],
}
# sample_in_ball only ever gets a declassified challenge once the call sites say so.
PUBLIC_WHEN_DECLASSIFIED = {"mldsa": {"sample_in_ball": ["seed"]}, "mlkem": {}}

shutil.rmtree(dst, ignore_errors=True); shutil.copytree(src, dst, ignore=shutil.ignore_patterns(".blood", "target"))
marks = dict(MARKS[pkg])
if mode == "declassified": marks.update(PUBLIC_WHEN_DECLASSIFIED[pkg])
left = set(marks)
import glob, os
for f in glob.glob(dst + "/*.blood"):
    b = os.path.basename(f)
    if b.endswith("_tests.blood") or b in ("package.blood", "seam.blood"): continue
    s = open(f).read()
    if mode == "declassified":
        for (g, old, new, n, _why) in DECLASS[pkg]:
            if g == b:
                assert s.count(old) == n, (b, old, s.count(old))
                s = s.replace(old, new)
    def mark(m):
        name = m.group(2)
        if name not in marks: return m.group(0)
        left.discard(name)
        p = marks[name]
        return ("@constant_time" + (f"(public: [{', '.join(p)}])" if p else "") + "\n") + m.group(0)
    s = re.sub(r"^(pub )?fn ([A-Za-z_][\w.]*)", mark, s, flags=re.M)
    open(f, "w").write(s)
assert not left, left
