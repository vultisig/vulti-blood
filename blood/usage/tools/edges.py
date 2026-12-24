#!/usr/bin/env python3
"""The rules of seam/usage.h that the vectors cannot hold (pointers, buffer
sizes), asked of a library. Prints each answer; exits 1 where the Blood
library and the header disagree other than as the header's note allows.

    python3 blood/usage/tools/edges.py [LIB]
"""
import ctypes
import os
import resource
import sys

sys.path.insert(0, os.path.dirname(__file__))
import vectors as V

path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(V.ROOT, "target", "blood", "libvb_usage.dylib")
lib, trap, msg = V.load(path)
bad = 0


def code():
    return trap() if trap is not None else 0


def check(name, got, want):
    global bad
    ok = got == want
    bad += not ok
    print("%-58s %s%s" % (name, got, "" if ok else "   WANTED %s" % (want,)))


own, on, k1 = V.buf('[["a",1798113540]]')
empty, en, k2 = V.buf("")
out = (ctypes.c_ubyte * 4096)()
outp = ctypes.cast(out, V.u8p)
null = ctypes.cast(None, V.u8p)
NOW = 1798113600

n = lib.vb_usage_add(empty, 0, own, on, NOW, outp, 4096)
want = '{"since":20811,"u":{"a":[1798113540,20811,1]},"v":1}'
check("a first use", (n, bytes(out[:max(n, 0)]).decode(), code()), (len(want), want, 0))
check("prev as (NULL, 0)", (lib.vb_usage_add(null, 0, own, on, NOW, outp, 4096), code()), (len(want), 0))
check("exact-fit buffer", (lib.vb_usage_add(empty, 0, own, on, NOW, outp, len(want)), code()), (len(want), 0))
out2 = (ctypes.c_ubyte * 4096)(*([0xEE] * 4096))
n = lib.vb_usage_add(empty, 0, own, on, NOW, ctypes.cast(out2, V.u8p), len(want) - 1)
check("one byte short, nothing written", (n, all(b == 0xEE for b in out2), code()), (V.VB_TOO_SMALL, True, 0))
check("out as (NULL, 0), a result", (lib.vb_usage_add(empty, 0, own, on, NOW, null, 0), code()), (V.VB_TOO_SMALL, 0))
nothing, nn, k3 = V.buf("[]")
check("out as (NULL, 0), no result", (lib.vb_usage_add(empty, 0, nothing, nn, NOW, null, 0), code()), (V.VB_NONE, 0))
badutf = (ctypes.c_ubyte * 3)(0x22, 0xFF, 0x22)
check("input not UTF-8", (lib.vb_usage_add(empty, 0, ctypes.cast(badutf, V.u8p), 3, NOW, outp, 4096), code()), (V.VB_NONE, 0))
check("id not UTF-8", (lib.vb_usage_entry(nothing, nn, ctypes.cast(badutf, V.u8p), 3, NOW, outp, 4096), code()), (V.VB_NONE, 0))
check("records empty (not \"[]\")", (lib.vb_usage_summary(empty, 0, NOW, outp, 4096), code()), (V.VB_NONE, 0))

# The header: a null pointer with a length is VB_NONE. Blood's entry
# wrapper refuses the call before any of our code runs: 0 and a trap.
r = (lib.vb_usage_add(null, 5, own, on, NOW, outp, 4096), code())
print("%-58s %s   (header: (%d, 0))" % ("prev as (NULL, 5)", r, V.VB_NONE))
if trap is not None:
    print("    trap message: %s" % (msg() or b"").decode("utf-8", "replace"))
    # The buffers overlap: also refused by the wrapper.
    r = (lib.vb_usage_add(empty, 0, outp, 10, NOW, outp, 4096), code())
    print("%-58s %s" % ("own and out the same buffer", r))
    print("    trap message: %s" % (msg() or b"").decode("utf-8", "replace"))
    check("and the next call is clean again", (lib.vb_usage_add(empty, 0, own, on, NOW, outp, 4096), code()), (len(want), 0))

# Memory across many calls.
case = None
import json
for l in open(os.path.join(V.ROOT, "vectors", "usage.jsonl")):
    c = json.loads(l)
    if c["op"] == "add" and c["out"] and len(c["out"]) > 100000:
        case = c
        break
if case:
    p, pn, k4 = V.buf(case["args"]["prev"])
    o, on2, k5 = V.buf(case["args"]["own"])
    big = (ctypes.c_ubyte * (1 << 20))()
    bigp = ctypes.cast(big, V.u8p)
    rss = []
    for i in range(601):
        lib.vb_usage_add(p, pn, o, on2, case["args"]["now"], bigp, 1 << 20)
        if i in (100, 600):
            rss.append(resource.getrusage(resource.RUSAGE_SELF).ru_maxrss)
    print("%-58s %d KiB" % ("peak memory growth, calls 100 to 600 of a 224 KB add", (rss[1] - rss[0]) // 1024))
sys.exit(1 if bad else 0)
