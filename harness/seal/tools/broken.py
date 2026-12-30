#!/usr/bin/env python3
"""Proof that the harness can fail: builds deliberately broken copies of
blood/seal (outside the repo) and runs the differential and fixture tests,
and Blood's own tests, on each.

    python3 harness/seal/tools/broken.py <scratch dir> [percent of the cases, 2] [names...]

`intact` is the unbroken package copied and built the same way: it must
pass. Exit 1 if it does not, or if a broken copy marked `caught` passes."""
import os, re, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(HERE))
S, P, R, M = "seal.blood", "pq_share.blood", "rng.blood", "p256_mont.blood"

# name, what is broken, [(file, old, new)]
BROKEN = [
    ("intact", "nothing (control)", []),
    ("info", 'the HKDF info is "vulti/seal/v2"', [(S, 'b"vulti/seal/v1"', 'b"vulti/seal/v2"')]),
    ("reduce", "a random scalar not below n is reduced, not rejected",
     [(R, "if seal.p256.lt(x, seal.p256.FQ.m) == 1 {", "if true {")]),
    ("deal_order", "deal writes the shares in the members' order, not by id",
     [(P, "        let id: u8 = 255\n        for i in 0..members.len() {\n            if members[i] > last && members[i] < id { id = members[i] }\n        }\n", "        let id = members[n]\n")]),
    ("x_sign", "open_with_x tries the even point only", [(S, "point[0] = (2 + i).to_u8()", "point[0] = 2")]),
    ("short_body", "a body shorter than a tag is Malformed, not Decrypt",
     [(S, "if body < TAG_LEN { fail .Decrypt }", "if body < TAG_LEN { fail .Malformed }")]),
    ("kdf_order", "recipient and ephemeral change places in the HKDF input",
     [(S, "ephemeral.put(mut ikm[33..66])\n    recipient.put(mut ikm[66..99])", "recipient.put(mut ikm[33..66])\n    ephemeral.put(mut ikm[66..99])")]),
    ("nonce", "the nonce ends in 1 in seal and in open",
     [(S, "single-use (fresh ephemeral per seal), so a fixed nonce is safe.\n    let nonce: [u8; 12] = [0; 12]", "\n    let nonce: [u8; 12] = [0; 12]\n    nonce[11] = 1"),
      (S, "cipher(shared, ephemeral, recipient, mut key)\n    let nonce: [u8; 12] = [0; 12]", "cipher(shared, ephemeral, recipient, mut key)\n    let nonce: [u8; 12] = [0; 12]\n    nonce[11] = 1")]),
    ("no_aad", "open does not look at the aad (seal does)",
     [(S, "chacha20_poly1305_open_into(key, nonce, aad,", "chacha20_poly1305_open_into(key, nonce, aad[0..0],")]),
    ("compact", "ephemeral_of refuses the compact form (05), which Rust reads",
     [(S, "if sealed.len() < EPH_LEN { fail .Malformed }", "if sealed.len() < EPH_LEN { fail .Malformed }\n    if sealed[0] == 5 { fail .BadPoint }")]),
    ("ask_early", "the device is asked before the blob is looked at",
     [(S, "let ephemeral = ephemeral_of(sealed)?\n    let peer: [u8; 65] = [0; 65]\n    ephemeral.put_long(mut peer)",
       "let peer: [u8; 65] = [0; 65]\n    own_public.put_long(mut peer)\n    let probe: [u8; 32] = [0; 32]\n    let _ = Device.ecdh(peer, mut probe)\n    let ephemeral = ephemeral_of(sealed)?\n    ephemeral.put_long(mut peer)")]),
    ("lagrange", "the Lagrange denominator has the wrong sign",
     [(P, "seal.p256.msub(xj, xi, seal.p256.FQ)", "seal.p256.msub(xi, xj, seal.p256.FQ)")]),
    ("one_inversion", "interpolate's one inversion is not taken apart rightly", [(P, "        inv = qmul(inv, dens[i])\n", "")]),
    ("dup_ids", "an id given twice is not refused",
     [(P, "if ids[i] == 0 || contains(ids[(i + 1)..ids.len()], ids[i]) { fail", "if ids[i] == 0 { fail")]),
    ("threshold", "deal takes a threshold above the number of members",
     [(P, "if threshold < 2 || threshold.to_u64() > members.len() {", "if threshold < 2 {")]),
    ("carry", "the carried bit is forgotten at the end of the product mod p", [(M, "reduce_once([r0, r1, r2, r3], top, FP)", "reduce_once([r0, r1, r2, r3], 0, FP)")]),
]

