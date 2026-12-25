#!/usr/bin/env python3
"""Proves that the harnesses of the modules over the crypto seam can fail:
builds deliberately broken copies of blob, device, share and vaults outside the
repository's sources and runs each harness against its own. Every one must be
caught, and `none` must pass.
    python3 -I crypto-seam/tools/broken.py <scratch folder> [module[/copy] ...]
VB_DIFF_CASES (default here 1500) random cases beside the vectors; the tests
that search memory are left out (`control` proves those can see)."""
import os, re, shutil, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
VAULTS = {
    "none": None,
    "sigma": ("vaults.blood", "{ 0x3C2 }", "{ 0x3C3 }"),
    "sigma_word": ("text.blood", "if !before { return false }", ""),
    "dotted_i": ("vaults.blood", "out[n] = 0xCC", "out[n] = 0xCD"),
    "dotted_i_counts": ("vaults.blood", "            n += 2\n            chars += 1\n", "            n += 2\n"),
    "leading_space": ("vaults.blood", "            if std.text.is_whitespace(d.c) {\n                gap = n > 0", "            if std.text.is_whitespace(d.c) {\n                gap = true"),
    "delete": ("vaults.blood", "if b < 0x20 || b == 0x7F", "if b < 0x20"),
    "control": ("vaults.blood", "if vaults.text.is_control(d.c) { return .None }", ""),
    "z": ("vaults.blood", "b <= 'Z' { c += 32 }", "b < 'Z' { c += 32 }"),
    "longest": ("vaults.blood", "if chars > MAX_NAME", "if chars > MAX_NAME + 1"),
    "space_counts": ("vaults.blood", "            n += 1\n            chars += 1\n            gap = false", "            n += 1\n            gap = false"),
    "qr_not_normal": ("vaults.blood", "if !std.bytes.eq(normal[..n], bytes(name)) { fail vaults.cryp.Error.BadVaultName }", ""),
    "qr_small_hex": ("vaults.blood", "out.push_byte(std.enc.hex_digit_upper((b & 15).to_u64()) & 127)", "out.push_byte(std.enc.hex_digit_lower((b & 15).to_u64()) & 127)"),
    "offer_dot": ("vaults.blood", "if std.bytes.find_byte_opt(bytes(offer_qr), QR_SEPARATOR).is_some() { fail vaults.cryp.Error.Malformed }", ""),
    "label": ("vaults.blood", "vulti/vault-slot/tag/v1", "vulti/vault-slot/tag/v2"),
}
SHARE = {
    "none": None,
    "digest_length": ("share.blood", "store_u64_be_slice(mut held, n, p.len())", "store_u64_be_slice(mut held, n, p.len() + 1)"),
    "digest_flush": ("share.blood", "            h.update(held[..n])?\n            n = 0\n        }\n        std", "            n = 0\n        }\n        std"),
    "digest_long": ("share.blood", "            h.update(p)?\n            n = 0", "            h.update(p)?"),
    "digest_last": ("share.blood", "    h.update(held[..n])?\n}", "}"),
    "note_version": ("share.blood", "|| m[1]?.as_u64()? != 1 ", ""),
    "label": ("share.blood", "vulti/share/v1", "vulti/share/v2"),
    "own": ("share.blood", "x.open(own, sealed,", "x.open(ephemeral, sealed,"),
}
DEVICE = {
    "none": None,
    "label": ("device.blood", "vulti/device-package/v1", "vulti/device-package/v2"),
    "own": ("device.blood", "x.open(own, sealed,", "x.open(ephemeral, sealed,"),
    "retired": ("device.blood", "!e.deleted && e.retired_at == 0", "!e.deleted"),
    "seen": ("device.blood", "e.updated_at > seen", "e.updated_at >= seen"),
}
BLOB = {
    "none": None,
    "dots": ("blob.blood", ' && name != ".."', ""),
    "id": ("blob.blood", "    if is != id { fail blob.cryp.Error.Decrypt }\n", ""),
    "size": ("blob.blood", "    if size != sealed.len() - blob.cryp.XCHACHA_OVERHEAD { fail blob.cryp.Error.Decrypt }\n", ""),
    "id_capital": ("blob.blood", "(b >= 'a' && b <= 'f')", "(b >= 'a' && b <= 'g')"),
}
ALL = {"vaults": VAULTS, "share": SHARE, "device": DEVICE, "blob": BLOB}

out = Path(sys.argv[1]).resolve()
asked = sys.argv[2:] or list(ALL)
env = dict(os.environ, PATH=f"{Path.home()}/.blood/bin:{os.environ['PATH']}")
env.setdefault("VB_DIFF_CASES", "1500")
missed = 0
for a in asked:
    module, _, only = a.partition("/")
    for name, edit in ALL[module].items():
        if only and name != only: continue
        src = out / name / module
        if src.exists(): shutil.rmtree(src)
        shutil.copytree(ROOT / "blood" / module, src)
        if edit:
            f = src / edit[0]
            text = f.read_text()
            assert text.count(edit[1]) == 1, (module, name, text.count(edit[1]))
            f.write_text(text.replace(edit[1], edit[2]))
        lib = out / name / f"libvb_{module}.{'dylib' if sys.platform == 'darwin' else 'so'}"
        built = subprocess.run(["blood", "build", module, "--release", "--emit", "cdylib", "-o", str(lib)], cwd=src, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        if built.returncode:
            print(f"{module}/{name}: DOES NOT BUILD\n{built.stdout[-600:]}"); missed += 1; continue
        ran = subprocess.run(["cargo", "test", "--offline", "--locked", "--release", "-p", f"vb-{module}", "--test", module, "--", "--skip", "no_secret_is_left"],
                             cwd=ROOT, env=dict(env, **{f"VB_BLOOD_LIB_{module.upper()}": str(lib)}), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        if "test result:" not in ran.stdout:
            print(f"{module}/{name}: THE TESTS DID NOT RUN\n{ran.stdout[-600:]}"); missed += 1; continue
        by = sorted(set(re.findall(r"^    (\w+)$", ran.stdout, re.M)))
        fine = bool(ran.returncode) == bool(edit)
        missed += not fine
        print(f"{module}/{name}: {'caught by ' + ' '.join(by) if ran.returncode else 'passes'}{'' if fine else '  <-- WRONG'}", flush=True)
sys.exit(missed != 0)
