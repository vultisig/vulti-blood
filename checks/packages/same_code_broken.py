#!/usr/bin/env python3
"""same_code_broken.py LIBRARY NAMED FOLDER      tries same_code.py with broken copies of a linked arm64 library (NAMED: the same link with its names, release/named-cc)."""
import pathlib, re, subprocess, sys
here = pathlib.Path(__file__).parent; sys.path.insert(0, str(here)); import same_code as sc
lib, named, to = open(sys.argv[1], "rb").read(), open(sys.argv[2], "rb").read(), pathlib.Path(sys.argv[3]); to.mkdir(parents=True, exist_ok=True)
e, n = sc.Elf(lib, "lib"), sc.Elf(named, "named"); L = sc.Linked(n); may = sc.may_of(here / "may-differ.txt"); bad = 0
def off(elf, a): x = next(x for x in elf.sec if x["flags"] & 2 and x["type"] != 8 and x["addr"] <= a < x["addr"] + x["size"]); return x["off"] + a - x["addr"]
def patched(at):    # {address: byte to turn}
    out = []
    for elf, b in ((e, lib), (n, named)):
        c = bytearray(b)
        for a in at: c[off(elf, a)] ^= 1
        out.append(bytes(c))
    return out
# Each against the library itself, and against the list of its sums.
made = subprocess.run([sys.executable, here / "same_code.py", "--list", sys.argv[1], sys.argv[2], "--may-differ", here / "may-differ.txt"], capture_output=True, text=True, check=True).stdout
def case(what, want, says, l, m, names=True, list_=here / "may-differ.txt", sums=None):
    global bad; (to / "x.so").write_bytes(l); (to / "x.named").write_bytes(m); (to / "sums").write_text(sums or made)
    for theirs in ([] if sums else [sys.argv[1]]) + [to / "sums"]:
        r = subprocess.run([sys.executable, here / "same_code.py", theirs, to / "x.so", *(["--names", sys.argv[2], to / "x.named"] if names else []), "--may-differ", list_], capture_output=True, text=True)
        ok = r.returncode == want and says in r.stdout; bad += not ok; print(f"{'ok ' if ok else 'BAD'} {what}{', by the list' if theirs != sys.argv[1] else ''}: {r.returncode}, {r.stdout.strip().splitlines()[-1] if r.stdout else r.stderr[-300:]}")
fns = [(v, z, k) for v, z, k, t in L.syms if t == 2 and z > 64]
one = lambda p: next(x for x in fns if re.search(p, x[2]))
case("the same", 0, "SAME FILE", lib, named)
c = bytearray(lib); x = next(x for x in e.sec if x["name"] == ".comment"); c[x["off"] + 30] ^= 1
case("another compiler's name", 0, "SAME CODE AND DATA", bytes(c), named)
v, z, k = one(r"mlkem_mlkem\.ntt"); case("an instruction of ML-KEM", 1, k, *patched([v + 32]))
case("the same without the names", 1, "nothing can be said", patched([v + 32])[0], named, names=False)
case("the names of another link", 2, "not the same link", patched([v + 32])[0], named)
v, z, k = one(r"^blood\$ui_ui\."); case("an instruction of the window", 4, k, *patched([v + 32]))
# A constant: bytes without a name that one held function alone points at, with an ADD behind its ADRP.
L.functions(); user = {}
for v, z, k in fns:
    L.seen = set(); was, L.cut = L.cut, None; L.function(v, z); L.cut = was
    for a in L.seen: user.setdefault(a, set()).add(k)
a, k = next((a, next(iter(u))) for a, u in sorted(user.items()) if L.section(a)["name"] == ".rodata" and len(u) == 1 and not may(next(iter(u))))
case("a constant", 1, k, *patched([a]))
# A call that goes to another function: the first BL of a held function, one instruction further.
for v, z, k in fns:
    if may(k): continue
    at = next((i for i in range(v, v + z, 4) if n.b[off(n, i) + 3] & 0xfc == 0x94), None)
    if at: break
case("a call to another place", 1, k, *patched([at]))
# And where a table has changed beside a drawing function: a byte of .data.rel.ro that no function points at straight. The verdict says that there is data to look at.
L.functions(); x = next(x for x in n.sec if x["name"] == ".data.rel.ro"); far = next(a for a in range(x["addr"] + 64, x["addr"] + x["size"] - 64, 8) if not any(a - 64 <= c <= a + 64 for c in L.seen) and not L.named(a))
v, z, k = one(r"^blood\$ui_ui\."); case("a table beside the window", 4, "data differs that no function here points at directly", *patched([v + 32, far]))
for what, p in (("a seal of the sync", r"^blood\$vulti_app_sync\."), ("a wipe of the runtime", r"^blood\$std\.rt\..*(wipe|volatile_zero|scrub)"), ("the clipboard in what draws", r"^blood\$ui_ui\..*([cC]lip|[pP]aste)"), ("a wipe in what draws", r"^blood\$(ui_ui|image_image)\..*([wW]ipe|[sS]ecret|[zZ]ero)")):
    v, z, k = one(p); case(what, 1, k, *patched([v + 32]))
(to / "none.txt").write_text("# nothing\n"); v, z, k = one(r"^blood\$ui_ui\.")
case("the window, where nothing may differ", 1, k, *patched([v + 32]), list_=to / "none.txt")
ls = made.splitlines(keepends=True); held = next(i for i, x in enumerate(ls) if x.startswith("held ")); v, z, k = one(r"^blood\$ui_ui\."); two = patched([v + 32])
case("a list that was cut", 2, "not as many lines", *two, sums="".join(ls[:-5]))
case("a list without one function", 1, "more", *two, sums="".join(ls[:held] + ls[held + 1:]).replace(ls[3], f"counts {ls[3].split()[1]} {int(ls[3].split()[2]) - 1}\n"))
case("a list with one function that is not here", 1, "only its name's sum", *two, sums="".join(ls[:held]) .replace(ls[3], f"counts {ls[3].split()[1]} {int(ls[3].split()[2]) + 1}\n") + "held 0123456789abcdef " + "0" * 32 + "\n" + "".join(ls[held:]))
sys.exit(bad != 0)
