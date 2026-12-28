# broken.py OUT [WHICH...]: copies of the port with one thing wrong, four at a time; the checks must
# catch each. Needs `read.sh OUT N 600` for N of 1 to 4 and `data.sh OUT 1 30000`, `draw.sh OUT 1 3000`, and near.py's pictures
# in OUT/near-1 with the original's answers, run before.
import os, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
here = os.path.dirname(os.path.abspath(__file__)); src = here + "/../../../blood/pkg_zxing"; out = os.path.abspath(sys.argv[1])
B = [("bits.blood", "if p[i] > hi[i]", "if hi[i] < p[i]", "a comparison the other way about (still right: must NOT be caught)"),
 ("bits.blood", "if b - a <= 24 {", "if b - a < 24 {", "a flat block's contrast"),
 ("bits.blood", "if a.to_u32() < near { v = near }", "v = near", "a flat block beside dark ones"),
 ("bits.blood", "std.num.clamp(y, 2, sh - 3)", "(if y == sh - 1 && sh > 6 { sh - 4 } else { std.num.clamp(y, 2, sh - 3) })", "the lowest blocks' neighbours"),
 ("bits.blood", "if second - first <= 2 {", "if second - first <= 3 {", "peaks close together"),
 ("bits.blood", "if by == 0 { a }", "if by == 1 { a }", "a picture turned over whose width is a multiple of 32"),
 ("gf.blood", "if back + 1 > n {", "if back > n {", "an error before the first value"),
 ("gf.blood", "if f.prime { degree(r) >= checks / 2 }", "if f.prime { degree(r) >= checks / 2 + 1 }", "how many errors a PDF417 may have"),
 ("find.blood", "std.num.min(m.w - 1, ex + reach)", "std.num.min(m.w - 1, ex + reach - 1)", "where the fourth mark is looked for"),
 ("find.blood", "if skip < 3 || harder { skip = 3 }", "if skip < 3 { skip = 3 }", "looking harder"),
 ("find.blood", "for far in [4.0f32, 8.0, 16.0]", "for far in [4.0f32, 8.0]", "the widest search for the fourth mark"),
 ("find.blood", "if modules > 180.0 || modules < 9.0", "if modules > 180.0 || modules < 40.0", "small codes among several"),
 ("find.blood", "    left = left + nudge\n", "", "where a clean code's modules are looked at"),
 ("qr.blood", "5 => i * j % 6 == 0", "5 => i * j % 5 == 0", "one of eight masks"),
 ("qr.blood", "p.mirror = true\n", "p.mirror = false\n", "codes seen in a mirror"),
 ("qr.blood", "if marks && b[i] == 37", "if b[i] == 37 && b.len() > 999", "separators in alphanumeric text"),
 ("qr.blood", "if c < 0x1f00 { 0x8140 }", "if c < 0x1f01 { 0x8140 }", "one kanji of all"),
 ("text.blood", "(v < 0xd800 || v >= 0xe000) { v }", "v < 0x110000 { v }", "half a pair in UTF-8"),
 ("text.blood", "kata_most >= 3 || two_most >= 3", "kata_most >= 3 || two_most >= 4", "guessing Shift_JIS"),
 ("text.blood", "other * 10 >= b.len().to_i64()", "other * 11 >= b.len().to_i64()", "guessing between two sets"),
 ("pdf_text.blood", "mode = kept\n                after = kept", "after = kept", "a shift before a change of set"),
 ("pdf_text.blood", "n % 15 == 0 ||", "n % 14 == 0 ||", "long numbers"),
 ("pdf_text.blood", "if n == 5 && (even || (i < end && at(w, i)? < 900))", "if n == 5", "the last five of bytes"),
 ("pdf.blood", "a.0 != b.0 { a.0.cmp(b.0) }", "a.0 != b.0 { b.0.cmp(a.0) }", "among equal votes, the map's order"),
 ("pdf.blood", "if skipped > 25 { break }", "if skipped > 5 { break }", "a pattern interrupted"),
 ("pdf.blood", "if first { if g is .Some(q)", "if !first { if g is .Some(q)", "corners moved out by missing rows"),
 ("pdf.blood", "        tops[i] = top_of(c[i])\n", "", "a column's topmost sign"),
 ("pdf.blood", "if o.placed() && o.bucket == v.bucket {", "if o.placed() {", "a neighbour of another cluster"),
 ("zxing.blood", "let first = either(r, l)?\n        if first.is_some() { return first }", "let first: Option<str> = .None\n        if first.is_some() { return first }", "a licence not turned"),
 ("zxing.blood", "for t in 0..4 {", "for t in 0..3 {", "the desktop's fourth try"),
 ("zxing.blood", "if stride < w || (h > 1 && stride > y.len())", "if stride < w", "a stride that lies (a trap)"),
 ("zxing.blood", "for o in out { if o == t { t.zeroize(); return } }", "", "the same text twice"),
 ("write.blood", "if t.size < s[8 * i + way].size", "if t.size <= s[8 * i + way].size", "of two ways as short, the first"),
 ("write.blood", "if j >= 14 && seen & 0x7fff == 0x05d0 { p = p - 40 }", "", "a corner's look with white on both sides, counted once"),
 ("write.blood", "if c.c < 256 { c.c } else { 63 }", "if c.c < 255 { c.c } else { 63 }", "the last letter of Latin-1"),
 ("write.blood", "if p < least {\n            least = p", "if p <= least {\n            least = p", "of two masks as good, the first"),
 ("write.blood", "    let all = woven(o.b, v, level)\n    o.b.zeroize()", "    let all = woven(o.b, v, level)", "a code's bytes not wiped"),
 ("find.blood", "std.num.clamp(v.to_i64(), -0x8000_0000, 0x7fff_ffff)", "v.to_i64()", "a grid that runs to infinity (a trap)"),
 ("bits.blood", "{ l.px.zeroize() }", "{ }", "the brightness not wiped"),
 ("seam.blood", "s.zeroize(); n } else { NONE }", "n } else { NONE }", "the text given back not wiped")]
