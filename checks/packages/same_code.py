#!/usr/bin/env python3
"""same_code.py THEIRS OURS [--names THEIRS.named OURS.named] [--may-differ FILE]      is OURS the library that THEIRS is, machine code for machine code?
same_code.py --list LIBRARY [NAMED] --may-differ FILE      writes what is needed of THEIRS for that: a text of sums, which stands for it as THEIRS (then --names - OURS.named).

THEIRS: the library the Linux release build made. OURS: the same commit's, made elsewhere (a Mac). Two shared arm64 libraries, or two archives (.a) for either processor.
It says the first of these that is true, and ends with that number:
  0  SAME FILE: every byte.
  0  SAME CODE AND DATA: every section that a phone loads, byte for byte; what differs is named. That is `.comment`, where clang writes its own name: the NDK's Mac build
     calls itself another than its Linux build of the same sources. No phone loads it.
  4  WHAT IS HELD IS THE SAME, other code is not: every function has the same instructions and points at the same things, but for some that --may-differ names, which are
     listed. It is not green: who answers for the cryptography reads the list first.
  1  DIFFERENT: a function that --may-differ does not name differs, is missing, or is there once more. Also where nothing can be said (2: a file that cannot be read).
For two shared libraries the third needs --names: the same links with their functions' names left in (release/named-cc); each is first held against its library.

A function is compared by its instructions. Where one holds an address (a call, a page, a page's offset), the address is taken out and what lies there is compared: a function or
an object by its name and the distance into it, other bytes by their content up to the next thing that has a name or is pointed at. What cannot be told apart this way counts as
different, never as the same. Needs Python alone: no tool of the machine it runs on has a say."""
import bisect, hashlib, re, struct, sys

LIST = "same_code list 1"
# In a list a function has no name, only the name's sum; an address or a size is not in it either.
def short(name): return hashlib.sha256(name.encode()).hexdigest()[:16]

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


def may_of(path):
    """What may differ: nothing, if the file names nothing or there is none."""
    want = [l.strip() for l in open(path)] if path else []; want = [re.compile(l) for l in want if l and not l.startswith("#")]
    return lambda name: any(w.search(name) for w in want)


def taken(b, name, named=None):
    """What is compared of a library: its sum, its kind, its sections, its functions (None: a linked library without its names)."""
    out = {"sum": sha(b), "size": len(b)}
    if b[:8] == b"!<arch>\n":
        every = members(b, name); es = [(k, Elf(x, k)) for k, x in every if x[:4] == b"\x7fELF"]; out["kind"] = "archive"
        if len(es) != len(every): raise Bad(f"{name}: not only objects in it")
        # One sum for each object, over its sections with their names, kinds and bytes: that one is missing or is there once more is a difference too.
        out["sections"] = {k: sha(repr([(e.machine, x["name"], x["type"], x["flags"], sha(e.data(x))) for x in e.sec if x["name"] not in (".comment", ".shstrtab")]).encode()) for k, e in es}
        out["functions"] = {}
        for k, e in es:
            for f, h in object_functions(e).items(): put(out["functions"], f, h)
        return out
    e = Elf(b, name); out["kind"] = f"linked {e.machine}"; l = e.loaded(); out["sections"] = {k: sha(repr(v).encode()) for k, v in l.items()}; out["functions"] = None
    if not l: raise Bad(f"{name}: nothing in it is loaded")
    if named:
        if e.machine != AARCH64: raise Bad("a linked library can be compared for arm64 alone")
        n = Elf(open(named, "rb").read(), named)
        if n.loaded() != l: raise Bad(f"{named} is not the same link as its library")
        out["functions"] = Linked(n).functions()
    return out


def listed(t, may):
    fs = t["functions"]
    if fs is None: raise Bad("a list needs the link with names")
    lines = [LIST, f"library {t['sum']} {t['size']}", f"kind {t['kind']}", f"counts {len(t['sections'])} {len(fs)}"] + [f"section {h} {k}" for k, h in t["sections"].items()]
    return "\n".join(lines + sorted(f"{'may' if may(k) else 'held'} {short(k)} {h[:32]}" for k, h in fs.items())) + "\n"


