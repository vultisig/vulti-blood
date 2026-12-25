#!/usr/bin/env python3
"""Makes a copy of blood/passkey with `@scrub` on its functions (EXPERIMENT,
reports/crypto/passkey-scrub.md). `@scrub` exists only in the compiler fork
(branch vulti/scrub): stock Blood does not compile the copy, which is why it
is made and not kept.

    mark.py <new folder> <level> [once] [trap] [--drop file:function,...]
            [--never file:function,...]

level: none      no mark
       returner  p256.secret_of only
       holders   every function that holds the key or the nonce, exports too
       middle    those, and the layer above the field arithmetic, with the
                 nonce's inversion on a scrubbed copy of the multiplication:
                 what reports/fork/scrub.md advises
       all       those, and the field multiplication
once:  `register` works the public key out once (the change of ab9d9f6 that
       passkey.md says was taken back)
trap:  an index out of bounds in `sign_with`, just after the nonce is used, on
       every call: what a trap leaves
--drop leaves the mark off the functions named (to see one forgotten)
--never does too, and keeps them from being inlined into a marked caller"""
import os, re, shutil, sys

HOLDERS = {
    "p256_point.blood": ["secret_of", "scalar_of", "mul", "to_affine"],
    "p256_ecdsa.blood": ["sign_prehash", "sign_with", "drbg_step", "sign", "scalar_of_digest"],
    "p256_mont.blood": ["limbs_of", "bytes_of", "to_mont", "from_mont"],
    "passkey.blood": ["scalar_into", "assert", "public_point", "public_key_cose", "public_key_spki", "authenticator_data", "register", "usable", "create",
                      "vec_of", "copy_of", "wipe", "pick", "parse", "write_json"],
    "given.blood": ["hold", "take"],
    "entry.blood": ["Passkey.from_json", "Passkey.write_json", "hex", "put_hex", "Entry.parse", "Entry.read_from"],
    "sjson.blood": ["Val.own", "Val.is_hex", "unescape"],
    "seam.blood": ["put", "part", "json_of", "vpk_create", "vpk_json", "vpk_public", "vpk_register", "vpk_assert", "vpk_pick", "vpk_identities", "vpk_folds", "entries", "wipe_all", "wipe_entries"],
}
MIDDLE = {"p256_mont.blood": ["mpow"], "p256_point.blood": ["add", "double"]}
FIELD = {"p256_mont.blood": ["mmul", "madd", "msub"]}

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
    open(p, "w").write("\n".join(lines))

def edit(folder, file, *pairs):
    p = os.path.join(folder, file)
    s = open(p).read()
    for a, b in pairs:
        assert s.count(a) == 1, (file, s.count(a), a)
        s = s.replace(a, b)
    open(p, "w").write(s)

