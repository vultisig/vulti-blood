#!/bin/sh
# next.sh      a copy that is wiped in the secret's place, looked for as text: `let x = all[0]; x.zeroize()` leaves the secret where it is, and no compiler refuses it.
# What it once asked the 0.0.25 compiler (the same in a loop or a `match`) the gate's own refuses by itself since 0.0.27.
# Exit 0: none is there. 1: there is one. A check of the sources alone; it proves no wipe. The first argument, a workspace, is no longer used.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
python3 - "$here" "$here/../ui_shell" "$here/../ui_keys" "$here/../helpers" <<'P'
import re, sys
# `let x = <something>[i]` alone, and x wiped in the same function: a copy is. A clone that is wiped is meant so, and a slice cannot be wiped.
import pathlib
blind = 0
for folder in sys.argv[1:]:
    for f in sorted(pathlib.Path(folder).rglob("*.blood")):
        t = f.read_text()
        for m in re.finditer(r"\blet (\w+)(?:: [^=\n]+)? = [\w.()]+\[(?![^\]\n]*\.\.)[^\]\n]+\](?=\s*(?:;|\n|\}))", t):
            rest = t[m.end():]
            end = re.search(r"\n(?:\}|(?:pub )?fn |test \")", rest)
            x = m[1]
            if re.search(rf"\b{x}(?:\.\w+)*\.(?:zeroize|wipe)\(|(?:zeroize|volatile_zero|wipe\w*)\(mut {x}\b", rest[:end.start() if end else None]):
                blind += 1; print(f"next: a copy is wiped: {f}:{t.count(chr(10), 0, m.start()) + 1}: {m[0]}")
print(f"next: {blind} copies wiped in a secret's place")
sys.exit(1 if blind else 0)
P
