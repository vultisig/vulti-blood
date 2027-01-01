"""The keyring session's code (linux/ui_shell/shell/agreed.blood, block.blood) under valgrind: no branch and no address may depend on the secret number, the
shared one, the key or the text, but for the verdict on the padding. Then copies with a leak planted, each of which must be seen.
keyring_ct.py WORK-FOLDER [ANOTHER agreed.blood]     (the pinned blood on PATH, gcc, valgrind with its headers)"""
import re, shutil, subprocess as sp, sys
from pathlib import Path
here = Path(__file__).resolve().parent; shell = here.parents[1] / "linux/ui_shell/shell"; W = Path(sys.argv[1]).resolve(); W.mkdir(parents=True, exist_ok=True)
SEAM = '''namespace vkct
fn sixteen(b: [u8], mut k: [u8; 16]) { for i in 0u64..16 { k[i] = b[i] } }
fn given(b: [u8], mut out: [u8]) -> i64 { for i in 0u64..b.len() { out[i] = b[i] }; b.len().to_i64() }
@export("vk_public") pub fn vk_public(mine: [u8], mut out: [u8]) -> i64 { given(vkct.agreed.public(mine), mut out) }
@export("vk_key") pub fn vk_key(theirs: [u8], mine: [u8], mut out: [u8]) -> i64 {
    let k: [u8; 16] = [0; 16]
    let well = vkct.agreed.key(theirs, mine, mut k)
    let _ = given(k, mut out)
    if well { 1 } else { 0 }
}
@export("vk_lock") pub fn vk_lock(key: [u8], iv: [u8], plain: [u8], mut out: [u8]) -> i64 { let k: [u8; 16] = [0; 16]; sixteen(key, mut k); given(vkct.agreed.lock(k, iv, plain), mut out) }
@export("vk_unlock") pub fn vk_unlock(key: [u8], iv: [u8], b: [u8], mut out: [u8]) -> i64 {
    let k: [u8; 16] = [0; 16]
    sixteen(key, mut k)
    if vkct.agreed.unlock(k, iv, b) is .Some(p) { given(p, mut out) } else { -1 }
}
'''
def seen(name, text, blocks):
    d = W / name; shutil.rmtree(d, ignore_errors=True); (d / "vkct").mkdir(parents=True)
    (d / "workspace.blood").write_text('Workspace { members: ["vkct"] }'); (d / "vkct/package.blood").write_text('Package { name: "vkct", version: "0.1.0", ffi: Ffi { symbols: ["vk_*"] } }'); (d / "vkct/seam.blood").write_text(SEAM)
    for f, t in (("agreed", text), ("block", blocks)):
        if t: (d / f"vkct/{f}.blood").write_text(t.replace("namespace linux_shell.agreed", "namespace vkct.agreed"))
    r = sp.run(["blood", "build", "vkct", "--release", "--emit", "staticlib", "-o", d / "vk.a"], cwd=d, capture_output=True, text=True)
    if r.returncode: sys.exit(f"{name}: it does not build\n{(r.stdout + r.stderr)[-1500:]}")
    sp.run(["gcc", "-O1", "-g", "-o", d / "ct", here / "keyring_ct.c", d / "vk.a", "-lm", "-lpthread", "-ldl"], check=True)
    out = {}      # a leak that was told loses its mark: only the unbroken code must keep them
    for part, want in (("public", 128), ("key", 1), ("lock", 48), ("unlock", 39)):
        r = sp.run(["valgrind", "-q", "--error-limit=no", "--num-callers=8", d / "ct", part], capture_output=True, text=True)
        if f"result {want} marked" not in r.stdout or (name == "as-it-is" and "marked 1" not in r.stdout): sys.exit(f"{name}, {part}: not the result, or the marks are lost: {r.stdout!r} {r.stderr[-300:]}")
        places, kind = set(), None
        for l in r.stderr.splitlines():
            if "Conditional jump" in l: kind = "branch"
            elif "Use of uninit" in l: kind = "address"
            elif kind and (m := re.search(r"at (0x[0-9A-F]+): (\S+)", l)): places.add((kind, re.sub(r"\$[0-9a-f]{20,}$", "", m[2]), m[1])); kind = None
        out[part] = places
    return out
def told(o): return "; ".join(f"{p}: " + (", ".join(f"{k} in {f}" + (f" x{n}" if n > 1 else "") for (k, f), n in sorted({(k, f): sum(1 for x in v if x[:2] == (k, f)) for k, f, _ in v}.items())) or "none") for p, v in o.items())
text = Path(sys.argv[2]).read_text() if len(sys.argv) > 2 else (shell / "agreed.blood").read_text(); blocks = None if len(sys.argv) > 2 else (shell / "block.blood").read_text()
o = seen("as-it-is", text, blocks); print("as it is ->", told(o))
if len(sys.argv) > 2: sys.exit()
bad = any(o[p] for p in ("public", "key", "lock")); print("PASS" if not bad else "FAIL", "nothing hangs on a secret in public, key and lock; in unlock the verdict alone:", len(o["unlock"]), "places")
LEAKS = [("a power is taken by its number", "key", "        product(r, chosen, mut next)\n", "        product(r, powers[four], mut next)\n"),
    ("a step is left out where the four bits are zero", "public", "        product(r, chosen, mut next)\n        r = next\n", "        if four != 0 { product(r, chosen, mut next); r = next }\n"),
    ("the prime is taken away by a branch", "key", "    for i in 0u64..16 { x[i] = std.crypto.ct_pick_u64(take, less[i], x[i]) }\n", "    if (c | over) != 0 { for i in 0u64..16 { x[i] = less[i] } }\n"),
    ("the padding's bytes are looked at up to the first wrong one", "unlock", "    for i in 0u64..16 { wrong = wrong | ((out[out.len() - 1 - i].to_u64() ^ fill) & std.crypto.ct_mask_u64(i.wrapping_sub(fill) >> 63)) }\n",
     "    for i in 0u64..16 { if i < fill && out[out.len() - 1 - i].to_u64() != fill { wrong = 1; break } }\n"),
    ("overflow is looked for in a step", "public", "@overflow(wrap)\nfn step(", "fn step(")]
for n, (what, part, a, b) in enumerate(LEAKS):
    assert text.count(a) == 1, (what, text.count(a)); x = seen(f"leak{n}", text.replace(a, b), blocks)
    more = len(x[part]) > len(o[part]); bad |= not more; print("seen  " if more else "MISSED", what, "->", part, len(o[part]), "to", len(x[part]), flush=True)
sys.exit(bool(bad))
