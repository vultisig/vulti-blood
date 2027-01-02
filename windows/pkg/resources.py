#!/usr/bin/env python3
"""resources.py PROGRAM.exe ICON.ico NAME VERSION      (a release build the owner has said VULTI_REVIEWED=yes for: without the words that nobody has reviewed it)      gives a linked program its sign and what Windows says of it in a file's properties. Blood's linker lays its own
version there ("Blood"), and takes no resource of an app's: so the tables are made anew, with our manifest (vulti.manifest), in a section of their own at the end."""
import os, struct, sys
from pathlib import Path
exe, ico, name, version = sys.argv[1:]; b = bytearray(open(exe, "rb").read()); u16 = lambda o: struct.unpack_from("<H", b, o)[0]; u32 = lambda o: struct.unpack_from("<I", b, o)[0]
pe = u32(60); assert b[pe:pe + 4] == b"PE\0\0"; count, opt, size = u16(pe + 6), pe + 24, u16(pe + 20); assert u16(opt) == 0x20B
align, falign, table, rsrc = u32(opt + 32), u32(opt + 36), opt + size, opt + 112 + 16; up = lambda n, a: (n + a - 1) // a * a
sections = [(u32(table + 40 * i + 12), u32(table + 40 * i + 8), u32(table + 40 * i + 20), u32(table + 40 * i + 16)) for i in range(count)]
def at(rva):
    for va, vs, raw, rs in sections:
        if va <= rva < va + max(vs, rs): return raw + rva - va
    raise SystemExit("no such place in the program")
def leaves(base, o, path):
    for i in range(u16(base + o + 12) + u16(base + o + 14)):
        k, v = u32(base + o + 16 + 8 * i), u32(base + o + 20 + 8 * i)
        if v >> 31: yield from leaves(base, v & 0x7FFFFFFF, path + [k])
        else: yield path + [k], bytes(b[at(u32(base + v)):][:u32(base + v + 4)])
have = dict((tuple(p), d) for p, d in leaves(at(u32(rsrc)), 0, [])); manifest = [d for p, d in have.items() if p[0] == 24]; assert len(manifest) == 1
def block(key, value=b"", kind=1, inner=b""):
    head = key.encode("utf-16-le") + b"\0\0"; head += b"\0" * (-(6 + len(head)) % 4); body = head + value; body += b"\0" * (-(6 + len(body)) % 4) if inner else b""
    return struct.pack("<HHH", 6 + len(body) + len(inner), len(value) // 2 if kind else len(value), kind) + body + inner
def row(all_): return b"".join(x + b"\0" * (-len(x) % 4) for x in all_)
n = ([int(x) for x in version.split(".")] + [0, 0, 0])[:4]; hi, lo = n[0] << 16 | n[1], n[2] << 16 | n[3]
says = {"CompanyName": "The Vulti contributors", "FileDescription": name, "FileVersion": version, "InternalName": "vulti", "LegalCopyright": "The Vulti contributors", "OriginalFilename": "vulti.exe", "ProductName": name, "ProductVersion": version + ("" if (os.environ.get("VB_KIND") == "release" and os.environ.get("VULTI_REVIEWED") == "yes") else ", not reviewed by an outside cryptographer")}
strings = block("StringFileInfo", inner=block("040904b0", inner=row(block(k, (v + "\0").encode("utf-16-le")) for k, v in says.items())))
info = block("VS_VERSION_INFO", struct.pack("<13I", 0xFEEF04BD, 0x10000, hi, lo, hi, lo, 0x3F, 0, 0x40004, 1, 0, 0, 0), 0, row([strings, block("VarFileInfo", inner=block("Translation", struct.pack("<HH", 0x409, 1200), 0))]))
i = open(ico, "rb").read(); k = struct.unpack_from("<H", i, 4)[0]; entries = [struct.unpack_from("<BBBBHHII", i, 6 + 16 * j) for j in range(k)]
new = {(3, j + 1, 0): i[e[7]:e[7] + e[6]] for j, e in enumerate(entries)}
new[(14, 1, 0)] = struct.pack("<HHH", 0, 1, k) + b"".join(struct.pack("<BBBBHHIH", *e[:7], j + 1) for j, e in enumerate(entries)); new[(16, 1, 0x409)] = info; new[(24, 1, 0x409)] = Path(__file__).with_name("vulti.manifest").read_bytes()   # ours, not the linker's
# Three levels of tables, then where each lies, then what it is.
va = up(max(v + s for v, s, _, _ in sections), align); tree = {}
for (t, i_, l), d in sorted(new.items()): tree.setdefault(t, {}).setdefault(i_, {})[l] = d
places, tables = [], []
def lay(node):
    me = len(tables); tables.append((node, [])); [tables[me][1].append(lay(x) if isinstance(x, dict) else ("d", places.append(x) or len(places) - 1)) for _, x in sorted(node.items())]; return me
lay(tree); off, o = [], 0
for node, _ in tables: off.append(o); o += 16 + 8 * len(node)
first = o; o += 16 * len(places); where = []
for d in places: o = up(o, 8); where.append(o); o += len(d)
out = bytearray(o)
for (node, kids), a in zip(tables, off):
    struct.pack_into("<IIHHHH", out, a, 0, 0, 0, 0, 0, len(node))
    for j, (key, kid) in enumerate(zip(sorted(node), kids)): struct.pack_into("<II", out, a + 16 + 8 * j, key, first + 16 * kid[1] if isinstance(kid, tuple) else off[kid] | 0x80000000)
for j, d in enumerate(places): struct.pack_into("<IIII", out, first + 16 * j, va + where[j], len(d), 0, 0); out[where[j]:where[j] + len(d)] = d
head = table + 40 * count; assert head + 40 <= min(raw for _, _, raw, _ in sections if raw) and not any(b[head:head + 40]), "no room for one more section"
raw = up(len(b), falign); b += b"\0" * (raw - len(b)) + out + b"\0" * (-len(out) % falign)
for j in range(count):
    if b[table + 40 * j:table + 40 * j + 8] == b".rsrc\0\0\0": b[table + 40 * j:table + 40 * j + 8] = b".rsrc0\0\0"
struct.pack_into("<8sIIIIIIHHI", b, head, b".rsrc", len(out), va, up(len(out), falign), raw, 0, 0, 0, 0, 0x40000040); struct.pack_into("<H", b, pe + 6, count + 1)
struct.pack_into("<II", b, rsrc, va, len(out)); struct.pack_into("<I", b, opt + 56, up(va + len(out), align)); struct.pack_into("<I", b, opt + 8, u32(opt + 8) + up(len(out), falign)); struct.pack_into("<I", b, opt + 64, 0)
open(exe, "wb").write(b)
