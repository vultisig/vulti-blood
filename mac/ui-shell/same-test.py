#!/usr/bin/env python3
"""same.py's comparison of one function, on made-up programs, anywhere: a place whose page came in a register from outside the function is the same if each
program holds the last twelve bits of that very symbol, and only then. Prints one line; exits 1 if a planted difference is not found."""
import re, struct, sys
from collections import Counter
from pathlib import Path
source = Path(__file__).with_name("same.py").read_text()
space = {}; exec(compile(source[:source.index("at = Path(sys.argv[1]);")], "same.py", "exec"), space)
Program, differs, space["total"] = space["Program"], space["differs"], Counter()

ADD = lambda low: 0x91000000 | low << 10      # add x0, x0, #low
def program(root, low, twice=False, owner=1):
    """One function of two instructions at 0x4000: it adds `low` to a page that it was given, for `_root` at `root`; `_other` is near by."""
    p = Program.__new__(Program); p.objects = {0: "f.o", 1: "root.o", 2: "else.o"}
    p.rows = sorted([(0x4000, 8, 0, "_f"), (root, 64, owner, "_root"), (root + 64, 64, 1, "_other")] + ([(root + 128, 64, 2, "_root")] if twice else []))
    p.starts = [r[0] for r in p.rows]; p.sections = [(0x4000, 8, "__TEXT,__text"), (root & ~0xFFF, 0x2000, "__DATA,__data")]; p.froms = [s[0] for s in p.sections]
    code = struct.pack("<2I", ADD(low), 0xD65F03C0); p.bytes = lambda a, n: code[a - 0x4000:a - 0x4000 + n]
    return p
class Object: d = struct.pack("<2I", ADD(0), 0xD65F03C0); off = addr = 0; kinds = {0: [(4, "_root", 8)]}

def said(a, b): return differs(a, 0x4000, b, 0x4000, 8, Object, 0)
here, there = program(0x8120, 0x128), program(0x9340, 0x348)
good = [("the same place, elsewhere in the other program", here, there)]
bad = [("a place 8 bytes on", here, program(0x9340, 0x350)), ("the symbol beside it", here, program(0x9340, 0x388)), ("wrong in the first", program(0x8120, 0x130), there),
       ("another object's symbol of the name", here, program(0x9340, 0x348, owner=2)), ("two of the name", here, program(0x9340, 0x348, twice=True))]
wrong = [n for n, a, b in good if said(a, b)] + [n for n, a, b in bad if not said(a, b)]
for n in wrong: print("same-test: NOT AS IT SHOULD BE:", n)
print(f"same-test: {len(good) + len(bad) - len(wrong)} of {len(good) + len(bad)}"); sys.exit(bool(wrong))
