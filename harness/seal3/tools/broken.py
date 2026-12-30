#!/usr/bin/env python3
"""Proof that the harness can fail: copies blood/seal3 out of the repo, makes
one change, builds it, and runs Blood's own tests, 5% of every differential
and the fixtures on it (and for the last kind the stack check).

    python3 -I harness/seal3/tools/broken.py <scratch folder> [<k>/<n>] [names...]   the copies whose number is k mod n

`intact` must pass; every other must be caught. Exit 1 if not."""
import os, re, shutil, subprocess, sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(HERE))
S, G, K = "seal3.blood", "shares_group_p384.blood", "mlkem_mlkem.blood"
BROKEN = [
    ("intact", "nothing (control)", []),
    ("info", 'the HKDF info begins "vulti/seal/v4"', [(S, 'b"vulti/seal/v3"', 'b"vulti/seal/v4"')]),
    ("combiner_order", "ss before z in the HKDF input", [(S, "mut ikm[0..49], z)", "mut ikm[32..81], z)"), (S, "mut ikm[49..81], ss)", "mut ikm[0..32], ss)")]),
    ("no_ss", "the ML-KEM secret is left out of the key", [(S, "    let _ = std.slice.copy_bytes(mut ikm[49..81], ss)\n", "")]),
    ("no_z", "the ECDH secret is left out of the key", [(S, "    let _ = std.slice.copy_bytes(mut ikm[0..49], z)\n", "")]),
    ("ct_not_bound", "the ML-KEM ciphertext is not bound to the key", [(S, "    let _ = std.slice.copy_bytes(mut info[62..1150], ct)\n", "")]),
    ("kem_key_unhashed", "the recipient's ML-KEM key is bound without its last 32 bytes",
     [(S, "std.crypto.sha256_into(recipient.kem, mut", "std.crypto.sha256_into(recipient.kem[0..1152], mut")]),
    ("eph_rewritten", "open binds the ephemeral point as written again, not as sent",
     [(S, "cipher(z, ss, sealed[1..(1 + EC_LEN)], ct,", "let again: [u8; 49] = [0; 49]\n    seal3.shares.c384.encode(eph, mut again)\n    cipher(z, ss, again, ct,")]),
    ("reject_known", "a bad ML-KEM ciphertext keeps the secret it decrypts to (no implicit rejection)",
     [(K, "    std.crypto.ct_copy_if(bad, mut g[0..32], kbar)\n", "")]),
    ("reject_other", "the implicit rejection forgets z", [(K, "    j.update(dk[z_at..DK_LEN])\n", "")]),
    ("version", "open takes any version", [(S, "sealed.len() < OVERHEAD || sealed[0] != VERSION", "sealed.len() < OVERHEAD")]),
    ("point_first", "open looks at the point before the version", [(S, "    if sealed.len() < OVERHEAD || sealed[0] != VERSION { fail .Malformed }",
      "    if sealed.len() < OVERHEAD { fail .Malformed }\n    let _ = try { seal3.shares.c384.decode(sealed[1..(1 + EC_LEN)])? } catch { _ => { fail .BadPoint } }\n    if sealed[0] != VERSION { fail .Malformed }")]),
    ("kem_first", "from_bytes looks at the ML-KEM key before the point",
     [(S, "    let ec = try { seal3.shares.c384.decode(bytes[0..EC_LEN])?", "    if !seal3.mlkem.check_ek(bytes[EC_LEN..PUBLIC_LEN]) { fail .Malformed }\n    let ec = try { seal3.shares.c384.decode(bytes[0..EC_LEN])?")]),
    ("no_modulus_check", "from_bytes takes an ML-KEM key with coefficients not below q",
     [(S, "    if !seal3.mlkem.check_ek(bytes[EC_LEN..PUBLIC_LEN]) { fail .Malformed }\n", "")]),
    ("zero_scalar", "a drawn zero is not drawn again", [(S, "if s.is_zero().black_box() == 0 { return s }", "return s")]),
    ("zero_part", "from_parts takes the scalar zero", [(S, "    if s.is_zero().black_box() == 1 { fail .Malformed }\n", "")]),
    ("reduce", "a drawn scalar not below n is reduced, not thrown away",
     [(G, "try { return seal3.shares.p384.Scalar.from_bytes(bytes)? } catch { _ => {} }", "return seal3.shares.p384.Scalar.reduce(bytes)")]),
    ("seed_last", "HybridSecret.random draws the scalar before the seed",
     [(S, "    try { seal3.shares.fill_bytes(mut b[EC_SECRET..SECRET_LEN])? } catch { _ => { fail .NoRandom } }\n    let s = draw()?",
       "    let s = draw()?\n    try { seal3.shares.fill_bytes(mut b[EC_SECRET..SECRET_LEN])? } catch { _ => { fail .NoRandom } }")]),
    ("m_first", "seal draws m before the scalar",
     [(S, "    let r = draw()?\n    defer r.wipe()\n", "    let m: [u8; 32] = [0; 32]\n    try { seal3.shares.fill_bytes(mut m)? } catch { _ => { fail .NoRandom } }\n    let r = draw()?\n    defer r.wipe()\n"),
      (S, "    let m: [u8; 32] = [0; 32]\n    defer std.mem.volatile_zero(mut m)\n    try { seal3.shares.fill_bytes(mut m)? } catch { _ => { fail .NoRandom } }\n", "")]),
    ("nonce", "the nonce ends in 1, in seal and in open",
     [(S, "a fixed nonce is safe.\n    let nonce: [u8; 12] = [0; 12]", "a fixed nonce is safe.\n    let nonce: [u8; 12] = [0; 12]\n    nonce[11] = 1"),
      (S, "recipient, mut key)\n    let nonce: [u8; 12] = [0; 12]", "recipient, mut key)\n    let nonce: [u8; 12] = [0; 12]\n    nonce[11] = 1")]),
    ("not_off_the_stack", "the stack is not overwritten", [(S, "    let below: [u8; 98304] = [zero; 98304]", "    let below: [u8; 1] = [zero; 1]"), (S, "if at < 98304 {", "if at < 1 {")]),
]
work = os.path.abspath(sys.argv[1])
rest = sys.argv[2:]
k, n = map(int, rest.pop(0).split("/")) if rest and "/" in rest[0] else (0, 1)
env = dict(os.environ, PATH=os.environ["PATH"] + ":" + os.path.expanduser("~/.blood/bin"), BLOOD_TOOLCHAIN_AUTO="0", BLOOD_OFFLINE="1",
           CARGO_TARGET_DIR=f"{ROOT}/target/m-seal3-broken{k}")

