#!/usr/bin/env python3
"""Proof that tools/taint.py can see a leak: builds copies of blood/seal that
give the right answers but not in constant time, shows that
Blood's own tests still pass, and lists what memcheck says of `seal` and
`open_secret` in each beside the unbroken package.

    CARGO_TARGET_DIR=<dir> python3 harness/seal/tools/leaky.py <scratch dir>"""
import os, re, shutil, subprocess, sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(HERE))
POINT, MONT = "p256_point.blood", "p256_mont.blood"
PICK = """        for j in 0..8 {
            let m = mask_of(std.crypto.ct_is_zero_u64((j + 1) ^ size))
            for i in 0..N {
                pick.x[i] = pick.x[i] | (table[j].x[i] & m)
                pick.y[i] = pick.y[i] | (table[j].y[i] & m)
                pick.z[i] = pick.z[i] | (table[j].z[i] & m)
            }
        }"""
COPIES = [
    ("intact", "nothing (control)", []),
    ("index", "mul reads its table at the scalar's digit",
     [(POINT, PICK, "        let t = table[(size + 7) & 7]\n        pick = psel(mask_of(std.crypto.ct_is_zero_u64(size) ^ 1), t, pick)")]),
    ("skip", "mul leaves out the addition when the digit is zero",
     [(POINT, "        acc = add(acc, pick)\n        wipe_point(mut pick)", "        if size != 0 { acc = add(acc, pick) }\n        wipe_point(mut pick)")]),
    ("reduce", "the last subtraction of the arithmetic is a branch",
     [(MONT, "csel(mask_of(hi | (bw ^ 1)), r, t)", "if (hi | (bw ^ 1)).black_box() == 1 { return r }\n    t")]),
    ("lt_inlined", "lt as it was before blood/p256's fix: inlined, not opaque",
     [(MONT, "@inline(never)\npub fn lt(", "@inline(always)\npub fn lt("), (MONT, "sub_limbs(a, b, mut r).black_box()", "sub_limbs(a, b, mut r)")]),
]
work = os.path.abspath(sys.argv[1])
target = os.path.abspath(os.environ["CARGO_TARGET_DIR"])
env = dict(os.environ, PATH=os.environ["PATH"] + ":" + os.path.expanduser("~/.blood/bin"), BLOOD_TOOLCHAIN_AUTO="0", BLOOD_OFFLINE="1")

def run(cmd, cwd, **more):
    return subprocess.run(cmd, cwd=cwd, env=dict(env, **more), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)

wrong = 0
for name, what, edits in COPIES:
    d = os.path.join(work, "leaky_" + name)
    pkg, lib = os.path.join(d, "seal"), os.path.join(d, "lib")
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(os.path.join(ROOT, "blood/seal"), pkg, ignore=shutil.ignore_patterns(".blood"))
    for f, old, new in edits:
        p = os.path.join(pkg, f)
        t = open(p).read()
        assert t.count(old) == 1, f"{name}: {f} has {t.count(old)} of the text to change"
        open(p, "w").write(t.replace(old, new))
    b = run([os.path.join(HERE, "build-blood.sh")], ROOT, VS_PKG=pkg, VS_OUT=lib)
    own = run(["blood", "test"], pkg).stdout
    c = run(["cargo", "build", "--offline", "--release", "--bin", "secrets"], HERE, VS_BLOOD_LIB_DIR=lib)
    if b.returncode or c.returncode:
        print(f"{name}: does not build\n{b.stdout[-800:]}{c.stdout[-800:]}")
        wrong += 1
        continue
    r = run([sys.executable, os.path.join(HERE, "tools/taint.py"), os.path.join(target, "release/secrets"), "blood", "seal", "open_secret"], HERE)
    refused = len(re.findall("REFUSED|NO RESULT", r.stdout))
    places = re.findall(r"^  blood: (.*?)  \[", r.stdout, re.M)
    print(f"{name}: {what}\n    Blood's own tests: {(re.findall(r'passed=[0-9]+ failed=[0-9]+', own) or ['no result'])[-1]}; runs refused: {refused}; places: {len(places)}")
    for p in places:
        print("      " + p, flush=True)
sys.exit(bool(wrong))
