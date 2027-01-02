#!/usr/bin/env python3
"""same_code.py THEIRS OURS [--names THEIRS.named OURS.named] [--crypto FILE]      is OURS the library that THEIRS is, machine code for machine code?

THEIRS: the library the Linux release build made. OURS: the same commit's, made elsewhere (a Mac). Two shared arm64 libraries, or two archives (.a) for either processor.
It says the first of these that is true, and ends with that number:
  0  SAME FILE: every byte.
  0  SAME CODE AND DATA: every section that a phone loads, byte for byte; what differs is named. That is `.comment`, where clang writes its own name: the NDK's Mac build
     calls itself another than its Linux build of the same sources. No phone loads it.
  4  THE CRYPTOGRAPHY IS THE SAME, other code is not: every function of --crypto's modules has the same instructions and points at the same things. The others are listed.
     It is not green: who answers for the cryptography reads the list first.
  1  DIFFERENT: a function of the cryptography differs, is missing, or is there once more. Also where nothing can be said (2: a file that cannot be read).
For two shared libraries the third needs --names: the same links with their functions' names left in (release/named-cc); each is first held against its library.

A function is compared by its instructions. Where one holds an address (a call, a page, a page's offset), the address is taken out and what lies there is compared: a function or
an object by its name and the distance into it, other bytes by their content up to the next thing that has a name or is pointed at. What cannot be told apart this way counts as
different, never as the same. Needs Python alone: no tool of the machine it runs on has a say."""
import bisect, hashlib, re, struct, sys

AARCH64, ARM = 183, 40
def sha(b): return hashlib.sha256(b).hexdigest()
class Bad(Exception): pass


class Elf:
    """Sections, symbols and relocations of a little-endian ELF, 32 or 64 bits."""
    def __init__(s, b, name):
        s.b, s.name = b, name
        if b[:4] != b"\x7fELF" or b[5] != 1: raise Bad(f"{name}: no little-endian ELF")
        s.wide = b[4] == 2; s.machine = struct.unpack_from("<H", b, 18)[0]; s.kind = struct.unpack_from("<H", b, 16)[0]
        off, = struct.unpack_from("<Q" if s.wide else "<I", b, 40 if s.wide else 32)
        size, n, at = struct.unpack_from("<HHH", b, 58 if s.wide else 46)
        s.sec = []
        for i in range(n):
            f = struct.unpack_from("<IIQQQQIIQQ" if s.wide else "<IIIIIIIIII", b, off + i * size)
            s.sec.append(dict(zip(("name", "type", "flags", "addr", "off", "size", "link", "info", "align", "ent"), f)))
        if at >= len(s.sec): raise Bad(f"{name}: no names of sections")
        for x in s.sec: x["name"] = s.text(s.sec[at], x["name"])
        s.syms = {}
    def text(s, sec, at): e = s.b.index(b"\0", sec["off"] + at); return s.b[sec["off"] + at:e].decode("utf-8", "replace")
    def data(s, x): return b"" if x["type"] == 8 else s.b[x["off"]:x["off"] + x["size"]]
    def symbols(s, i):
        if i not in s.syms:
            x, out = s.sec[i], []
            for at in range(x["off"], x["off"] + x["size"], x["ent"] or 1):
                if s.wide: n, info, _, sec, val, size = struct.unpack_from("<IBBHQQ", s.b, at)
                else: n, val, size, info, _, sec = struct.unpack_from("<IIIBBH", s.b, at)
                out.append((s.text(s.sec[x["link"]], n), info & 15, sec, val, size))
            s.syms[i] = out
        return s.syms[i]
    def relocs(s, x):
        out = []
        for at in range(x["off"], x["off"] + x["size"], x["ent"] or 1):
            if s.wide: o, info, add = struct.unpack_from("<QQq", s.b, at); out.append((o, info & 0xffffffff, info >> 32, add))
            elif x["type"] == 4: o, info, add = struct.unpack_from("<IIi", s.b, at); out.append((o, info & 255, info >> 8, add))
            else: o, info = struct.unpack_from("<II", s.b, at); out.append((o, info & 255, info >> 8, 0))
        return out
    def loaded(s): return {x["name"]: (x["addr"], x["size"], x["type"], x["flags"], sha(s.data(x))) for x in s.sec if x["flags"] & 2}


