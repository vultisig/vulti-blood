"""super.py system.img OUT: the `system` partition of an Android emulator image (GPT, a `super` partition, Android's logical partitions)."""
import struct, sys
f = open(sys.argv[1], "rb")
def at(o, n): f.seek(o); return f.read(n)
h = at(512, 92); lba, num, size = struct.unpack("<QII", h[72:88])
parts = {}
for i in range(num):
    e = at(lba * 512 + i * size, size)
    if e[:16] != bytes(16): parts[e[56:128].decode("utf-16le").rstrip("\0")] = struct.unpack("<Q", e[32:40])[0] * 512
print(parts)
base = parts["super"]
m = base + 4096 + 8192                       # reserved, two geometries, the first metadata
hd = at(m, 256); magic, major, minor, hsize = struct.unpack("<IHHI", hd[:12]); assert magic == 0x414C5030
tables = [struct.unpack("<III", hd[80 + 12 * i:92 + 12 * i]) for i in range(4)]
def rows(t): o, n, s = tables[t]; return [at(m + hsize + o + i * s, s) for i in range(n)]
ext = [struct.unpack("<QIQI", e[:24]) for e in rows(1)]
for p in rows(0):
    name = p[:36].rstrip(b"\0").decode(); _, first, n = struct.unpack("<III", p[36:48]); print(name, n)
    if name in ("system", "system_a") and n:
        with open(sys.argv[2], "wb") as o:
            for sectors, kind, data, _ in ext[first:first + n]:
                assert kind == 0; f.seek(base + data * 512); left = sectors * 512
                while left: b = f.read(min(left, 1 << 24)); o.write(b); left -= len(b)
