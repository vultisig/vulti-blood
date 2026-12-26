#!/usr/bin/env python3
"""The two files residue_key.c reads, from the case program's output.

  vb-mac-cases 1 1 key | residue_key.py <folder>

The share is the first whole one; it was made for the test."""
import json, struct, sys
from pathlib import Path

d, p, out = sys.stdin.buffer.read(), 0, Path(sys.argv[1])
while True:
    n = struct.unpack_from("<I", d, p)[0]; r = d[p + 4:p + 4 + n]; p += 4 + n
    if r[1:1 + r[0]] != b"key_share_from_bytes": continue
    blob = r[1 + r[0] + 5:][:struct.unpack_from("<I", r, 2 + r[0])[0]]
    try: share = json.loads(blob)["v3"]; share["sign"]["secret"], share["pq"]
    except (ValueError, KeyError, TypeError): continue
    break
ORDER = {
    "x": (48, 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFC7634D81F4372DDF581A0DB248B0A77AECEC196ACCC52973, "big"),
    "k": (32, 0xFFFFFFFF00000000FFFFFFFFFFFFFFFFBCE6FAADA7179E84F3B9CAC2FC632551, "big"),
    "root": (32, 2**252 + 27742317777372353535851937790883648493, "little"),
}
lines = []
# The middle, and the last 16 bytes: the allocator writes over the first 16 of a freed block.
pair = lambda name, b: [(name, b[8:24]), (name + ",tail", b[-16:])]
for name, text in [("x", share["secret"]), ("k", share["pq"]), ("root", share["sign"]["secret"])]:
    size, order, ends = ORDER[name]
    raw = bytes.fromhex(text) if isinstance(text, str) else bytes(text)
    v = int.from_bytes(raw, ends)
    assert len(raw) == size and v < order, name
    lines.append((f"{name},hex", (text if isinstance(text, str) else raw.hex()).encode()[-24:-8]))
    lines += pair(f"{name},big", v.to_bytes(size, "big"))
    lines += pair(f"{name},little", v.to_bytes(size, "little"))
    lines += pair(f"{name},montgomery", (v * 2 ** (8 * size) % order).to_bytes(size, "little"))
(out / "share.json").write_bytes(blob)
(out / "patterns").write_text("".join(f"{n} {b.hex()}\n" for n, b in lines))
print(f"{len(lines)} patterns")
