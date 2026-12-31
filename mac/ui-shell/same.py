#!/usr/bin/env python3
"""Is what is tested what ships? The machine code of the two programs that app.sh --driver links, function by function.
  same.py <folder of app.sh --driver, which runs this itself> [file for the functions that do not ship]
Every instruction of every function is compared. The object files say which instructions hold an address, which only the linker knows; all others have to be the
same bit for bit in both programs and in the object. Where one holds an address, what lies there has to be the same: by its object file, its name and the
place in it, or, of a text or a constant that the linker shares out, by its bytes. Fails if one function differs or if the driver is in the program that ships."""
import bisect, re, struct, sys
from collections import Counter, defaultdict
from pathlib import Path

seam = "_vulti_app_words"      # the one place where they part: who answers it
def signed(v, bits): return v - (1 << bits) if v >> (bits - 1) else v

class Program:
    def __init__(s, exe, map_):
        s.d = Path(exe).read_bytes(); s.objects = {}; s.sections = []; rows = []; part = ""; s.segments = []; at = 32
        for _ in range(struct.unpack_from("<I", s.d, 16)[0]):
            cmd, size = struct.unpack_from("<II", s.d, at)
            if cmd == 0x19: s.segments.append(struct.unpack_from("<QQQQ", s.d, at + 24))
            at += size
        for l in open(map_, errors="replace"):
            l = l.rstrip("\n")
            if l.startswith("# "): part = part if l.startswith("# Address") else l; continue
            if part.startswith("# Object") and (m := re.match(r"\[\s*(\d+)\] (.*)", l)): s.objects[int(m[1])] = re.sub(r".*/", "", m[2])
            if part.startswith("# Sections") and len(f := l.split("\t")) == 4: s.sections.append((int(f[0], 16), int(f[1], 16), f[2] + "," + f[3]))
            if part.startswith("# Symbols") and (m := re.match(r"0x(\w+)\t0x(\w+)\t\[\s*(\d+)\] (.*)", l)): rows.append((int(m[1], 16), int(m[2], 16), int(m[3]), m[4]))
        rows.sort(key=lambda r: r[0]); s.sections.sort(); s.rows = rows; s.starts = [r[0] for r in rows]; s.froms = [x[0] for x in s.sections]
    def bytes(s, a, n):
        for v, _, off, filesize in s.segments:
            if v <= a < v + filesize: return s.d[off + a - v:off + a - v + n]
        return b""
    def what(s, a):
        i = bisect.bisect_right(s.froms, a) - 1
        if i < 0 or a > s.sections[i][0] + s.sections[i][1]: return ("nowhere", a)
        where = s.sections[i][2]; i = bisect.bisect_right(s.starts, a) - 1; start, size, owner, name = s.rows[i]
        if "cstring" in where or "methname" in where: return (where, s.bytes(a, 1 << 16).split(b"\0")[0])
        if "literal" in where or re.match(r"(CIE|literal|\d+-byte)", name): return (where, a - start, s.bytes(start, size))
        return (where, s.objects[owner], name, a - start)
    def placed(s, key, low):
        """What `key` (a name, how far behind it) is, if exactly one symbol has the name and its place ends in these twelve bits; else None."""
        there = [r for r in s.rows if r[3] == key[0]] if isinstance(key[0], str) else []
        return s.what(there[0][0] + key[1]) if len(there) == 1 and there[0][0] + key[1] & 0xFFF == low else None
    def functions(s):
        """Address and size of each function by its object and name; in one object the bodies of one name in their order."""
        out = defaultdict(list); lo, size, _ = next(x for x in s.sections if x[2] == "__TEXT,__text")
        for a, n, o, name in s.rows:
            if lo <= a < lo + size and n: out[(s.objects[o], name)].append((a, n))
        return out

