#!/usr/bin/env python3
"""Makes a copy of blood/passkey with `@scrub` on its functions (EXPERIMENT,
reports/crypto/passkey-scrub.md). `@scrub` exists only in the compiler fork
(branch vulti/scrub): stock Blood does not compile the copy, which is why it
is made and not kept.

    mark.py <new folder> <level> [trap] [trapwipe] [hex] [--drop file:function,...]
            [--never file:function,...]

level: none      no mark
       returner  p256.secret_into only
       holders   every function that holds the key or the nonce, exports too
       middle    those, the layer above the field arithmetic and the
                 arithmetic of scalars: what reports/fork/scrub.md advises
       few       middle without the small functions that read and write JSON
       all       middle, and the field multiplication
trap:  an index out of bounds in `sign_with`, just after the nonce is used, on
       every call: what a trap leaves
trapwipe: the key's bytes in `assert` and the state of the nonce's generator are
       given to the runtime by std.crypto.wipe_array_on_trap. The passkey's own
       buffer cannot be: the block borrows it, and `assert` needs the passkey
       (branch vulti/trap-wipe, in vulti/all)
hex:   the two helpers of std that turn a hex digit, as this package's own: the
       fork's build does not inline std's
--drop leaves the mark off the functions named (to see one forgotten)
--never does too, and keeps them from being inlined into a marked caller"""
import os, re, shutil, sys

HOLDERS = {
    "p256_point.blood": ["secret_into", "scalar_into", "mul_base", "to_affine"],
    "p256_ecdsa.blood": ["sign_prehash", "sign_with", "drbg_step", "sign", "scalar_of_digest"],
    "p256_mont.blood": ["limbs_of", "bytes_of", "to_mont", "from_mont"],
    "passkey.blood": ["scalar_into", "assert", "public_point", "public_key_cose", "public_key_spki", "cose_of", "spki_of", "check_id", "authenticator_data", "register", "usable", "create",
                      "vec_of", "copy_of", "wipe", "pick", "parse", "write_json"],
    "given.blood": ["hold", "take"],
    "entry.blood": ["Passkey.from_json", "Passkey.write_json", "hex", "put_hex", "Entry.parse", "Entry.read_from"],
    "sjson.blood": ["Val.own", "Val.is_hex", "unescape"],
    "seam.blood": ["put", "part", "json_of", "vpk_create", "vpk_json", "vpk_public", "vpk_register", "vpk_assert", "vpk_pick", "vpk_identities", "vpk_folds", "entries", "wipe_all", "wipe_entries"],
}
# mmul and fq_mul work on numbers mod n here, a few times a call; the points'
# coordinates go through fp_mul and fp_sqr, thousands of times.
MIDDLE = {"p256_mont.blood": ["minv", "divsteps", "mmul", "fq_mul"], "p256_point.blood": ["add_affine", "times_16"]}
# The same, without the many small functions that read and write JSON: only the
# exports around them.
FEW = {
    "p256_point.blood": HOLDERS["p256_point.blood"], "p256_ecdsa.blood": HOLDERS["p256_ecdsa.blood"], "p256_mont.blood": HOLDERS["p256_mont.blood"],
    "passkey.blood": ["scalar_into", "assert", "public_point", "register", "usable", "create"],
    "seam.blood": ["vpk_create", "vpk_json", "vpk_public", "vpk_register", "vpk_assert", "vpk_pick", "vpk_identities", "vpk_folds"],
}
FIELD = {"p256_mont.blood": ["fp_mul", "fp_sqr", "madd", "msub"]}

def mark(folder, file, name, with_="@scrub"):
    p = os.path.join(folder, file)
    lines = open(p).read().split("\n")
    at = [i for i, l in enumerate(lines) if re.match(r"(pub )?fn " + re.escape(name) + r"\(", l)]
    assert len(at) == 1, (file, name, len(at))
    i = at[0]
    j = i - 1
    while lines[j].startswith("@"):  # @scrub refuses @inline beside it
        lines[j] = re.sub(r"@inline(\(\w+\))?\s*", "", lines[j])
        j -= 1
    lines.insert(i, with_)
    lines = lines[:j + 1] + [l for l in lines[j + 1:i] if l.strip()] + lines[i:]
    open(p, "w").write("\n".join(lines))

