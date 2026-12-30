#!/usr/bin/env python3
"""Proof that the harness can fail: copies blood/vault3 out of the repo, makes
one change, builds it, and runs Blood's own tests, 5% of every differential
and the fixtures on it.

    python3 -I harness/vault3/tools/broken.py <scratch folder> [<k>/<n>] [names...]   the copies whose number is k mod n

`intact` must pass; every other must be caught. Exit 1 if not."""
import os, re, shutil, subprocess, sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT = os.path.dirname(os.path.dirname(HERE))
V, S3 = "vault3.blood", "seal3.blood"
BROKEN = [
    ("intact", "nothing (control)", []),
    ("entry_ec", "the label of the entry key's scalar is another", [(V, 'b"vulti/entry-key/v3"', 'b"vulti/entry-key/v4"')]),
    ("entry_kem", "the label of the entry key's ML-KEM seed is another", [(V, 'b"vulti/entry-kem/v3"', 'b"vulti/entry-kem/v4"')]),
    ("retire_ec", "the label of the retire key's scalar is another", [(V, 'b"vulti/retire-ec/v3"', 'b"vulti/retire-ec/v4"')]),
    ("retire_pq", "the label of the retire key's ML-DSA seed is another", [(V, 'b"vulti/retire-pq/v3"', 'b"vulti/retire-pq/v4"')]),
    ("author", "the label of author is another", [(V, 'b"vulti/author-key/v3"', 'b"vulti/author-key/v4"')]),
    ("codes", "the label of codes is another", [(V, 'b"vulti/code-piece-key/v3"', 'b"vulti/code-piece-key/v4"')]),
    ("decoy", "the label of the decoy's m is another", [(V, 'b"vulti/decoy/v3"', 'b"vulti/decoy/v4"')]),
    ("decoy_k", "the decoy does not get k", [(V, "    if k.has_k {\n", "    if false {\n")]),
    ("wrap_label", "the label of the wrapping is another", [(V, 'b"vulti/vault-key/v3"', 'b"vulti/vault-key/v4"')]),
    ("no_aad", "the label is not authenticated, in wrap and unwrap",
     [(V, "chacha20_poly1305_seal_into(key, nonce, WRAP,", "chacha20_poly1305_seal_into(key, nonce, WRAP[0..0],"), (V, "chacha20_poly1305_open_into(key, nonce, WRAP,", "chacha20_poly1305_open_into(key, nonce, WRAP[0..0],")]),
    ("k_first", "k before x·R in the HKDF input", [(V, "vault3.shares.c384.encode(x_r, mut ikm[0..EC_LEN])\n    k.to_bytes(mut ikm[EC_LEN..81])", "vault3.shares.c384.encode(x_r, mut ikm[32..81])\n    k.to_bytes(mut ikm[0..32])")]),
    ("no_k", "k is left out of the wrapping key", [(V, "    k.to_bytes(mut ikm[EC_LEN..81])\n", "")]),
    ("no_group", "the group's key is not bound", [(V, "    vault3.shares.c384.encode(group, mut info[67..116])\n", "")]),
    ("no_r", "R is not bound", [(V, "    vault3.shares.c384.encode(r, mut info[18..67])\n", "")]),
    ("r_negated", "wrap sends the other point with R's x", [(V, "    vault3.shares.c384.encode(big_r, mut out[1..(1 + EC_LEN)])\n", "    vault3.shares.c384.encode(big_r, mut out[1..(1 + EC_LEN)])\n    out[1] = out[1] ^ 1\n")]),
    ("compact", "challenge refuses R in the compact form, which Rust reads", [(V, "wrapped[0] != WRAP_VERSION { fail .Malformed }", "wrapped[0] != WRAP_VERSION { fail .Malformed }\n    if wrapped[1] == 5 { fail .BadPoint }")]),
    ("longer", "bytes after the wrapped m are not refused", [(V, "if wrapped.len() != WRAPPED_LEN ||", "if wrapped.len() < WRAPPED_LEN ||")]),
    ("version", "any version is taken", [(V, "if wrapped.len() != WRAPPED_LEN || wrapped[0] != WRAP_VERSION {", "if wrapped.len() != WRAPPED_LEN {")]),
    ("point_first", "the point is looked at before the version", [(V, "    if wrapped.len() != WRAPPED_LEN || wrapped[0] != WRAP_VERSION {",
      "    if wrapped.len() != WRAPPED_LEN { fail .Malformed }\n    let _ = try { vault3.shares.c384.decode(wrapped[1..(1 + EC_LEN)])? } catch { _ => { fail .BadPoint } }\n    if wrapped[0] != WRAP_VERSION {")]),
    ("zero_scalar", "a drawn zero is not drawn again", [(V, "if s.is_zero().black_box() == 0 { return s }", "return s")]),
    ("same", "any two sets of public parts are the same", [(V, "a.entry.same(b.entry) && a.retire_pq == b.retire_pq", "true || a.retire_pq == b.retire_pq")]),
]
work = os.path.abspath(sys.argv[1])
rest = sys.argv[2:]
k, n = map(int, rest.pop(0).split("/")) if rest and "/" in rest[0] else (0, 1)
env = dict(os.environ, PATH=os.environ["PATH"] + ":" + os.path.expanduser("~/.blood/bin"), BLOOD_TOOLCHAIN_AUTO="0", BLOOD_OFFLINE="1",
           CARGO_PROFILE_RELEASE_LTO="off", CARGO_TARGET_DIR=f"{ROOT}/target/m-vault3-broken{k}")

