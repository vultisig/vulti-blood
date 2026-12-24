#!/usr/bin/env python3
"""Runs vectors/usage.jsonl through a library that exports seam/usage.h.

    python3 blood/usage/tools/vectors.py [LIB] [--time]

LIB defaults to target/blood/libvb_usage.dylib (scripts/build-blood.sh).
The Rust reference (target/release/libvb_harness.dylib) can be given
instead: it has no blood_last_trap_code, and none is asked of it.

Every case goes through the C symbols with a 64 KiB buffer, grown on
VB_TOO_SMALL, and after every call to a Blood library the trap code is
read: a trap makes an export return 0, which would otherwise pass for an
empty result. Prints the matches and the first mismatches; exits 1 on any.
"""
import ctypes
import json
import os
import sys
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
VB_NONE, VB_TOO_SMALL = -1, -2

u8p = ctypes.POINTER(ctypes.c_ubyte)


def load(path):
    lib = ctypes.CDLL(path)
    sz, u64, i32 = ctypes.c_size_t, ctypes.c_uint64, ctypes.c_int32
    lib.vb_usage_add.argtypes = [u8p, sz, u8p, sz, u64, u8p, sz]
    lib.vb_usage_entry.argtypes = [u8p, sz, u8p, sz, u64, u8p, sz]
    lib.vb_usage_summary.argtypes = [u8p, sz, u64, u8p, sz]
    for f in (lib.vb_usage_add, lib.vb_usage_entry, lib.vb_usage_summary):
        f.restype = i32
    trap = getattr(lib, "blood_last_trap_code", None)
    msg = getattr(lib, "blood_last_trap_msg", None)
    if trap is not None:
        trap.restype = i32
        msg.restype = ctypes.c_char_p
    return lib, trap, msg


def buf(text):
    """A non-null pointer and a length, also for no bytes at all."""
    b = text.encode("utf-8")
    a = (ctypes.c_ubyte * max(len(b), 1)).from_buffer_copy(b or b"\0")
    return ctypes.cast(a, u8p), len(b), a


class Trap(Exception):
    pass


def call(lib, trap, msg, op, args):
    now = args["now"]
    if op == "add":
        p, pn, k1 = buf(args["prev"])
        o, on, k2 = buf(args["own"])
        f = lambda out, cap: lib.vb_usage_add(p, pn, o, on, now, out, cap)
    elif op == "entry":
        r, rn, k1 = buf(args["records"])
        i, inn, k2 = buf(args["id"])
        f = lambda out, cap: lib.vb_usage_entry(r, rn, i, inn, now, out, cap)
    elif op == "summary":
        r, rn, k1 = buf(args["records"])
        f = lambda out, cap: lib.vb_usage_summary(r, rn, now, out, cap)
    else:
        raise ValueError(op)
    cap = 64 * 1024
    while True:
        out = (ctypes.c_ubyte * cap)()
        n = f(ctypes.cast(out, u8p), cap)
        if trap is not None:
            code = trap()
            if code != 0:
                raise Trap("trap %d: %s" % (code, (msg() or b"").decode("utf-8", "replace")))
        if n == VB_TOO_SMALL and cap < 1 << 30:
            cap *= 2
            continue
        if n == VB_NONE:
            return None
        if n < 0:
            raise Trap("returned %d" % n)
        return bytes(out[:n]).decode("utf-8")


def main():
    argv = [a for a in sys.argv[1:] if not a.startswith("--")]
    path = argv[0] if argv else os.path.join(ROOT, "target", "blood", "libvb_usage.dylib")
    lib, trap, msg = load(path)
    cases = [json.loads(l) for l in open(os.path.join(ROOT, "vectors", "usage.jsonl"))]
    ok, bad, by_op = 0, [], {}
    t0 = time.perf_counter()
    for n, c in enumerate(cases, 1):
        try:
            got = call(lib, trap, msg, c["op"], c["args"])
        except Trap as e:
            got = "<%s>" % e
        by_op.setdefault(c["op"], [0, 0])[1] += 1
        if got == c["out"]:
            ok += 1
            by_op[c["op"]][0] += 1
        else:
            bad.append((n, c, got))
    took = time.perf_counter() - t0
    for n, c, got in bad[:5]:
        show = lambda s: s if s is None or len(s) < 300 else s[:300] + "... (%d bytes)" % len(s)
        print("case %d (%s) differs" % (n, c["op"]))
        print("  args: %s" % show(json.dumps(c["args"])))
        print("  want: %s" % show(c["out"]))
        print("  got:  %s" % show(got))
    print("%s: %d of %d match (%s)%s" % (
        os.path.relpath(path, ROOT), ok, len(cases),
        ", ".join("%s %d/%d" % (k, v[0], v[1]) for k, v in sorted(by_op.items())),
        ", %.2f s" % took if "--time" in sys.argv else ""))
    sys.exit(0 if not bad else 1)


if __name__ == "__main__":
    main()