def one(k):
    f, old, new, what = B[k]; d = f"{out}/broken-{k}"; shutil.rmtree(d, ignore_errors=True); shutil.copytree(src, d, ignore=shutil.ignore_patterns(".blood", "*_tests.blood")); t = open(f"{d}/{f}").read()
    if t.count(old) != 1: return k, what, f"NOT MADE: {t.count(old)} places"
    open(f"{d}/{f}", "w").write(t.replace(old, new)); lib = f"{d}/lib.so"
    r = subprocess.run(["blood", "build", ".", "--emit", "cdylib", "--release", "-o", lib], cwd=d, capture_output=True, text=True)
    if r.returncode: return k, what, "NOT BUILT " + (r.stdout + r.stderr)[-300:]
    by = []; env = {**os.environ, "PYTHONPATH": here, "PYTHONDONTWRITEBYTECODE": "1"}; P = lambda s, *a: [sys.executable, f"{here}/{s}", *a]
    for name, c in (("codes drawn", P("draw.py", "check", lib, out + "/draw-1", out + "/draw-1.answers")), ("data", P("data.py", "check", lib, out + "/data-1", out + "/data-1.answers")), ("pictures", P("read.py", lib, out + "/pictures-1")), *[("pictures", P("read.py", lib, f"{out}/{n}")) for n in ("near-1", "pictures-2", "pictures-3", "pictures-4")], ("hostile sizes", P("hostile.py", lib, "1", "1500")), ("memory", P("left.py", lib, out + "/pictures-1", "0", "60"))):
        if subprocess.run(c, env=env, capture_output=True).returncode: by.append(name); break
    shutil.rmtree(d); return k, what, "caught by the " + by[0] if by else "not caught"
which = [int(v) - 1 for v in sys.argv[2:]] or range(len(B))
with ThreadPoolExecutor(4) as e:
    R = []
    for r in e.map(one, which): R.append(r); print(f"{r[0] + 1:2} {r[1]}: {r[2]}", flush=True)
ok = sum(("not caught" == r) == ("must NOT" in w) and not r.startswith("NOT ") for _, w, r in R); print(f"{ok} of {len(R)} as they should be"); sys.exit(ok != len(R))
