#!/usr/bin/env python3
"""Two experiments on the declassified copies (see annotate.py).

leave-one-out  each declassify removed alone: the check must refuse, at that place.
leaks          deliberate timing leaks, one at a time: the check must refuse each.

  mutants.py BLOOD PORTS SCRATCH      BLOOD: the fork's compiler; PORTS: vulti-blood/blood
Needs BLOOD_STD_STORE and BLOOD_CACHE_DIR in the environment.
"""
import json, os, re, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__))
blood, ports, scratch = sys.argv[1:4]
src = open(here + "/annotate.py").read()
ns = {}; exec(src[src.index("MARKS = {"):src.index("# sample_in_ball only")], ns)

LEAKS = {
 "mldsa": [
  ("overflow trap on the hint-count sum (sign_mu)", "mldsa.blood", "@overflow(wrap)\n@constant_time\nfn sign_mu", "@constant_time\nfn sign_mu"),
  ("overflow trap on the hint count (hint_poly)", "mldsa.blood", "@overflow(wrap)\n@constant_time\nfn hint_poly", "@constant_time\nfn hint_poly"),
  ("early exit in the norm check", "field.blood", "        acc = acc | ((bound - 1 - t) >> 31)", "        if t >= bound { return -1 }"),
  ("table lookup by a coefficient", "field.blood", "r[i] = fqmul(INV_F, r[i]) }", "r[i] = fqmul(ZETAS[(r[i] & 255).to_u64()], r[i]) }"),
  ("`%` in the reduction", "field.blood", "    a - t * Q\n", "    a % Q\n"),
  ("`/` in Decompose", "field.blood", "    let a1: i32 = (a + 127) >> 7\n", "    let a1: i32 = (a + 127) / 128\n"),
  ("branch on the sign of a coefficient", "field.blood", "fn caddq(a: i32) -> i32 { a + ((a >> 31) & Q) }", "fn caddq(a: i32) -> i32 { if a < 0 { a + Q } else { a } }"),
  ("`&&` over two secret comparisons in MakeHint", "field.blood", "    (over | under | (is_edge & nz)) & 1\n", "    if over == 0 && under == 0 { is_edge & nz & 1 } else { 1 }\n"),
 ],
 "mlkem": [
  ("`/ q` in Compress (KyberSlash)", "poly.blood", "((n * 2580335) >> 33)", "(n / 3329)"),
  ("early exit in the ciphertext compare", "mlkem.blood", "        acc = (acc | (a[i] ^ b[i]).to_u64()).black_box()", "        if a[i] != b[i] { return 1 }"),
  ("branch on implicit rejection", "mlkem.blood", "    std.crypto.ct_copy_if(bad, mut g[0..32], kbar)", "    if bad != 0 { let _ = std.slice.copy_bytes(mut g[0..32], kbar) }"),
  ("overflow trap in polynomial addition", "field.blood", "@overflow(wrap)\n@constant_time\nfn add_to", "@constant_time\nfn add_to"),
  ("branch on the sign of a coefficient", "field.blood", "    (x + ((x >> 31) & Q)).to_u64()", "    if x < 0 { (x + Q).to_u64() } else { x.to_u64() }"),
  ("branch on a decoded message bit", "poly.blood", "if d == 12 { y } else { decompress(y, d) }", "if d == 12 { y } else { if y == 0 { 0 } else { decompress(y, d) } }"),
  ("secret passed to a function outside the check", "field.blood", "@constant_time\nfn to_mont", "fn to_mont"),
 ],
}

def check(d):
    r = subprocess.run([blood, "check", ".", "--all-errors"], cwd=d, capture_output=True, text=True)
    t = r.stdout + r.stderr
    rows = []
    for m in re.finditer(r"rejected (\w+): (.*?) \(([\w.]+)\) at (\S+?):(\d+):\d+.*?\n(?:.*\n){2}\s*\d+ \| *(.*)", t):
        rows.append(m.groups())
    return r.returncode, rows, t

bad = 0
for pkg in ("mldsa", "mlkem"):
    base = f"{scratch}/{pkg}-mut"
    def fresh(*extra): subprocess.run([sys.executable, here + "/annotate.py", pkg, "declassified", f"{ports}/{pkg}", base, *extra], check=True)
    fresh(); rc, rows, t = check(base)
    print(f"{pkg}: baseline rc={rc} refusals={len(rows)}"); bad += rc != 0
    for k, (f, old, _new, _n, why) in enumerate(ns["DECLASS"][pkg]):
        fresh(str(k)); rc, rows, t = check(base)
        ok = rc != 0 and rows and all(r[0] == "secret_flow" for r in rows); bad += not ok
        print(f"{pkg}: without declassify {k} ({why}): {'refused' if ok else 'NOT REFUSED'}")
        for r in rows: print(f"      {r[2]} {r[3]}:{r[4]}  {r[5]}\n        {r[1][:150]}")
        if not rows: print(t[:600])
    for (what, f, old, new) in LEAKS[pkg]:
        fresh(); s = open(f"{base}/{f}").read(); assert s.count(old) == 1, (what, s.count(old))
        open(f"{base}/{f}", "w").write(s.replace(old, new)); rc, rows, t = check(base)
        ok = rc != 0 and any(r[0] == "secret_flow" for r in rows); bad += not ok
        print(f"{pkg}: leak: {what}: {'refused' if ok else 'NOT REFUSED'}")
        for r in rows: print(f"      {r[2]} {r[3]}:{r[4]}  {r[5]}\n        {r[1][:150]}")
        if not ok: print(t[:900])
print("unexpected results:", bad); sys.exit(bad != 0)
