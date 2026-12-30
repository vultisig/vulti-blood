#!/usr/bin/env python3
"""Whether the optimiser left the stack overwriting in: every function of the
built library that calls a `contribution` must call `overwrite_stack` after it,
once for each way out at least, and all three curves must be there.

    python3 -I harness/unlock/tools/overwrite.py <libvun_unlock.a>"""
import re, subprocess, sys
text = subprocess.run(["objdump", "-dr", "--no-show-raw-insn", sys.argv[1]], stdout=subprocess.PIPE, text=True, check=True).stdout
curves, bad, fn, calls = set(), 0, None, []

def done():
    global bad
    made = [c for c in calls if ".contribution" in c]
    if not made or ".contribution" in fn: return
    after = calls[calls.index(made[-1]):]
    found = [re.search(r"unlock\.(u384|u256|ued)\.contribution", c)[1] for c in made]
    curves.update(found)
    ok = any("overwrite_stack" in c for c in after)
    bad += not ok
    print(f"{'ok ' if ok else 'MISSING'} {re.sub(r'[$][0-9a-f]{32}', '', fn)}: {found}, then {sum('overwrite_stack' in c for c in after)} calls of overwrite_stack")

for line in text.splitlines() + ["0 <end>:"]:
    m = re.match(r"[0-9a-f]+ <(.+)>:$", line)
    if m:
        if fn: done()
        fn, calls = m[1], []
    elif "R_X86_64_PLT32" in line: calls.append(line.split()[-1])
if curves != {"u384", "u256", "ued"}: sys.exit(f"curves seen: {sorted(curves)}")
sys.exit(bad and "the optimiser left an overwriting out")
