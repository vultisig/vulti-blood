#!/usr/bin/env python3
"""f16.py IN.so OUT.so     each conversion between f32 and f16 jumps to one in whole numbers (f16.S). FOR THE EMULATOR ALONE."""
import struct, sys

src, dst = sys.argv[1:]; b = bytearray(open(src, "rb").read())
phoff, = struct.unpack_from("<Q", b, 32); n, = struct.unpack_from("<H", b, 56)
load = [struct.unpack_from("<IIQQQQ", b, phoff + 56 * i) for i in range(n)]
text = [(p[3], p[2], p[5]) for p in load if p[0] == 1 and p[1] & 1]          # address, place in the file, size
def after(word):
    f = b.find(word); assert f >= 0 and b.find(word, f + 1) < 0, "not built with EMULATOR=1"
    return next(v + f + 16 - o for v, o, s in text if o <= f < o + s)
common, room = after(b"vulti f16 common"), after(b"vulti f16 room..")
def place(a): return next(o + a - v for v, o, s in text if v <= a < v + s)
def branch(op, at, to): return op | ((to - at) >> 2 & 0x3FFFFFF)
KIND = {0x0E216800: 0, 0x4E216800: 1, 0x0E217800: 2, 0x4E217800: 3, 0x1E23C000: 4, 0x1EE24000: 5}    # fcvtn, 2, fcvtl, 2, fcvt h s, fcvt s h
at, done = room, 0
for v, o, s in text:
    for a in range(v, v + s - 3, 4):
        w, = struct.unpack_from("<I", b, o + a - v); k = KIND.get(w & 0xFFFFFC00)
        if k is None or room <= a < room + 16384: continue
        what = k | (w & 31) << 8 | (w >> 5 & 31) << 16
        code = [0xA9BF7BE0,                                   # stp x0, x30, [sp, #-16]!
                0x52800000 | (what & 0xFFFF) << 5,            # movz w0, low
                0x72A00000 | (what >> 16) << 5, None,         # movk w0, high, lsl 16; bl common
                0xA8C17BE0, None]                             # ldp x0, x30, [sp], #16; b back
        code[3] = branch(0x94000000, at + 12, common); code[5] = branch(0x14000000, at + 20, a + 4)
        assert at + 24 <= room + 16384
        struct.pack_into("<6I", b, place(at), *code); struct.pack_into("<I", b, o + a - v, branch(0x14000000, a, at)); at += 24; done += 1
open(dst, "wb").write(b); print(f"f16: {done} conversions put in whole numbers")
