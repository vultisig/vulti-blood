#!/usr/bin/env python3
# Can the harness fail? Builds deliberately broken copies of blood/emergency
# in a scratch folder (never in the repo) and runs the test that should catch
# each.
#   python3 -I harness-emergency/broken.py <scratch folder> [name ...]
# A copy that is NOT caught, or an edit that no longer applies, is an error.
import os, re, shutil, subprocess, sys
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# name: (from, to, test file, test)
BROKEN = {
    "nonce-before-salt": ("    random_bytes(mut salt)?\n    random_bytes(mut nonce)?\n", "    random_bytes(mut nonce)?\n    random_bytes(mut salt)?\n", "texts", "sealed"),
    "small-hex": ("'A' + n - 10", "'a' + n - 10", "texts", "sealed"),
    "decoy-checks-first": ("    let body: [u8; 116] = [0; 116]\n    defer std.mem.volatile_zero(mut body)\n    decoy_body(epoch, mut body)?\n    let none", "    if !long_enough(trim(passphrase)) { fail .BadPassphrase }\n    let body: [u8; 116] = [0; 116]\n    defer std.mem.volatile_zero(mut body)\n    decoy_body(epoch, mut body)?\n    let none", "texts", "not_sealed"),
    "seven-will-do": ("MIN_PASSPHRASE: u64 = 8", "MIN_PASSPHRASE: u64 = 7", "texts", "every_character"),
    "bytes-not-characters": ("if b & 0xC0 == 0x80 { 0 } else { 1 }", "1", "texts", "every_character"),
    "one-space-unknown": (" || c == 0x205F", "", "texts", "every_character"),
    "code-of-five": ("if share.id != EMERGENCY_ID || spare", "if !is_key_id(share.id) || spare", "texts", "not_sealed"),
    "no-k-is-zero": ("let .Some(k) = share.pq_scalar() else { fail .Malformed }", "let k = share.pq_scalar() ?? emergency.shares.p256.Scalar.zero()", "hidden", "small"),
    "rounds-to-25": ("out[1] > 24", "out[1] > 25", "texts", "parsed"),
    "old-version-refused": ("    } else if v == OLD_VERSION {\n        OLD_LEN\n", "", "texts", "parsed"),
    "passphrase-not-trimmed": ("stretch(trim(passphrase), b[2..18]", "stretch(passphrase, b[2..18]", "texts", "opened"),
    "spare-not-given": (".Some(body.view_of()[len..n].to_vec())", ".None", "texts", "opened"),
    "zero-root-is-a-root": ("let has_root = any != 0", "let has_root = body.len() == BODY", "hidden", "opens"),
    "root-not-checked": ("        if !matches {\n", "        if false && !matches {\n", "hidden", "opens"),
    "epoch-not-checked": ("    if o.epoch != own.public.epoch { fail .EpochMismatch }\n", "", "hidden", "opens"),
    "five-first": ("pub const KEY_IDS: [u8; 2] = [4, 5]", "pub const KEY_IDS: [u8; 2] = [5, 4]", "hidden", "opens"),
    "only-four-tried": ("        let aad = sealed_aad(id, sealed[0])\n", "        let aad = sealed_aad(4, sealed[0])\n", "hidden", "opens"),
    "why-is-told": ("let o = try { h.open(sealed)? } catch { _ => { fail .EpochMismatch } }", "let o = h.open(sealed)?", "hidden", "opens"),
    "one-order-only": ("for turn in 0..2 {", "for turn in 0..1 {", "hidden", "pairs"),
    "lagrange-sign": ("i.sub(j).invert()", "j.sub(i).invert()", "hidden", "pairs"),
    "device-share-not-made": ("            shown.insert(1, emergency.shares.c384.public(joined(pa, pb, 1, ia, ib))?)\n", "", "hidden", "pairs"),
    "pair-of-two-epochs": ("    if a.epoch != b.epoch { fail .NotAPair }\n", "", "hidden", "pairs"),
    "half-a-key-compared": ("std.crypto.ct_eq_fixed(a.k, b.k)", "std.crypto.ct_eq_fixed(a.k[0..8], b.k[0..8])", "hidden", "small"),
    "decoy-of-another-format": ("    random_bytes(mut out)?\n    out[0] = SEALED_FORMAT\n", "    random_bytes(mut out)?\n", "hidden", "small"),
    "members-as-given": ("    has[EMERGENCY_ID.to_u64()] = true\n", "", "hidden", "small"),
}
scratch, names = os.path.abspath(sys.argv[1]), sys.argv[2:] or list(BROKEN)
assert not (scratch + "/").startswith(root + "/"), "not in the repo"
source = open(f"{root}/blood/emergency/emergency.blood").read()
for name in names:
    n = source.count(BROKEN[name][0])
    assert n == 1, f"{name}: the text to break is there {n} times"
bad = 0
for name in names:
    old, new, tests, test = BROKEN[name]
    pkg, out = f"{scratch}/{name}/emergency", f"{scratch}/{name}/out"
    shutil.rmtree(f"{scratch}/{name}", ignore_errors=True)
    shutil.copytree(f"{root}/blood/emergency", pkg, ignore=shutil.ignore_patterns(".blood"))
    open(f"{pkg}/emergency.blood", "w").write(source.replace(old, new))
    env = dict(os.environ, VE_PKG=pkg, VE_OUT=out, VE_BLOOD_LIB_DIR=out)
    b = subprocess.run([f"{root}/harness-emergency/build-blood.sh"], env=env, capture_output=True, text=True)
    if b.returncode:
        print(f"{name}: DOES NOT BUILD\n{b.stdout[-1500:]}{b.stderr[-1500:]}", flush=True)
        bad = 1
        continue
    env.setdefault("VE_PERCENT", "100" if test == "every_character" else "5")
    r = subprocess.run(["cargo", "test", "--offline", "--profile", "diff", "--test", tests, test, "--", "--exact", "--nocapture"],
                       cwd=f"{root}/harness-emergency", env=env, capture_output=True, text=True)
    m = re.search(r"cases=(\d+) compared=(\d+) mismatches=(\d+)", r.stdout)
    caught = r.returncode != 0 and m and int(m[3]) > 0
    bad |= not caught
    print(f"{name}: {'caught' if caught else 'NOT CAUGHT'} by {test}: " + (f"{m[3]} mismatches, {m[1]} cases" if m else r.stderr[-800:]), flush=True)
    shutil.rmtree(f"{scratch}/{name}", ignore_errors=True)
sys.exit(bad)
