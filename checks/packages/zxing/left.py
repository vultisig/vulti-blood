# left.py LIB PICTURES: after each picture is read, is the text, or a run of its
# pixels or of its brightness, still anywhere in the process's memory? (The caller's
# own are wiped first.) LEFT=1 keeps the caller's: the search must find those.
import ctypes as C, gc, mmap, os, sys
import numpy as np
from port import Port
q = Port(sys.argv[1]); keep = os.environ.get("LEFT"); tot = [0] * 4; n = 0
# Everything is searched in one buffer, itself not looked at, and held only turned about there:
# so the search finds neither itself nor what an earlier one left.
SIZE = 1 << 24; hold = mmap.mmap(-1, SIZE); own = C.addressof(C.c_char.from_buffer(hold)); view = np.frombuffer(hold, "u1"); mem = open("/proc/self/mem", "rb", 0)
libc = C.CDLL(None); libc.memmem.argtypes = [C.c_void_p, C.c_size_t, C.c_char_p, C.c_size_t]; libc.memmem.restype = C.c_void_p
def look(marks):
    found = [0] * len(marks)
    for l in open("/proc/self/maps").read().splitlines():
        a, z = (int(v, 16) for v in l.split()[0].split("-"))
        if "rw" not in l.split()[1] or "[v" in l: continue
        while a < z:
            if own <= a < own + SIZE: a = own + SIZE; continue
            mem.seek(a); n = min(z - a, SIZE, own - a if a < own else SIZE); n = mem.readinto(memoryview(hold)[:n])
            np.bitwise_xor(view, 0x5a, out=view)
            for k, ms in enumerate(marks):
                for m in ms:
                    r = libc.memmem(own, n, m, len(m)); found[k] += bool(r)
                    if r and os.environ.get("SAY"): print("  ", l.split()[0], l.split()[-1], hex(a + r - own), ["text", "brightness"][k])
            a += n if n == SIZE or a + n >= z or a + n == own else 4096
    return found
for f in open(sys.argv[2] + "/list").read().split()[int(sys.argv[3])::int(sys.argv[4])]:
    b = np.fromfile(f, "u1"); w, h = (int(v) for v in b[:8].view("<i4")); px = b[8:].copy(); b[:] = 0
    if w < 60 or h < 60: continue
    for k in range(6):
        if k == 0: g = px[1::4].copy(); r = q._read(0, g.ctypes.data, g.size, w, w, h, q.out.ctypes.data, q.out.size)
        else: r = q._read(k, px.ctypes.data, px.size, w, w, h, q.out.ctypes.data, q.out.size)
        if r <= 20:
            if k == 0: g[:] = 0
            continue
        # The allocator writes over a freed block's first sixteen bytes.
        texts = [(q.out[a:a + 12] ^ 0x5a).tobytes() for a in range(0, r - 12, 6) if len(set(q.out[a:a + 12].tolist())) > 5]
        runs = []
        for y in range(h // 4, 3 * h // 4, max(h // 16, 1)):
            row = px[4 * w * y:4 * w * (y + 1)].reshape(w, 4).astype("u4"); lum = ((row[:, 0] + 2 * row[:, 1] + row[:, 2]) // 4 ^ 0x5a).astype("u1")
            for s in range(0, w - 24, 24):
                if len(set(lum[s:s + 24].tolist())) > 12: runs.append(lum[s:s + 24].tobytes()); break
        if not keep:
            q.out[:] = 0
            if k == 0: g[:] = 0
        else: lumcopy = np.ascontiguousarray((((px[0::4].astype("u4") + 2 * px[1::4].astype("u4") + px[2::4])) // 4).astype("u1"))
        gc.collect(); a, c = look((texts, runs)); os.environ.get('SAY') and print(f[-9:], k, r, a, len(texts), c, len(runs)); tot = [tot[0] + len(texts), tot[1] + a, tot[2] + len(runs), tot[3] + c]; n += 1; q.out[:] = 0
    px[:] = 0
if not keep: # Texts made into codes; they are never whole in Python's memory in the clear.
    g = np.random.default_rng(1); made = [0, 0]
    for i in range(24):
        t = (g.integers(97, 123, 90).astype("u1") if i % 2 else np.frombuffer(b"0123456789ABCDEF", "u1")[g.integers(0, 16, 90)]); marks = [(t[a:a + 12] ^ 0x5a).tobytes() for a in range(0, 78, 6)]
        r = q._draw(t.ctypes.data, t.size, 3, i // 2 % 2, q.out.ctypes.data, q.out.size); assert r > 20; q.out[:] = 0; t[:] = 0; a, = look((marks,)); made[0] += len(marks); made[1] += a
    print(f"24 codes drawn: of {made[0]} pieces of their texts {made[1]} found"); tot[1] += made[1]
print(f"{n} calls with a text: of {tot[0]} pieces of the texts {tot[1]} found, of {tot[2]} runs of brightness {tot[3]} found"); sys.exit((tot[1] + tot[3] > 0) != bool(keep))
