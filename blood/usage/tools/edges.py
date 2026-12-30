#!/usr/bin/env python3
"""The rules of seam/usage.h that the vectors cannot hold (pointers, buffer
sizes, traps, memory across calls), asked of a library. Prints each
answer; exits 1 where the library and the header disagree.

    python3 blood/usage/tools/edges.py [LIB]

The vectors and the random comparison with the reference are the Rust
harness's (harness/usage/tests); this only covers what a safe caller cannot ask.
"""
import ctypes
import json
import os
import resource
import struct
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
VB_NONE, VB_TOO_SMALL = -1, -2
u8p = ctypes.POINTER(ctypes.c_ubyte)

path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "target", "blood", "libvb_usage.dylib")
lib = ctypes.CDLL(path)
lib.vb_usage_add.argtypes = [u8p, ctypes.c_size_t, u8p, ctypes.c_size_t, ctypes.c_uint64, u8p, ctypes.c_size_t]
lib.vb_usage_entry.argtypes = lib.vb_usage_add.argtypes
lib.vb_usage_summary.argtypes = [u8p, ctypes.c_size_t, ctypes.c_uint64, u8p, ctypes.c_size_t]
for f in (lib.vb_usage_add, lib.vb_usage_entry, lib.vb_usage_summary):
    f.restype = ctypes.c_int32
try:
    trap = lib.blood_last_trap_code
    trap.restype = ctypes.c_int32
    msg = lib.blood_last_trap_msg
    msg.restype = ctypes.c_char_p
except AttributeError:
    trap = msg = None
bad = 0


def buf(b):
    a = (ctypes.c_ubyte * max(len(b), 1))(*b)
    return ctypes.cast(a, u8p), len(b), a


def own_frame(uses):
    out = struct.pack("<I", len(uses))
    for ident, t in uses:
        out += struct.pack("<QI", t, len(ident)) + ident
    return out


def code():
    return trap() if trap is not None else 0


def check(name, got, want):
    global bad
    ok = got == want
    bad += not ok
    print("%-58s %s%s" % (name, got, "" if ok else "   WANTED %s" % (want,)))


NOW = 1798113600
own, on, k1 = buf(own_frame([(b"a", NOW - 60)]))
empty, en, k2 = buf(b"")
out = (ctypes.c_ubyte * 4096)()
outp = ctypes.cast(out, u8p)
null = ctypes.cast(None, u8p)

n = lib.vb_usage_add(empty, 0, own, on, NOW, outp, 4096)
want = b'{"since":20811,"u":{"a":[1798113540,20811,1]},"v":1}'
check("a first use", (n, bytes(out[:max(n, 0)]), code()), (len(want), want, 0))
check("prev as (NULL, 0)", (lib.vb_usage_add(null, 0, own, on, NOW, outp, 4096), code()), (len(want), 0))
check("exact-fit buffer", (lib.vb_usage_add(empty, 0, own, on, NOW, outp, len(want)), code()), (len(want), 0))
out2 = (ctypes.c_ubyte * 4096)(*([0xEE] * 4096))
n = lib.vb_usage_add(empty, 0, own, on, NOW, ctypes.cast(out2, u8p), len(want) - 1)
check("one byte short, nothing written", (n, all(b == 0xEE for b in out2), code()), (VB_TOO_SMALL, True, 0))
check("out as (NULL, 0), a result", (lib.vb_usage_add(empty, 0, own, on, NOW, null, 0), code()), (VB_TOO_SMALL, 0))
nothing, nn, k3 = buf(own_frame([]))
check("out as (NULL, 0), no result", (lib.vb_usage_add(empty, 0, nothing, nn, NOW, null, 0), code()), (VB_NONE, 0))
badid, bn, k4 = buf(own_frame([(b"\xff", NOW - 60)]))
check("an own id not UTF-8", (lib.vb_usage_add(empty, 0, badid, bn, NOW, outp, 4096), code()), (VB_NONE, 0))
ff, fn, k5 = buf(b"\xff")
check("an entry id not UTF-8", (lib.vb_usage_entry(nothing, nn, ff, fn, NOW, outp, 4096), code()), (VB_NONE, 0))
check("records empty (no count)", (lib.vb_usage_summary(empty, 0, NOW, outp, 4096), code()), (VB_NONE, 0))
check("no records", (lib.vb_usage_summary(nothing, nn, NOW, outp, 4096), bytes(out[:13]), code()), (13, bytes(13), 0))

if trap is not None:
    # The caller's errors: a Blood library's entry wrapper refuses the
    # call before any of the port runs: 0 and a trap.
    r = (lib.vb_usage_add(null, 5, own, on, NOW, outp, 4096), code() != 0)
    check("prev as (NULL, 5): 0 and a trap", r, (0, True))
    print("    trap message: %s" % (msg() or b"").decode("utf-8", "replace"))
    r = (lib.vb_usage_add(empty, 0, outp, 10, NOW, outp, 4096), code() != 0)
    check("own and out the same buffer: 0 and a trap", r, (0, True))
    print("    trap message: %s" % (msg() or b"").decode("utf-8", "replace"))
    check("and the next call is clean again", (lib.vb_usage_add(empty, 0, own, on, NOW, outp, 4096), code()), (len(want), 0))

# Memory across many calls of a large add.
case = None
for line in open(os.path.join(ROOT, "vectors", "usage.jsonl")):
    c = json.loads(line)
    if c["op"] == "add" and c["out"] and len(c["out"]) > 200000:
        case = c
        break
if case:
    p, pn, k6 = buf(bytes.fromhex(case["a"]))
    o, on2, k7 = buf(bytes.fromhex(case["b"]))
    big = (ctypes.c_ubyte * (1 << 20))()
    bigp = ctypes.cast(big, u8p)
    rss = []
    for i in range(601):
        lib.vb_usage_add(p, pn, o, on2, case["now"], bigp, 1 << 20)
        if i in (100, 600):
            rss.append(resource.getrusage(resource.RUSAGE_SELF).ru_maxrss)
    print("%-58s %d KiB" % ("peak memory growth, calls 100 to 600 of a large add", (rss[1] - rss[0]) // 1024))
sys.exit(1 if bad else 0)