work = os.path.abspath(sys.argv[1])
percent = sys.argv[2] if len(sys.argv) > 2 else "2"
only = sys.argv[3:]
todo = [b for b in BROKEN if not only or b[0] in only]
env = dict(os.environ, PATH=os.environ["PATH"] + ":" + os.path.expanduser("~/.blood/bin"), BLOOD_TOOLCHAIN_AUTO="0", BLOOD_OFFLINE="1", CARGO_PROFILE_RELEASE_LTO="off")

def run(cmd, cwd, **more):
    return subprocess.run(cmd, cwd=cwd, env=dict(env, **more), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)

def build(b):
    name, _, edits = b
    d = os.path.join(work, name)
    pkg = os.path.join(d, "seal")
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(os.path.join(ROOT, "blood/seal"), pkg, ignore=shutil.ignore_patterns(".blood"))
    for f, old, new in edits:
        path = os.path.join(pkg, f)
        text = open(path).read()
        assert text.count(old) == 1, f"{name}: {f} has {text.count(old)} of the text to break"
        open(path, "w").write(text.replace(old, new))
    r = run([os.path.join(HERE, "build-blood.sh")], ROOT, VS_PKG=pkg, VS_OUT=os.path.join(d, "lib"))
    if r.returncode:
        return name, "does not build:\n" + r.stdout[-1500:], ""
    t = run(["blood", "test"], pkg).stdout
    return name, None, (re.findall(r"passed=\d+ failed=\d+", t) or ["no result"])[-1]

os.makedirs(work, exist_ok=True)
with ThreadPoolExecutor(4) as pool:
    built = {n: (e, t) for n, e, t in pool.map(build, todo)}

wrong = 0
target = os.path.join(ROOT, "target/m-seal-broken")
for name, what, _ in todo:
    err, own = built[name]
    if err:
        print(f"{name}: {err}")
        wrong += 1
        continue
    c = run(["cargo", "test", "--offline", "--release", "--no-run", "--test", "differential", "--test", "vectors"], HERE, CARGO_TARGET_DIR=target, VS_BLOOD_LIB_DIR=os.path.join(work, name, "lib"))
    bins = dict(re.findall(r"tests/(\w+)\.rs \((.*?)\)", c.stdout))
    if c.returncode or len(bins) != 2:
        print(f"{name}: cargo: {c.stdout[-800:]}")
        wrong += 1
        continue
    exe = [b if os.path.isabs(b) else os.path.join(HERE, b) for b in (bins["differential"], bins["vectors"])]
    r = run([sys.executable, os.path.join(HERE, "tools/split.py"), *exe, "4", percent], HERE)
    fails = [f"{t} {m}/{c}" for t, c, m in re.findall(r"^(\w+): cases=\d+ compared=(\d+) mismatches=(\d+) FAILED", r.stdout, re.M)]
    total = re.search(r"^TOTAL: .*", r.stdout, re.M)[0]
    vec = re.search(r"^vectors failed: (.*)", r.stdout, re.M)[1]
    caught = r.returncode != 0
    if caught == (name == "intact"):
        wrong += 1
    print(f"{name}: {what}\n    {'CAUGHT' if caught else 'passes'}; {total}\n    differential (mismatches/comparisons): {', '.join(fails) or 'none fail'}\n    fixtures failed: {vec}; Blood's own tests: {own}", flush=True)
sys.exit(bool(wrong))