class Object:
    """What of an object file's code the linker fills in."""
    def __init__(s, d):
        s.d = d; at = 32; s.places = defaultdict(list); s.kinds = {}; sections = []; s.text = None
        for _ in range(struct.unpack_from("<I", d, 16)[0]):
            cmd, size = struct.unpack_from("<II", d, at)
            if cmd == 0x19:
                for k in range(struct.unpack_from("<I", d, at + 64)[0]):
                    p = at + 72 + 80 * k; name = d[p:p + 16].rstrip(b"\0"); sections.append(name)
                    if name == b"__text": s.text = (len(sections), *struct.unpack_from("<QQIIII", d, p + 32))
            if cmd == 2: symoff, nsyms, stroff, _ = struct.unpack_from("<IIII", d, at + 8)
            at += size
        if not s.text: return
        names = []; n, s.addr, _, s.off, _, reloff, nreloc = s.text
        for k in range(nsyms):
            x, type_, sect, _, value = struct.unpack_from("<IBBHQ", d, symoff + 16 * k); name = d[stroff + x:d.index(b"\0", stroff + x)].decode(); names.append(name)
            if type_ & 0x0E == 0x0E and sect == n and not type_ & 0xE0: s.places[name].append(value)
        for v in s.places.values(): v.sort()
        addend = 0
        for k in range(nreloc):
            a, info = struct.unpack_from("<iI", d, reloff + 8 * k); kind = info >> 28
            if kind == 10: addend = info & 0xFFFFFF; continue
            s.kinds.setdefault(a, []).append((kind, names[info & 0xFFFFFF] if info >> 27 & 1 else info & 0xFFFFFF, addend)); addend = 0