def read_list(text, name):
    ls = text.splitlines(); out = {"sections": {}, "functions": {}, "may": set()}
    for l in ls[1:]:
        k, _, v = l.partition(" ")
        if k == "library": out["sum"], out["size"] = v.split()[0], int(v.split()[1])
        elif k == "kind": out["kind"] = v
        elif k == "counts": n = [int(x) for x in v.split()]
        elif k == "section": out["sections"][v.partition(" ")[2]] = v.partition(" ")[0]
        elif k in ("held", "may"):
            a, h = v.split(); out["functions"][a] = h
            if k == "may": out["may"].add(a)
        else: raise Bad(f"{name}: what is {l[:60]!r}?")
    # Cut short or changed by hand, it says so itself.
    if [len(out["sections"]), len(out["functions"])] != n or not n[0] or not n[1]: raise Bad(f"{name}: not as many lines as it says")
    return out


def main(argv):
    names, may, files, makes = None, None, [], False
    while argv:
        a = argv.pop(0)
        if a == "--names": names = [argv.pop(0), argv.pop(0)]
        elif a == "--may-differ": may = argv.pop(0)
        elif a == "--list": makes = True
        else: files.append(a)
    may = may_of(may)
    if makes:
        if len(files) not in (1, 2): print(__doc__); return 2
        sys.stdout.write(listed(taken(open(files[0], "rb").read(), files[0], files[1] if len(files) == 2 else None), may)); return 0
    if len(files) != 2: print(__doc__); return 2
    a, b = (open(f, "rb").read() for f in files); given = a.startswith(LIST.encode() + b"\n")
    ta = read_list(a.decode(), files[0]) if given else {"sum": sha(a), "size": len(a)}
    for f, t in zip(files, (ta, {"sum": sha(b), "size": len(b)})): print(f"{t['sum']}  {t['size']:>11,}  {f}{' (a list)' if given and t is ta else ''}")
    if ta["sum"] == sha(b): print("SAME FILE: every byte"); return 0
    tb = taken(b, files[1], names and names[1])
    if not given: ta = taken(a, files[0], names and names[0])
    if ta["kind"] != tb["kind"]: raise Bad(f"{ta['kind']} and {tb['kind']}")
    odd = sorted(k for k in set(ta["sections"]) | set(tb["sections"]) if ta["sections"].get(k) != tb["sections"].get(k))
    if not odd: print(f"SAME CODE AND DATA: {len(tb['sections'])} sections, every byte; what differs is in none that is loaded, such as .comment, where the compiler writes its name"); return 0
    print("sections that differ: " + ", ".join(odd[:40]) + (f" and {len(odd) - 40} more" if len(odd) > 40 else ""))
    fa, fb = ta["functions"], tb["functions"]
    if fa is None or fb is None: print("DIFFERENT: and without --names nothing can be said of a function"); return 1
    if given:
        # Its names are sums: ours are made the same, and told by ours where we have them.
        ours = {short(k): k for k in fb}
        if len(ours) != len(fb): raise Bad("two names with one sum")
        fb = {short(k): h[:32] for k, h in fb.items()}; tell = lambda k: ours.get(k, f"(only its name's sum: {k})"); by_name = may; may = lambda k: k in ta["may"] and (k not in ours or by_name(ours[k])) or k not in fa and by_name(ours[k])
    else: tell = lambda k: k
    missing, more = sorted(set(fa) - set(fb)), sorted(set(fb) - set(fa)); differ = sorted(k for k in set(fa) & set(fb) if fa[k] != fb[k])
    print(f"{len(fa):,} functions and {len(fb):,}: {len(differ):,} differ, {len(missing):,} missing, {len(more):,} more")
    bad = [(w, k) for w, l in (("differs", differ), ("missing", missing), ("more", more)) for k in l if not may(k)]; n = sum(1 for k in fa if not may(k))
    for w, k in bad: print(f"  {w}: {tell(k)}")
    if bad: print(f"DIFFERENT: {len(bad):,} functions that are held, of {n:,}"); return 1
    left = [(w, k) for w, l in (("differs", differ), ("missing", missing), ("more", more)) for k in l]
    if not left: print("DIFFERENT: no function differs, and the sections do: what differs lies outside them"); return 1
    for w, k in left: print(f"  may differ, {w}: {tell(k)}")
    data = [k for k in odd if re.search(r"\.(rodata|data\.rel\.ro)\b", k)] if "linked" in tb["kind"] else odd
    print(f"WHAT IS HELD IS THE SAME, {n:,} functions; other code is not: {len(left):,}" + (f". {' and '.join(data)}: data differs that no function here points at directly may be among it: to be looked at" if data else "")); return 4


if __name__ == "__main__":
    try: sys.exit(main(sys.argv[1:]))
    except (Bad, OSError, struct.error, IndexError, ValueError) as e: print(f"DIFFERENT: cannot be read: {e!r}"); sys.exit(2)
