#!/usr/bin/env python3
"""Proof that the harness can fail: copies blood/p384 out of the repo, makes
one change, builds it, and runs Blood's own tests, 2% of every differential
and the published vectors on it.

    python3 -I harness/p384/tools/broken.py <scratch folder> [<k>/<n>] [names...]   the copies whose number is k mod n

`intact` must pass; every other must be caught. Exit 1 if not."""
import os, re, shutil, subprocess, sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(HERE))
M, P, E, Q = "mont.blood", "point.blood", "ecdsa.blood", "scalar.blood"
BROKEN = [
    ("intact", "nothing (control)", []),
    ("carried_bit", "the carried bit forgotten in the final reduction", [(M, "csel(mask_of(hi | (bw ^ 1)), r, t)", "csel(mask_of(bw ^ 1), r, t)")]),
    ("off_curve", "an uncompressed point not checked to be on the curve", [(P, "        if eq(fsqr(y), curve_rhs(x)) == 0 { fail .BadPoint }\n", "")]),
    ("one_seeding", "RFC 6979's second seeding step left out", [(E, "    drbg_step(mut kk, mut v, 1, d, h1)\n", "")]),
    ("sig_range", "r and s not checked to be below n", [(E, "    if lt(r, FQ.m) == 0 || lt(s, FQ.m) == 0 { fail .BadSignature }\n", "")]),
    ("eq_no_y", "point_eq without y", [(Q, "(x & y).black_box()", "x.black_box()")]),
    ("reduce_not", "the reduction of 48 bytes does not subtract", [(M, "{ reduce_once(a, 0, md) }", "{ a }")]),
    ("sub_swapped", "Scalar.sub the wrong way round", [(Q, "msub(a.m, b.m, FQ)", "msub(b.m, a.m, FQ)")]),
    # The faster multiplication ("Speed against Rust").
    ("fold_carry", "the carry between the steps of the reduction dropped", [(M, "std.u64.carrying_add(t[i + 6], q, cc)", "std.u64.carrying_add(t[i + 6], q, false)")]),
    ("fold_borrow", "a borrow inside a step of the reduction forgotten", [(M, "std.u64.borrowing_sub(t[i + 2], x2, d1)", "std.u64.borrowing_sub(t[i + 2], x2, false)")]),
    ("p_borrow", "the borrow of the lowest limb forgotten in the step for p", [(M, "std.u64.borrowing_sub(ql, qh, b0)", "std.u64.borrowing_sub(ql, qh, false)")]),
    ("n_top", "the top limb of q (2^384 - n) without its carry", [(M, "std.u64.carrying_add(w2.hi, 0, c2)", "std.u64.carrying_add(w2.hi, 0, false)")]),
    ("sqr_double", "the bit doubled out of one limb of a square lost", [(M, "std.u64.carrying_add((s31 << 1) | (s19 >> 63)", "std.u64.carrying_add(s31 << 1")]),
    ("mul_carry", "the top carry of the first row of a product dropped", [(M, "std.u64.carrying_add(w05.hi, 0, c05)", "std.u64.carrying_add(w05.hi, 0, false)")]),
    # The inversion by division steps.
    ("too_few_steps", "thirteen rounds of division steps for fifteen", [(M, "const ROUNDS: u64 = 15", "const ROUNDS: u64 = 13")]),
    ("sign_of_f", "the inverse not negated when f ends at -1", [(M, "csel(mask_of((f[6] >> 63).black_box()), mneg(d, md), d)", "d")]),
    ("swap", "a division step that forgets to take f from g", [(M, "        f = f + (g & c)\n", "")]),
    ("matrix_sign", "a negative factor of the matrix taken as positive for d and e", [(M, "row((u ^ su) - su, csel(su, nd, d))", "row((u ^ su) - su, d)")]),
    # The chain for square roots.
    ("root_chain", "one squaring too few in the square root", [(P, "fsqr_n(x255, 33)", "fsqr_n(x255, 32)")]),
    # The table of multiples of G.
    ("base_sign", "a negative digit of k G taken as positive", [(P, "    y = csel(mask_of(negative), mneg(y, FP), y)\n", "")]),
    ("base_zero", "the sum kept for a digit of zero", [(P, "psel(mask_of(std.crypto.ct_is_zero_u64(size)), p, add_affine(p, x, y))", "add_affine(p, x, y)")]),
    ("base_top", "the last carry of k G dropped", [(P, "    size[96] = carry\n", "")]),
    ("base_table", "one bit wrong in the table of multiples of G", [("params.blood", "/// BASE[i][j]", None)]),
]
work = os.path.abspath(sys.argv[1])
rest = sys.argv[2:]
k, n = map(int, rest.pop(0).split("/")) if rest and "/" in rest[0] else (0, 1)
env = dict(os.environ, PATH=os.environ["PATH"] + ":" + os.path.expanduser("~/.blood/bin"), BLOOD_TOOLCHAIN_AUTO="0", BLOOD_OFFLINE="1",
           CARGO_TARGET_DIR=f"{ROOT}/target/m-p384-broken{k}", CARGO_PROFILE_RELEASE_LTO="off", VQ_PERCENT="2")

def run(cmd, cwd, **more):
    return subprocess.run(cmd, cwd=cwd, env=dict(env, **more), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)

wrong = 0
for j, (name, what, edits) in enumerate(BROKEN):
    if j % n != k or (rest and name not in rest):
        continue
    d = os.path.join(work, "p384_" + name)
    pkg, lib = os.path.join(d, "p384"), os.path.join(d, "lib")
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(os.path.join(ROOT, "blood/p384"), pkg, ignore=shutil.ignore_patterns(".blood"))
    for f, old, new in edits:
        path = os.path.join(pkg, f)
        text = open(path).read()
        if new is None:  # the last bit of the last limb of BASE[1][0], 2^16 G
            at = text.index("],\n        [0x", text.index("    ],\n    [", text.index("pub const BASE"))) - 1
            old, new = text[at - 40:at + 40], text[at - 40:at] + "%x" % (int(text[at], 16) ^ 1) + text[at + 1:at + 40]
        assert text.count(old) == 1, f"{name}: {f} has {text.count(old)} of the text to break"
        open(path, "w").write(text.replace(old, new))
    b = run([os.path.join(HERE, "build-blood.sh")], ROOT, VQ_SRC=pkg, VQ_OUT=lib)
    if b.returncode:
        print(f"{name}: does not build:\n{b.stdout[-1500:]}")
        wrong += 1
        continue
    own = (re.findall(r"passed=\d+ failed=\d+", run(["blood", "test"], pkg).stdout) or ["no result"])[-1]
    r = run(["cargo", "test", "--offline", "--release", "--no-fail-fast", "--", "--test-threads", "2"], HERE, VQ_BLOOD_LIB_DIR=lib)
    res = re.findall(r"^test result: \S+ (\d+) passed; (\d+) failed", r.stdout, re.M)
    if len(res) < 2:
        print(f"{name}: no result:\n{r.stdout[-1500:]}")
        wrong += 1
        continue
    fails = sorted(set(re.findall(r"^test (\S+) \.\.\. FAILED", r.stdout, re.M)))
    ok, bad = (sum(int(x[i]) for x in res) for i in (0, 1))
    caught = bad > 0
    wrong += caught == (name == "intact")
    print(f"{name}: {what}\n    {'CAUGHT' if caught else 'passes'}; differential and vectors: {bad} of {ok + bad} fail: {', '.join(fails) or 'none'}\n    Blood's own tests: {own}", flush=True)
sys.exit(bool(wrong))
