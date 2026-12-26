#!/usr/bin/env python3
"""The core's exported functions as Blood functions, for a program of Blood.

  direct.py <folder of mac/*.blood>

An exported function is a root: it wires the system's randomness, threads and
libm itself, and Blood lets nobody but C call it. In these copies the C name
goes, and where a function wires one of the program's own services it says
`needs` instead, so that the program's `main` gives it. Nothing else of a line
is changed: neither what is done nor in which order.
"""
import re, sys
from pathlib import Path

# A root's layer and the service it answers.
ROOTS = {
    "key_shares.System": "key_shares.Vc", "key_shares.Os": None,
    "std.sys.Random.Live": "std.sys.Random", "std.tasks.PoolTasks": "std.tasks.Tasks",
    "picture.Libm": "picture.Libm", "picture.Libmf": "picture.Libmf",
}
PROVIDE = re.compile(r"provide \{ ([^}]*) \} \{")
changed = 0


def direct(chunk):
    """One exported function, its signature first."""
    global changed
    needs = []

    def wired(m):
        # Not at a comma inside a layer's own arguments.
        layers = re.findall(r"[^,(]+(?:\([^)]*\))?", m[1])
        left = [l.strip() for l in layers if l.strip() and l.strip() not in ROOTS]
        for l in layers:
            s = ROOTS.get(l.strip())
            if s and s not in needs: needs.append(s)
        return "provide { " + ", ".join(left) + " } {" if left else "{"

    body = PROVIDE.sub(wired, chunk)
    if needs:
        head, sign, rest = body.partition(") -> i32 {")
        if not sign: sys.exit(f"direct: no signature: {chunk[:80]}")
        body = f"{head}) -> i32 needs {{ {', '.join(needs)} }} {{{rest}"
    changed += 1
    return body


for f in sorted(Path(sys.argv[1]).glob("*.blood")):
    parts = re.split(r'^@export\("vb_mac_[a-z0-9_]*"\)\n', f.read_text(), flags=re.M)
    out = parts[0]
    for p in parts[1:]:
        # The function ends at the first brace in the first column, or on its own line.
        first = p.split("\n", 1)[0]
        end = len(first) + 1 if first.endswith("}") else p.index("\n}\n") + 3
        out += direct(p[:end]) + p[end:]
    if "@export" in out: sys.exit(f"direct: an export is left in {f}")
    f.write_text(out)
# The system's randomness may be asked from any thread (getentropy is safe there, and the
# Swift app calls the core from several): the app's own threads need it said.
rng = Path(sys.argv[1]).parent / "shares" / "rng.blood"
was = rng.read_text()
if was.count("pub extern service Os") != 1: sys.exit("direct: shares/rng.blood is another")
rng.write_text(was.replace("pub extern service Os", "pub shareable extern service Os"))
print(f"{changed} functions of the core, called as Blood")