def run(cmd, cwd, **more):
    return subprocess.run(cmd, cwd=cwd, env=dict(env, **more), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)

wrong = 0
for j, (name, what, edits) in enumerate(BROKEN):
    if j % n != k or (rest and name not in rest):
        continue
    d = os.path.join(work, "seal3_" + name)
    pkg, lib = os.path.join(d, "seal3"), os.path.join(d, "lib")
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(os.path.join(ROOT, "blood/seal3"), pkg, ignore=shutil.ignore_patterns(".blood"))
    for f, old, new in edits:
        path = os.path.join(pkg, f)
        text = open(path).read()
        assert text.count(old) == 1, f"{name}: {f} has {text.count(old)} of the text to break"
        open(path, "w").write(text.replace(old, new))
    b = run([os.path.join(HERE, "build-blood.sh")], ROOT, VS3_PKG=pkg, VS3_OUT=lib)
    if b.returncode:
        print(f"{name}: does not build:\n{b.stdout[-1500:]}")
        wrong += 1
        continue
    own = (re.findall(r"passed=\d+ failed=\d+", run(["blood", "test"], pkg).stdout) or ["no result"])[-1]
    r = run([sys.executable, "-I", os.path.join(HERE, "tools/run.py"), "-", "5", "2"], HERE, VS3_BLOOD_LIB_DIR=lib)
    total = re.search(r"^TOTAL .*", r.stdout, re.M)
    if not total:
        print(f"{name}: no result:\n{r.stdout[-1500:]}")
        wrong += 1
        continue
    fails = [f"{t} {m}/{c}" for t, c, m in re.findall(r"^(\w+): cases \d+ comparisons (\d+) refused by both \d+ mismatches (\d+) FAILED", r.stdout, re.M)]
    fix = re.search(r"^fixtures: test result: \S+ (\d+) passed; (\d+) failed", r.stdout, re.M)
    left = {}
    if name in ("intact", "not_off_the_stack"):
        run(["cargo", "build", "--offline", "--release", "--bin", "secrets"], HERE, VS3_BLOOD_LIB_DIR=lib)
        left = run([env["CARGO_TARGET_DIR"] + "/release/secrets", "residue"], HERE).stdout
        left = {o: int(x) for o, x in re.findall(r"^\| (\w+) \| \d+ secrets looked for; found, Blood and Rust \| (\d+) \|", left, re.M)}
        if len(left) != 5:
            print(f"{name}: no stack check")
            wrong += 1
    stack = sum(v for o, v in left.items() if o in ("public", "seal", "open"))
    caught = r.returncode != 0 or stack > 0
    wrong += caught == (name == "intact")
    print(f"{name}: {what}\n    {'CAUGHT' if caught else 'passes'}; {total[0]}\n    differential (mismatches/comparisons): {', '.join(fails) or 'none fail'}\n"
          f"    fixtures failed: {fix[2] if fix else '?'} of 3; Blood's own tests: {own}; secrets left on the stack by public, seal, open: {stack if left else 'not looked at'}", flush=True)
sys.exit(bool(wrong))
