# broken.py APP OUT [WHICH...]: copies of the port with one thing wrong, four at a
# time; the checks must catch each. Needs the photos of `lines.sh APP OUT 1 24`.
import glob, os, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
here = os.path.dirname(os.path.abspath(__file__)); src = here + "/../../../blood/pkg_ocr"; app, out = sys.argv[1], sys.argv[2]
B = [("gemm.blood", "e0 = std.simd.f32x8.fma(w, x, e0)", "e0 = std.simd.f32x8.fma(w, y, e0)", "the product takes a wrong lane"),
 ("gemm.blood", "if left >= 6 { 6 } else if left >= 4 { 4 }", "if left >= 6 { 6 } else if left >= 5 { 4 }", "rows left over grouped otherwise (still right: must NOT be caught)"),
 ("gemm.blood", "let first = from == 0", "let first = true", "later depths overwrite the first"),
 ("wino.blood", "1.0 / 24.0, 1.0 / 12.0, 1.0 / 6.0, 1.0 / 24.0", "1.0 / 24.0, 1.0 / 12.0, 1.0 / 6.0, 1.0 / 23.0", "one of Winograd's weights"),
 ("wino.blood", "o[48 + i] = 2.0 * (d - b) - c + e", "o[48 + i] = 2.0 * (d - b) + c + e", "one of Winograd's points"),
 ("wino.blood", "da + 8.0 * db + f[i]", "da + 8.0 * db", "the last row of a tile"),
 ("conv.blood", "row[(at % l.sw) * one + at / l.sw] = from[i]", "row[(at % l.sw) * one + at / l.sw] = from[i / 2]", "depthwise stepping two"),
 ("conv.blood", "row - l.top >= l.h {", "row - l.top + 1 >= l.h {", "the lowest row under a kernel"),
 ("conv.blood", "bias[r0 + r]", "bias[r]", "a thread's channels take the first ones' bias"),
 ("conv.blood", "const NOTHING: f32 = 1e-30", "const NOTHING: f32 = 1e-3", "too many weights counted as zero"),
 ("steps.blood", "2.48287947061529e-01", "2.48387947061529e-01", "the logistic curve"),
 ("steps.blood", "let v = o[i] + 3.0;", "let v = o[i] + 3.01;", "the bent line after a convolution"),
 ("steps.blood", "std.f32.sqrt(spread[i] + epsilon)", "std.f32.sqrt(spread[i])", "the small number in the normalising step (1e-5)"),
 ("steps.blood", "if n == 1 { 1 } else { n / 2 }", "n / 2", "words under five pixels wide"),
 ("merge.blood", "m.steps[c].after = if m.steps[i].op == .HardSwish { .HardSwish } else { .SwishSix }", "m.steps[c].after = .Relu", "what is merged into a convolution"),
 ("model.blood", "if later.len() == before { fail ocr.file.Bad.File }", "if later.len() == before { return }", "steps that never find their inputs"),
 ("conv.blood", "l.oh == l.h && l.ow == l.w", "l.top == 0 && l.left == 0", "an edge on the far side only (a trap)"),
 ("ocr.blood", "!(p[seed] > 0.3)", "!(p[seed] >= 0.3)", "the threshold itself counts as text"),
 ("ocr.blood", "if n < 10 ||", "if n < 11 ||", "a region of just ten pixels"),
 ("ocr.blood", "(y2 - y1 + 1).to_f32() * 0.6", "(y2 - y1).to_f32() * 0.6", "how far a box grows"),
 ("ocr.blood", "        before = best\n", "        if best != 0 { before = best }\n", "a letter twice with a blank between"),
 ("ocr.blood", "if n > 0 && std.f32.abs(lines[n - 1].0 - m) < ", "if n > 0 && std.f32.abs(lines[n - 1].0 - m) <= ", "a word just at the line's limit"),
 ("ocr.blood", "[0.485, 0.456, 0.406]", "[0.456, 0.485, 0.406]", "two colours' means"),
 ("ocr.blood", "sure <= 0.5", "sure <= 0.97", "words read with little doubt left out"),
 ("image.blood", "- mean[c]) / spread[c] }", "- mean[c]) * spread[c] }", "the spread"),
 ("ocr.blood", "    photo.wipe()", "", ""), ("ocr.blood", "    part.wipe()\n", "", "a word's part of the photo not wiped"),
 ("ocr.blood", "for v in mut words { v.text.zeroize() }", "", "the words read not wiped"),
 ("ocr.blood", "std.mem.replace(mut found[t][at[t]].1, \"\")||let words: Vec<Word> = Vec.with_capacity(cuts.len())", "found[t][at[t]].1.clone()||let words: Vec<Word> = []", "a short word cloned, which moving leaves behind")]
B = [b for b in B if b[3]]
A = lambda s, *a: [sys.executable, f"{here}/{s}", app, *a]
def one(k):
    f, old, new, what = B[k]; d = f"{out}/broken-{k}"; shutil.rmtree(d, ignore_errors=True); shutil.copytree(src, d, ignore=shutil.ignore_patterns(".blood", "*_tests.blood")); t = open(f"{d}/{f}").read()
    for a, b in zip(old.split("||"), new.split("||")) if "Vec.with" in old else [(old, new)]:
        if t.count(a) != 1: return k, what, f"NOT MADE: {t.count(a)} places"
        t = t.replace(a, b)
    open(f"{d}/{f}", "w").write(t); lib = f"{d}/lib.so"
    r = subprocess.run(["blood", "build", ".", "--emit", "cdylib", "--release", "-o", lib], cwd=d, capture_output=True, text=True)
    if r.returncode: return k, what, "NOT BUILT " + (r.stdout + r.stderr)[-300:]
    env = {**os.environ, "ORT_DISABLE_TELEMETRY": "1", "BLOOD_THREADS": "3"}; os.makedirs(d + "/o", exist_ok=True)
    if not os.path.exists(d + "/o/paddle.jar"): os.symlink(out + "/paddle.jar", d + "/o/paddle.jar")
    by = []
    for name, c in (("numbers", A("networks.py", lib, "1", "12")), ("parts", A("parts.py", d + "/o", "1", "2500", lib)), ("photos", A("lines.py", lib, out + "/photos-1")), ("damage", A("damaged.py", lib, "1", "1500")), *[("memory", A("left.py", lib, f"{out}/photos-1/{f}.raw")) for f in ("0001", "0001", "0005", "0011", "0001")]):
        if subprocess.run(c, env=env, capture_output=True).returncode: by.append(name); break
    shutil.rmtree(d); return k, what, "caught by the " + by[0] if by else "not caught"
out = os.path.abspath(out); which = [int(v) - 1 for v in sys.argv[3:]] or range(len(B))
with ThreadPoolExecutor(4) as e: R = list(e.map(one, which))
for k, what, r in R: print(f"{k + 1:2} {what}: {r}")
ok = sum(("not caught" == r) == ("must NOT" in w) and not r.startswith("NOT ") for _, w, r in R); print(f"{ok} of {len(R)} as they should be"); sys.exit(ok != len(R))