def run(cmd, cwd, **more):
    return subprocess.run(cmd, cwd=cwd, env=dict(env, **more), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)

wrong = 0
for j, (name, what, edits) in enumerate(BROKEN):
    if j % n != k or (rest and name not in rest):
        continue
    d = os.path.join(work, "vault3_" + name)
    pkg, lib = os.path.join(d, "vault3"), os.path.join(d, "lib")
    shutil.rmtree(d, ignore_errors=True)
    shutil.copytree(os.path.join(ROOT, "blood/vault3"), pkg, ignore=shutil.ignore_patterns(".blood"))
    for f, old, new in edits:
        path = os.path.join(pkg, f)
        text = open(path).read()
        assert text.count(old) == 1, f"{name}: {f} has {text.count(old)} of the text to break"
        open(path, "w").write(text.replace(old, new))
    b = run([os.path.join(HERE, "build-blood.sh")], ROOT, VK3_PKG=pkg, VK3_OUT=lib)
    if b.returncode:
        print(f"{name}: does not build:\n{b.stdout[-1500:]}")
        wrong += 1
        continue
    own = (re.findall(r"passed=\d+ failed=\d+", run(["blood", "test"], pkg).stdout) or ["no result"])[-1]
    r = run([sys.executable, "-I", os.path.join(HERE, "tools/run.py"), "-", "5", "2"], HERE, VK3_BLOOD_LIB_DIR=lib)
    total = re.search(r"^TOTAL .*", r.stdout, re.M)
    if not total:
        print(f"{name}: no result:\n{r.stdout[-1500:]}")
        wrong += 1
        continue
    fails = [f"{t} {m}/{c}" for t, c, m in re.findall(r"^(\w+): cases \d+ comparisons (\d+) refused by both \d+ mismatches (\d+) FAILED", r.stdout, re.M)]
    fix = re.search(r"^fixtures: test result: \S+ (\d+) passed; (\d+) failed", r.stdout, re.M)
    caught = r.returncode != 0
    wrong += caught == (name == "intact")
    print(f"{name}: {what}\n    {'CAUGHT' if caught else 'passes'}; {total[0]}\n    differential (mismatches/comparisons): {', '.join(fails) or 'none fail'}\n"
          f"    fixtures failed: {fix[2] if fix else '?'} of 2; Blood's own tests: {own}", flush=True)
sys.exit(bool(wrong))