def members(b, name):
    """The files of an archive, in their order; a name that is there twice is told apart."""
    at, long, out, seen = 8, b"", [], {}
    while at + 60 <= len(b):
        n, size = b[at:at + 16].decode().rstrip(), int(b[at + 48:at + 58]); body = b[at + 60:at + 60 + size]; at += 60 + size + (size & 1)
        if n in ("/", "/SYM64/") or n.startswith("__.SYMDEF"): continue
        if n == "//": long = body; continue
        if n.startswith("#1/"): k = int(n[3:]); n, body = body[:k].rstrip(b"\0").decode(), body[k:]
        elif re.fullmatch(r"/\d+", n): n = long[int(n[1:]):].split(b"\n")[0].decode().rstrip("/")
        else: n = n.rstrip("/")
        seen[n] = seen.get(n, 0) + 1; out.append((n if seen[n] == 1 else f"{n}#{seen[n]}", body))
    return out


def put(out, name, what):
    while name in out: name += "'"
    out[name] = what


def object_functions(e):
    """An object that is not linked: the bytes of each function, which have no address in them yet, and its relocations by name."""
    table = next((i for i, x in enumerate(e.sec) if x["type"] == 2), None); out = {}
    if table is None: return out
    syms = e.symbols(table); fix = {}
    for x in e.sec:
        if x["type"] in (4, 9): fix.setdefault(x["info"], []).extend(e.relocs(x))
    def what(i, add):
        n, kind, sec, val, _ = syms[i]
        if n and not n.startswith(".L"): return f"{n}+{add}"
        # A section or a label of the compiler's own, whose number means nothing: what lies there, with its own relocations.
        x = e.sec[sec]; rest = e.data(x); r = sorted((o, t, syms[j][0], a) for o, t, j, a in fix.get(sec, []))
        return f"{x['name']}:{x['flags']}:{x['size']}:{sha(rest)}:{sha(repr(r).encode())}+{val + add}"
    for n, kind, sec, val, size in syms:
        if kind != 2 or not 0 < sec < 0xff00: continue
        x = e.sec[sec]; at = val & ~1 if e.machine == ARM else val
        r = sorted((o - at, t, what(i, a)) for o, t, i, a in fix.get(sec, []) if at <= o < at + size)
        put(out, n, sha(e.data(x)[at:at + size] + repr(r).encode()))
    return out


