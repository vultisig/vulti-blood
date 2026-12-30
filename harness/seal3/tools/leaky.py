#!/usr/bin/env python3
"""Proof that tools/taint.py can see a leak: builds copies of blood/seal3 that
give the right answers but not in constant time, shows that
Blood's own tests still pass, and lists what memcheck says of `seal` and
`open` in each beside the unbroken package.

    CARGO_TARGET_DIR=<dir> python3 harness/seal3/tools/leaky.py <scratch dir>"""
import os, re, shutil, subprocess, sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(HERE))
POINT, KEM = "shares_p384_point.blood", "mlkem_mlkem.blood"
PICK = """                let m = mask_of(std.crypto.ct_is_zero_u64(j ^ digit))
                pick = psel(m, table[j], pick)"""
COPIES = [
    ("intact", "nothing (control)", []),
    ("index", "mul reads its table at the scalar's digit", [(POINT, "for j in 0..16 {\n" + PICK + "\n            }", "pick = table[digit]")]),
    ("skip", "mul leaves out the addition when the digit is zero", [(POINT, "acc = add(acc, pick)\n            wipe_point", "if digit != 0 { acc = add(acc, pick) }\n            wipe_point")]),
    ("base_index", "k G reads its table row at the digit", [(POINT, """    let pick: [u64; 12] = BASE[i][0]
    for j in 1..8 {
        let m = mask_of(std.crypto.ct_is_zero_u64((j + 1) ^ size))
        for l in 0..12 { pick[l] = pick[l] ^ (m & (pick[l] ^ BASE[i][j][l])) }
    }""", "    let pick: [u64; 12] = BASE[i][(size + 7) & 7]")]),
    ("base_skip", "k G leaves out the addition when the digit is zero",
     [(POINT, "let r = psel(mask_of(std.crypto.ct_is_zero_u64(size)), p, add_affine(p, x, y))", "let r = if size == 0 { p } else { add_affine(p, x, y) }")]),
    ("kem_select", "decapsulation branches on whether the ciphertext was good",
     [(KEM, "    std.crypto.ct_copy_if(bad, mut g[0..32], kbar)", "    if bad == 1 {\n        let _ = std.slice.copy_bytes(mut g[0..32], kbar)\n    }")]),
    ("kem_compare", "the comparison of the ciphertexts stops at the first difference",
     # The 8 bytes at a time of blood/mlkem's `differ` (a ciphertext's length is a
     # multiple of 8, so the loop over what is left never runs).
     [(KEM, "        acc = (acc | (std.bytes.load_u64_le(a, 8 * i) ^ std.bytes.load_u64_le(b, 8 * i))).black_box()",
       "        if std.bytes.load_u64_le(a, 8 * i) != std.bytes.load_u64_le(b, 8 * i) { return 1 }")]),
]
work = os.path.abspath(sys.argv[1])
target = os.path.abspath(os.environ["CARGO_TARGET_DIR"])
env = dict(os.environ, PATH=os.environ["PATH"] + ":" + os.path.expanduser("~/.blood/bin"), BLOOD_TOOLCHAIN_AUTO="0", BLOOD_OFFLINE="1")

def run(cmd, cwd, **more):
    return subprocess.run(cmd, cwd=cwd, env=dict(env, **more), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)

wrong = 0
for name, what, edits in COPIES:
    d = os.path.join(work, "leaky3_" + name)
    pkg, lib = os.path.join(d, "seal3"), os.path.join(d, "lib")
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(os.path.join(ROOT, "blood/seal3"), pkg, ignore=shutil.ignore_patterns(".blood"))
    for f, old, new in edits:
        p = os.path.join(pkg, f)
        t = open(p).read()
        assert t.count(old) == 1, f"{name}: {f} has {t.count(old)} of the text to change"
        open(p, "w").write(t.replace(old, new))
    b = run([os.path.join(HERE, "build-blood.sh")], ROOT, VS3_PKG=pkg, VS3_OUT=lib)
    own = run(["blood", "test"], pkg).stdout
    c = run(["cargo", "build", "--offline", "--release", "--bin", "secrets"], HERE, VS3_BLOOD_LIB_DIR=lib)
    if b.returncode or c.returncode:
        print(f"{name}: does not build\n{b.stdout[-800:]}{c.stdout[-800:]}")
        wrong += 1
        continue
    r = run([sys.executable, os.path.join(HERE, "tools/taint.py"), os.path.join(target, "release/secrets"), "blood", "seal", "open"], HERE)
    refused = len(re.findall("REFUSED|NO RESULT", r.stdout))
    places = re.findall(r"^  blood: (.*?)  \[", r.stdout, re.M)
    print(f"{name}: {what}\n    Blood's own tests: {(re.findall(r'passed=[0-9]+ failed=[0-9]+', own) or ['no result'])[-1]}; runs refused: {refused}; places: {len(places)}")
    for p in places:
        print("      " + p, flush=True)
sys.exit(bool(wrong))