def once(folder):
    p = os.path.join(folder, "passkey.blood")
    s = open(p).read()
    i, j = s.index("/// rpIdHash, flags, a zero counter"), s.index("fn check_hash(")
    s = s[:i] + '''/// rpIdHash, flags, a zero counter and, for a registration, the attested
/// credential data: `cose` is the COSE_Key, or empty for a sign-in.
fn authenticator_data(p: passkey.entry.Passkey, cose: [u8]) -> Vec<u8> {
    let attested = cose.len() != 0
    let out = std.bytes.Bytes.with_capacity(37 + 18 + p.credential_id.len() + 77)
    let rp: [u8] = p.rp_id
    out.push_bytes(std.crypto.sha256(rp))
    let flags = FLAG_UP | FLAG_UV | FLAG_BE | FLAG_BS | (if attested { FLAG_AT } else { 0 })
    out.push_byte(flags)
    out.push_u32_be(0)
    if attested {
        out.push_bytes(AAGUID)
        out.push_u16_be(p.credential_id.len().to_u16())
        out.push_bytes(p.credential_id)
        out.push_bytes(cose)
    }
    out.into_vec()
}

/// As in Rust, before the key is looked at.
fn check_id(p: passkey.entry.Passkey) fails { Error } {
    if p.credential_id.len() < 1 || p.credential_id.len() > MAX_CREDENTIAL_ID { fail .BadPasskey }
}

''' + s[j:]
    open(p, "w").write(s)
    edit(folder, "passkey.blood",
         ("    public_point(p, mut pt)?\n    let out = std.bytes.Bytes.with_capacity(77)\n", "    public_point(p, mut pt)?\n    cose_of(pt)\n}\n\nfn cose_of(pt: [u8; 65]) -> Vec<u8> {\n    let out = std.bytes.Bytes.with_capacity(77)\n"),
         ("    public_point(p, mut pt)?\n    let out = std.bytes.Bytes.with_capacity(91)\n", "    public_point(p, mut pt)?\n    spki_of(pt)\n}\n\nfn spki_of(pt: [u8; 65]) -> Vec<u8> {\n    let out = std.bytes.Bytes.with_capacity(91)\n"),
         ("    let auth_data = authenticator_data(p, true)?\n", "    check_id(p)?\n    let pt: [u8; 65] = [0; 65]\n    public_point(p, mut pt)?\n    let cose = cose_of(pt)\n    let auth_data = authenticator_data(p, cose)\n"),
         ("        public_key_cose: public_key_cose(p)?,\n        public_key_spki: public_key_spki(p)?,\n", "        public_key_cose: cose,\n        public_key_spki: spki_of(pt),\n"),
         ("    let auth_data = authenticator_data(p, false)?\n", "    let auth_data = authenticator_data(p, [])\n"))

def kept_inversion(folder):
    """The nonce's inversion on copies of mmul and mpow that are marked."""
    p = os.path.join(folder, "p256_mont.blood")
    s = open(p).read()
    def body(name):
        i = s.index(f"fn {name}(")
        return s[i:s.index("\n}\n", i) + 3]
    m = body("mmul").replace("fn mmul(", "fn mmul_kept(")
    e = body("mpow").replace("fn mpow(", "fn mpow_kept(").replace("mmul(", "mmul_kept(").replace("msqr(r, md)", "mmul_kept(r, r, md)")
    assert "msqr" not in e and e.count("mmul_kept(") > 1
    s += "\n/// `mmul`, for the inversion of a secret.\n@scrub @overflow(wrap)\n" + m + "\n/// `mpow`, for a secret base.\n@scrub\n" + e + "\n/// 1 / a for a secret a.\n@scrub\npub fn minv_kept(a: [u64; 4], md: Modulus) -> [u64; 4] { mpow_kept(a, md.m2, md) }\n"
    open(p, "w").write(s)
    edit(folder, "p256_ecdsa.blood", ("let kinv = minv(km, FQ)", "let kinv = minv_kept(km, FQ)"))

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
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    os.makedirs(out)  # a new folder, never one that is there
    for f in os.listdir(os.path.join(root, "blood/passkey")):
        if f.endswith(".blood") and f != ".blood": shutil.copy(os.path.join(root, "blood/passkey", f), out)
    if "once" in args[2:]: once(out)
    sets = {"none": [], "returner": [{"p256_point.blood": ["secret_of"]}], "holders": [HOLDERS], "middle": [HOLDERS, MIDDLE], "all": [HOLDERS, MIDDLE, FIELD]}[level]
    for group in sets:
        for f, names in group.items():
            for n in names:
                at = f"{f[:-6]}:{n}"
                if at not in drop: mark(out, f, n, "@inline(never)" if at in never else "@scrub")
    if "once" in args[2:] and level != "none" and level != "returner":
        for n in ("cose_of", "spki_of"): pass  # public data only
    if level in ("middle", "all"): kept_inversion(out)
    if "trap" in args[2:]:
        edit(out, "p256_ecdsa.blood", ("    let ok = (is_zero(r) | is_zero(s)) ^ 1\n", "    if out[out.len()] == 1 { out[0] = 0 }\n    let ok = (is_zero(r) | is_zero(s)) ^ 1\n"))

main()