class Linked:
    """A linked arm64 library with its names."""
    def __init__(s, e):
        s.e = e; s.sec = sorted((x for x in e.sec if x["flags"] & 2 and not x["flags"] & 0x400), key=lambda x: x["addr"]); s.at = [x["addr"] for x in s.sec]
        table = next((i for i, x in enumerate(e.sec) if x["type"] == 2), None)
        if table is None: raise Bad(f"{e.name}: no names in it")
        # A mapping symbol ($x, $d) names nothing.
        s.syms = sorted((v, z, n, k) for n, k, c, v, z in e.symbols(table) if 0 < c < 0xff00 and k in (0, 1, 2) and n and not re.match(r"\$[xd](\.|$)", n))
        s.moved = {x[0] for x in s.syms if x[2].startswith("__CortexA53843419_")}; s.syms = [x for x in s.syms if x[0] not in s.moved]
        s.val = [x[0] for x in s.syms]; s.slots = {}; s.plt = {}; s.seen = set(); s.cut = None
        by = {x["name"]: x for x in e.sec}; dyn = next((i for i, x in enumerate(e.sec) if x["type"] == 11), None)
        names = e.symbols(dyn) if dyn is not None else []
        for x in e.sec:
            if x["type"] == 4: s.slots.update({o: (t, names[i][0] if i else "", a) for o, t, i, a in e.relocs(x)})
        if ".rela.plt" in by and ".plt" in by:
            for k, (o, t, i, a) in enumerate(e.relocs(by[".rela.plt"])): s.plt[by[".plt"]["addr"] + 32 + 16 * k] = names[i][0]
    def section(s, a):
        i = bisect.bisect_right(s.at, a) - 1
        return s.sec[i] if i >= 0 and a < s.sec[i]["addr"] + max(s.sec[i]["size"], 1) else None
    def named(s, a):
        i = bisect.bisect_right(s.val, a) - 1
        while i >= 0 and s.val[i] > a - 0x400000:
            v, z, n, k = s.syms[i]
            if v <= a < v + max(z, 1): return sorted(f"{y[2]}+{a - v}" for y in s.syms[bisect.bisect_left(s.val, v):bisect.bisect_right(s.val, v)] if y[1] == z)[0]
            if z: return None
            i -= 1
    def what(s, a, deep=0):
        if a in s.plt: return "call of " + s.plt[a]
        x = s.section(a)
        if x is None: return f"nowhere {a:#x}"
        if x["name"].startswith(".got") and deep < 3:
            if a in s.slots: t, n, add = s.slots[a]; return f"slot {t} {n}" if n else f"slot {t} -> {s.what(add, deep + 1)}"
            v, = struct.unpack_from("<Q", s.e.b, x["off"] + a - x["addr"]); return "slot -> " + s.what(v, deep + 1)
        n = s.named(a)
        if n: return n
        if x["type"] == 8: return f"unnamed in {x['name']} +{a - x['addr']:#x}"
        if s.cut is None: s.seen.add(a); return ""
        i = bisect.bisect_right(s.cut, a); end = min(s.cut[i] if i < len(s.cut) else 1 << 62, x["addr"] + x["size"])
        b = s.e.b[x["off"] + a - x["addr"]:x["off"] + end - x["addr"]]
        return f"bytes of {x['name']} {sha(b.rstrip(bytes(1)) if x['flags'] & 0x20 else b)}"
    def function(s, a, size):
        """Its instructions without the addresses in them, and beside them what each points at."""
        x = s.section(a); b = s.e.b[x["off"] + a - x["addr"]:x["off"] + a - x["addr"] + size]; code, points, page = [], [], {}
        def whole(r):
            if r in page and not page[r][1]: points.append((page[r][2], f"page of {s.section(page[r][0]) and s.section(page[r][0])['name']} {page[r][0]:#x}"))
        for k in range(0, len(b) - 3, 4):
            def signed(v, n): return v - (1 << n) if v >> (n - 1) else v
            w, = struct.unpack_from("<I", b, k); pc = a + k
            if w & 0xfc000000 == 0x14000000 and pc + 4 * signed(w & 0x3ffffff, 26) in s.moved:
                # The linker moved this load or store out of the function (Cortex-A53's erratum 843419), which hangs on the function's address alone: it is read as if here.
                v = pc + 4 * signed(w & 0x3ffffff, 26); x = s.section(v); w, back = struct.unpack_from("<II", s.e.b, x["off"] + v - x["addr"])
                if back & 0xfc000000 != 0x14000000 or v + 4 + 4 * signed(back & 0x3ffffff, 26) != pc + 4: points.append((k, f"a patch that does not come back {v:#x}"))
            rd, rn = w & 31, w >> 5 & 31
            if w & 0x7c000000 == 0x14000000:                                     # B, BL
                t = pc + 4 * signed(w & 0x3ffffff, 26)
                if not a <= t < a + size: points.append((k, s.what(t))); w &= 0xfc000000
            elif w & 0xff000010 == 0x54000000 or w & 0x7e000000 == 0x34000000 or w & 0x3b000000 == 0x18000000:       # B.cond, CBZ, LDR literal
                t = pc + 4 * signed(w >> 5 & 0x7ffff, 19)
                if not a <= t < a + size: points.append((k, s.what(t))); w &= ~(0x7ffff << 5)
            elif w & 0x7e000000 == 0x36000000:                                   # TBZ
                t = pc + 4 * signed(w >> 5 & 0x3fff, 14)
                if not a <= t < a + size: points.append((k, s.what(t))); w &= ~(0x3fff << 5)
            elif w & 0x1f000000 == 0x10000000:                                   # ADR, ADRP
                v = signed((w >> 5 & 0x7ffff) << 2 | w >> 29 & 3, 21)
                if w >> 31: whole(rd); page[rd] = [(pc & ~0xfff) + (v << 12), False, k]; w &= 0x9f00001f; code.append(w); continue
                if not a <= pc + v < a + size: points.append((k, s.what(pc + v))); w &= 0x9f00001f
            elif rn in page and w & 0xffc00000 == 0x91000000:                    # ADD Xd, Xn, #lo12
                points.append((k, s.what(page[rn][0] + (w >> 10 & 0xfff)))); page[rn][1] = True; w &= ~(0xfff << 10)
            elif rn in page and w & 0x3b000000 == 0x39000000:                    # LDR, STR with an offset
                scale = w >> 30 | (4 if w & 0x04800000 == 0x04800000 and not w >> 30 else 0)
                points.append((k, s.what(page[rn][0] + ((w >> 10 & 0xfff) << scale)))); page[rn][1] = True; w &= ~(0xfff << 10)
                if w & 0x04c00000 in (0, 0x04000000, 0x04800000): code.append(w); continue      # a store changes no general register
                if w & 0x04000000: code.append(w); continue                       # nor does a load into a vector register
            # Whatever else writes the register ends what was known of it: here every instruction whose lowest five bits name it.
            if rd in page: whole(rd); del page[rd]
            code.append(w)
        for r in list(page): whole(r)
        return code, sorted(points)
    def functions(s):
        todo = sorted({(v, z, n) for v, z, n, k in s.syms if k == 2 and z})
        for v, z, n in todo: s.function(v, z)                                     # once, to learn what is pointed at
        s.cut = sorted(s.seen | set(s.val)); out = {}
        for v, z, n in todo: put(out, n, sha(repr(s.function(v, z)).encode()))
        return out