def edit(folder, file, *pairs):
    p = os.path.join(folder, file)
    s = open(p).read()
    for a, b in pairs:
        assert s.count(a) == 1, (file, s.count(a), a)
        s = s.replace(a, b)
    open(p, "w").write(s)

def main():
    args = sys.argv[1:]
    drop = set()
    if "--drop" in args:
        i = args.index("--drop")
        drop = set(args[i + 1].split(","))
        del args[i:i + 2]
    never = set()
    if "--never" in args:
        i = args.index("--never")
        never = set(args[i + 1].split(","))
        del args[i:i + 2]
    out, level = args[0], args[1]
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
    os.makedirs(out)  # a new folder, never one that is there
    for f in os.listdir(os.path.join(root, "blood/passkey")):
        if f.endswith(".blood") and f != ".blood": shutil.copy(os.path.join(root, "blood/passkey", f), out)
    sets = {"none": [], "returner": [{"p256_point.blood": ["secret_into"]}], "holders": [HOLDERS], "middle": [HOLDERS, MIDDLE], "few": [FEW, MIDDLE], "all": [HOLDERS, MIDDLE, FIELD]}[level]
    for group in sets:
        for f, names in group.items():
            for n in names:
                at = f"{f[:-6]}:{n}"
                if at not in drop: mark(out, f, n, "@inline(never)" if at in never else "@scrub")
    if "trap" in args[2:]:
        edit(out, "p256_ecdsa.blood", ("    let ok = (is_zero(r) | is_zero(s)) ^ 1\n", "    if out[out.len()] == 1 { out[0] = 0 }\n    let ok = (is_zero(r) | is_zero(s)) ^ 1\n"))
    if "trapwipe" in args[2:]:
        edit(out, "passkey.blood", ("try { passkey.p256.sign(d, msg.view_of(), mut sig)? }", "try { std.crypto.wipe_array_on_trap(mut d) { dd => passkey.p256.sign(dd, msg.view_of(), mut sig)? } }"))
        p = os.path.join(out, "p256_ecdsa.blood")
        t = open(p).read()
        i = t.index("    while !done {\n", t.index("pub fn sign_prehash("))
        k = t.index("\n    }\n", i) + 7
        loop = re.sub(r"\bkk\b", "ks", re.sub(r"\bv\b", "vs", t[i:k]))
        t = t[:i] + "    std.crypto.wipe_array_on_trap(mut kk) { ks => std.crypto.wipe_array_on_trap(mut v) { vs =>\n" + loop + "    } }\n" + t[k:]
        open(p, "w").write(t)
    if "hex" in args[2:]:
        for f, name, old, sig, body in (
            ("entry.blood", "digit_of", "std.enc.hex_digit_lower", "(v: u64) -> u8", "{ LOWER[v & 15] }\n\nconst LOWER: [u8; 16] = [" + ", ".join(str(ord(c)) for c in "0123456789abcdef") + "]"),
            ("sjson.blood", "nibble_of", "std.enc.hex_nibble", "(b: u8) -> Option<u8>", "{\n    let v: u8 = NIBBLE[b.to_u64()]\n    if v < 16 { .Some(v) } else { .None }\n}\n\nconst NIBBLE: [u8; 256] = ["
             + ", ".join(str(int(chr(c), 16)) if chr(c) in "0123456789abcdefABCDEF" else "255" for c in range(256)) + "]"),
        ):
            p = os.path.join(out, f)
            t = open(p).read()
            assert old in t, (f, old)
            open(p, "w").write(t.replace(old, name) + f"\n@inline(always)\nfn {name}{sig} {body}\n")

main()
