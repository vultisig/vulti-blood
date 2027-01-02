#!/usr/bin/env python3
"""same_code_broken.py LIBRARY NAMED FOLDER      tries same_code.py with broken copies of a linked arm64 library (NAMED: the same link with its names, release/named-cc)."""
import pathlib, re, subprocess, sys
here = pathlib.Path(__file__).parent; sys.path.insert(0, str(here)); import same_code as sc
lib, named, to = open(sys.argv[1], "rb").read(), open(sys.argv[2], "rb").read(), pathlib.Path(sys.argv[3]); to.mkdir(parents=True, exist_ok=True)
e, n = sc.Elf(lib, "lib"), sc.Elf(named, "named"); L = sc.Linked(n); is_crypto, want = sc.crypto_of(here / "cryptography.txt"); bad = 0
def off(elf, a): x = next(x for x in elf.sec if x["flags"] & 2 and x["type"] != 8 and x["addr"] <= a < x["addr"] + x["size"]); return x["off"] + a - x["addr"]
def patched(at):    # {address: byte to turn}
    out = []
    for elf, b in ((e, lib), (n, named)):
        c = bytearray(b)
        for a in at: c[off(elf, a)] ^= 1
        out.append(bytes(c))
    return out
def case(what, want, says, l, m, names=True, crypto=here / "cryptography.txt"):
    global bad; (to / "x.so").write_bytes(l); (to / "x.named").write_bytes(m)
    r = subprocess.run([sys.executable, here / "same_code.py", sys.argv[1], to / "x.so", *(["--names", sys.argv[2], to / "x.named"] if names else []), "--crypto", crypto], capture_output=True, text=True)
    ok = r.returncode == want and says in r.stdout; bad += not ok; print(f"{'ok ' if ok else 'BAD'} {what}: {r.returncode}, {r.stdout.strip().splitlines()[-1] if r.stdout else r.stderr[-300:]}")
fns = [(v, z, k) for v, z, k, t in L.syms if t == 2 and z > 64]
one = lambda p: next(x for x in fns if re.search(p, x[2]))
case("the same", 0, "SAME FILE", lib, named)
c = bytearray(lib); x = next(x for x in e.sec if x["name"] == ".comment"); c[x["off"] + 30] ^= 1
case("another compiler's name", 0, "SAME CODE AND DATA", bytes(c), named)
v, z, k = one(r"mlkem_mlkem\.ntt"); case("an instruction of ML-KEM", 1, k, *patched([v + 32]))
case("the same without the names", 1, "nothing can be said", patched([v + 32])[0], named, names=False)
case("the names of another link", 2, "not the same link", patched([v + 32])[0], named)
v, z, k = one(r"^blood\$ui_ui\."); case("an instruction of the window", 4, k, *patched([v + 32]))
# A constant: bytes without a name that one function of the cryptography alone points at, with an ADD behind its ADRP.
L.functions(); user = {}
for v, z, k in fns:
    L.seen = set(); was, L.cut = L.cut, None; L.function(v, z); L.cut = was
    for a in L.seen: user.setdefault(a, set()).add(k)
a, k = next((a, next(iter(u))) for a, u in sorted(user.items()) if L.section(a)["name"] == ".rodata" and len(u) == 1 and is_crypto.search(next(iter(u))))
case("a constant of the cryptography", 1, k, *patched([a]))
# A call that goes to another function: the first BL of a function of the cryptography, one instruction further.
for v, z, k in fns:
    if not is_crypto.search(k): continue
    at = next((i for i in range(v, v + z, 4) if n.b[off(n, i) + 3] & 0xfc == 0x94), None)
    if at: break
case("a call to another place", 1, k, *patched([at]))
(to / "none.txt").write_text("^blood\\$mlkem_\n^blood\\$no_such_module\n"); v, z, k = one(r"^blood\$ui_ui\.")
case("a list that names what is not there", 1, "no function is of", *patched([v + 32]), crypto=to / "none.txt")
sys.exit(bad != 0)