def crypto_of(path):
    want = [l.split("#")[0].strip() for l in open(path)]; want = [l for l in want if l]
    if not want: raise Bad(f"{path}: names nothing")
    return re.compile("|".join(f"(?:{w.removeprefix('? ')})" for w in want)), want


def main(argv):
    names, crypto, files = None, None, []
    while argv:
        a = argv.pop(0)
        if a == "--names": names = [argv.pop(0), argv.pop(0)]
        elif a == "--crypto": crypto = argv.pop(0)
        else: files.append(a)
    if len(files) != 2: print(__doc__); return 2
    a, b = (open(f, "rb").read() for f in files)
    for f, x in zip(files, (a, b)): print(f"{sha(x)}  {len(x):>11,}  {f}")
    if a == b: print("SAME FILE: every byte"); return 0
    archive = a[:8] == b"!<arch>\n"
    if archive != (b[:8] == b"!<arch>\n"): raise Bad("one is an archive, the other is not")
    if archive:
        m, n = members(a, files[0]), members(b, files[1]); ea, eb = [[(k, Elf(x, k)) for k, x in y if x[:4] == b"\x7fELF"] for y in (m, n)]
        odd = [k for (k, x), (j, y) in zip(ea, eb) if k != j or x.machine != y.machine or [(s["name"], s["flags"], x.data(s)) for s in x.sec if s["name"] != ".comment"] != [(s["name"], s["flags"], y.data(s)) for s in y.sec if s["name"] != ".comment"]]
        if len(ea) == len(eb) == len(m) == len(n) and not odd: print(f"SAME CODE AND DATA: {len(ea)} objects, all but .comment, where the compiler writes its name"); return 0
        fa, fb = {}, {}
        for side, out in ((ea, fa), (eb, fb)):
            for k, e in side:
                for f, h in object_functions(e).items(): put(out, f, h)
    else:
        ea, eb = Elf(a, files[0]), Elf(b, files[1])
        if ea.machine != eb.machine: raise Bad("two processors")
        la, lb = ea.loaded(), eb.loaded(); odd = sorted(k for k in set(la) | set(lb) if la.get(k) != lb.get(k))
        if not odd and la: print(f"SAME CODE AND DATA: {len(la)} loaded sections; not the same: {', '.join(x['name'] for x, y in zip(ea.sec, eb.sec) if not x['flags'] & 2 and ea.data(x) != eb.data(y)) or 'the tables around them'}"); return 0
        print("sections that differ: " + ", ".join(odd))
        if not names: print("DIFFERENT: and without --names nothing can be said of the cryptography"); return 1
        if ea.machine != AARCH64: raise Bad("a linked library can be compared for arm64 alone")
        na, nb = (Elf(open(f, "rb").read(), f) for f in names)
        for n, l, f in ((na, la, names[0]), (nb, lb, names[1])):
            if n.loaded() != l: raise Bad(f"{f} is not the same link as its library")
        fa, fb = Linked(na).functions(), Linked(nb).functions()
    missing, more = sorted(set(fa) - set(fb)), sorted(set(fb) - set(fa)); differ = sorted(k for k in set(fa) & set(fb) if fa[k] != fb[k])
    print(f"{len(fa):,} functions and {len(fb):,}: {len(differ):,} differ, {len(missing):,} missing, {len(more):,} more")
    if not crypto: print("DIFFERENT: and --crypto was not given"); return 1
    is_crypto, want = crypto_of(crypto); all_ = set(fa) | set(fb)
    for w in want:
        # A module that no function is of would be green for nothing.
        if any(re.search(w.removeprefix("? "), k) for k in all_): continue
        if w.startswith("? "): print(f"no function is of {w[2:]}"); continue
        print(f"DIFFERENT: no function is of {w} ({crypto}): the list is not this library's"); return 1
    bad = [(w, k) for w, l in (("differs", differ), ("missing", missing), ("more", more)) for k in l if is_crypto.search(k)]
    n = sum(1 for k in fa if is_crypto.search(k))
    for w, k in bad: print(f"  {w}: {k}")
    if bad: print(f"DIFFERENT: {len(bad):,} functions of the cryptography, of {n:,}"); return 1
    for w, l in (("differs", differ), ("missing", missing), ("more", more)):
        for k in l: print(f"  not cryptography, {w}: {k}")
    print(f"THE CRYPTOGRAPHY IS THE SAME, {n:,} functions; other code is not: {len(differ) + len(missing) + len(more):,}"); return 4


if __name__ == "__main__":
    try: sys.exit(main(sys.argv[1:]))
    except (Bad, OSError, struct.error, IndexError, ValueError) as e: print(f"DIFFERENT: cannot be read: {e!r}"); sys.exit(2)