def differs(A, a, B, b, n, obj, at):
    """Why the two bodies differ, or None."""
    if (n % 4): return "size"
    x, y = (struct.unpack(f"<{n // 4}I", P.bytes(p, n)) for P, p in ((A, a), (B, b))); z = struct.unpack_from(f"<{n // 4}I", obj.d, obj.off + at - obj.addr)
    pages = ({}, {}); later = []
    for k in range(n // 4):
        r = obj.kinds.get(at - obj.addr + 4 * k)
        if not r:
            if not x[k] == y[k] == z[k]: return f"instruction {k}: {x[k]:x} {y[k]:x} {z[k]:x}"
            total["instructions"] += 1; continue
        kind, name, add = r[0]; total["addresses"] += 1
        if kind == 2:
            if x[k] >> 26 != y[k] >> 26: return f"instruction {k}: another kind"
            p, q = (P.what(s + 4 * k + 4 * signed(i & 0x3FFFFFF, 26)) for P, s, i in ((A, a, x[k]), (B, b, y[k])))
            if p != q and not p[2:3] == q[2:3] == (seam,): return f"instruction {k} calls {p}, {q}"
        elif kind in (3, 5, 8):
            if x[k] & 0x9F00001F != y[k] & 0x9F00001F: return f"instruction {k}: another kind of page"
            for s, i, to in ((a, x[k], pages[0]), (b, y[k], pages[1])):
                v = signed((i >> 5 & 0x7FFFF) << 2 | i >> 29 & 3, 21); to[name, add] = ((s + 4 * k & ~0xFFF) + (v << 12)) if i >> 31 else s + 4 * k + v
        elif kind in (4, 6, 9): later.append((k, (name, add)))
        else: return f"instruction {k}: an address of kind {kind}"
    for k, key in later:
        i, j = x[k], y[k]
        if i & ~(0xFFF << 10) != j & ~(0xFFF << 10): return f"instruction {k}: another kind of place"
        scale = 4 if i & 0x3F800000 == 0x3D800000 else i >> 30 if i & 0x3B000000 == 0x39000000 else 0
        if key not in pages[0]:
            # The page came in a register, from the block's caller. The place itself is known by its name: the instruction has to hold its last twelve bits,
            # in both programs, each by its own map.
            p, q = (P.placed(key, (w >> 10 & 0xFFF) << scale) for P, w in ((A, i), (B, j)))
            if not p or p != q: return f"instruction {k}: a place without its page, {key[0]}: {p}, {q}"
            continue
        p, q = (P.what(g[key] + ((w >> 10 & 0xFFF) << scale)) for P, g, w in ((A, pages[0], i), (B, pages[1], j)))
        if p != q: return f"instruction {k} names {p}, {q}"

at = Path(sys.argv[1]); A, B = Program(at / "vulti-ui", at / "map"), Program(at / "vulti-ui-driver", at / "map.driver"); FA, FB = A.functions(), B.functions()
objects = {}; total = Counter()
def object_of(name):
    if name not in objects:
        m = re.fullmatch(r"(.*\.a)\((.*)\)", name); f = at / "objects" / (m[1] if m else name); objects[name] = None
        if m and f.exists():
            d = f.read_bytes(); p = 8
            while p < len(d):
                h = d[p:p + 60]; size = int(h[48:58]); n = h[:16].decode().strip(); skip = 0
                if n.startswith("#1/"): skip = int(n[3:]); n = d[p + 60:p + 60 + skip].rstrip(b"\0").decode()
                if n == m[2]: objects[name] = Object(d[p + 60 + skip:p + 60 + size])
                p += 60 + size + size % 2
        elif f.exists(): objects[name] = Object(f.read_bytes())
    return objects[name]
same, bad, apart = 0, [], []
for k, v in FA.items():
    if k[1] == seam: continue
    # The program that ships has these besides (no_dumps_apple.c): no crash file. The one with the driver keeps its crash files.
    if k[1].startswith("_vulti_no_dumps"): continue
    w = FB.get(k, []); o = object_of(k[0])
    if len(v) != len(w): bad.append((k, f"{len(v)} bodies, {len(w)} in the one with the driver")); continue
    for (a, n), (b, m), p in zip(v, w, o.places[k[1]] if o and len(o.places[k[1]]) == len(v) else [None] * len(v)):
        why = "size" if n != m else "" if p is not None else "no object"
        if why == "no object" and A.bytes(a, n) == B.bytes(b, n): apart.append(k); continue
        why = why or differs(A, a, B, b, n, o, p)
        if why: bad.append((k, why))
        else: same += 1
count = lambda f: sum(len(v) for k, v in f.items() if k[1] != seam)
size = lambda f: sum(n for k, v in f.items() if k[1] != seam for _, n in v)
gone = [k for k in FB if k[1] != seam and k not in FA]
print(f"functions: {count(FA)} in the program that ships, {count(FB)} in the one with the driver; from {len({k[0] for k in FA})} and {len({k[0] for k in FB})} object files")
print(f"the same in both: {same + len(apart)}, with {total['instructions']} instructions that are the object's own bit for bit and {total['addresses']} that hold the address of the same thing" + (f"; {len(apart)} of them, of no object kept, byte for byte" if apart else ""))
print(f"not the same: {len(bad)}")
print(f"in the one with the driver alone: {sum(len(FB[k]) for k in gone)} functions, {size(FB) - size(FA)} bytes")
print(f"who answers {seam}: {[k[0] for k in FA if k[1] == seam]} {[k[0] for k in FB if k[1] == seam]}")
for k, why in bad[:40]: print("  NOT THE SAME", *k, why)
fail = bool(bad) or not same or sum(k[1] == seam for k in FA) != 1
if any(k[1] == "_vulti_app_driver" for k in FA) or b"walk FOLDER SCRIPT" in A.d: fail = True; print("  THE DRIVER IS IN THE PROGRAM THAT SHIPS")
if len(sys.argv) > 2:
    with open(sys.argv[2], "w") as f:
        for k in sorted(gone, key=lambda k: -sum(n for _, n in FB[k])): f.write(f"{sum(n for _, n in FB[k])}\t{re.sub(r'[$][0-9a-f]{32}$', '', k[1])}\n")
sys.exit(fail)
