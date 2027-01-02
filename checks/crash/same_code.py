#!/usr/bin/env python3
"""same_code.py PLAIN.a STRIPPED.a [--list PACKAGE,...] [--all] [--diff PACKAGE] [--kinds] [--wipes NAMES]      what `blood build --strip-blame` changes in the machine code, function by function.

Both are `--emit staticlib` of the same sources, compiler and target (mac/blood-ffi/build.sh -o, once with VB_PACKAGED=yes). Taken apart with llvm-objdump, with
addresses made alike: a jump is the distance in instructions, a name is its relocation, and the record that a trap names is "TRAP". A function is then
  same       the same instructions in the same order
  number     the same but for one constant, the number of the place that a trap is told: in the stripped one it is -1 everywhere
  traps      the same way through it: the blocks that end in a trap left out, and the distances of jumps, which those blocks change, every instruction is the same
  other      not the same, and no more of any of these than the plain one has: conditional jumps, divisions, loads out of a table
  MORE       more of one of them: that is what a person reads (secret-dependent branches, divisions, look-ups)
A table: the packages, with each of the five. Then every MORE of the packages that hold secrets, with the counts. A name that only one of the two has is said:
an inlined function, or one that is not inlined any more, whose code is then in its caller. Exit 1 when a crypto package has a MORE or a name of its own; it is read, not mended."""
import argparse, collections, os, re, subprocess, sys, tempfile

CRYPTO = ("shares key_shares frost seal seal3 xchacha mlkem mldsa unlock quick emergency picture pairing tls wireguard cryp keys cosign passkey sshroot nacl secure "
          "std.crypto std.mem std.hash vault").split()
p = argparse.ArgumentParser(); p.add_argument("plain"); p.add_argument("stripped"); p.add_argument("--list"); p.add_argument("--all", action="store_true"); p.add_argument("--diff", metavar="PACKAGE", help="what is not the same there, line by line"); p.add_argument("--objdump", default="llvm-objdump"); p.add_argument("--kinds", action="store_true", help="only: where there are fewer selects, or jumps of another kind"); p.add_argument("--wipes", metavar="NAMES", help="only: where calls that wipe, or stores, are fewer; of the functions whose names match"); a = p.parse_args()
want = a.list.split(",") if a.list else CRYPTO
# Conditional jumps, divisions and loads with an index, of x86-64, arm64 and arm (32 bits).
JUMP = re.compile(r"^(j(?!mp)[a-z]+|b\.[a-z]+|cbn?z|tbn?z|loopn?e?|b(eq|ne|cs|hs|cc|lo|mi|pl|vs|vc|hi|ls|ge|lt|gt|le)(\.w|\.n)?)$")
DIV = re.compile(r"^(i?div[bwlqs]?[a-z]?|[us]div)$")
TABLE = re.compile(r"\(%\w+,%\w+|\[[xwrs]\w+, [xwr]\w+|\[x\d+, w\d+")


def package(name):
    m = re.match(r"(?:_)?blood\$([^$]+)\$?", name)
    if not m: return "(no Blood function)"
    parts = m.group(1).split(".")
    if parts[0] in ("std", "priv"): return ".".join(parts[:2])
    return parts[0].split("_", 2)[-1] if parts[0].startswith("vulti_") else parts[0].rsplit("_", 1)[0]


def functions(path):
    """name -> list of copies' instruction texts"""
    out = subprocess.Popen([a.objdump, "-d", "-r", "--no-show-raw-insn", "--no-leading-headers", path], stdout=subprocess.PIPE, text=True, errors="replace")
    have, name, ins, member, first = {}, None, [], "", {}
    # Apple's objects: what stands first in a section has the assembler's own label at its place too, and objdump says that one. Its name is asked of nm, member by member.
    for l in subprocess.run([a.objdump.replace("objdump", "nm"), path], capture_output=True, text=True, errors="replace").stdout.splitlines():
        if l.endswith(":"): member = l[:-1].split("(")[-1].rstrip(")")
        elif (m := re.match(r"^0+ [tT] (.+)$", l)) and not re.match(r"ltmp|L|l_", m[1]): first[member] = m[1]
    member = ""

    def done():
        if name is None or not ins: return
        at = {x: i for i, (x, _, _) in enumerate(ins)}; text = []
        for i, (x, t, rel) in enumerate(ins):
            if rel: t = re.sub(r"(0x)?[0-9a-f]+ <[^>]*>|(?<=[(, ])0x0(?=\(%rip)|(?<![\w$#])0x[0-9a-f]+(?=\(%rip)", "@", t) + " " + rel
            else:
                m = re.search(r"(0x[0-9a-f]+|\b[0-9a-f]+) <[^>]*>", t)
                if m: to = int(m.group(1), 16); t = t[:m.start()] + (f"{at[to] - i:+d}" if to in at else "?") + t[m.end():]
            text.append(re.sub(r"\s+# .*|\s+//.*", "", re.sub(r"\s+", " ", t)).strip())
        while text and re.match(r"(nop|int3|xchgw %ax|cs nop|data16|udf|brk)", text[-1]): text.pop()
        have.setdefault(name, []).append(text)
    for l in out.stdout:
        l = l.rstrip("\n")
        if ":\tfile format" in l: done(); name, ins, member = None, [], l.split(":\tfile format")[0].split("(")[-1].rstrip(")"); continue
        if l.startswith("Disassembly of section"): done(); name, ins = None, []; continue
        if m := re.match(r"^([0-9a-f]+) <(.+)>:$", l):
            if re.match(r"ltmp", m.group(2)) and int(m.group(1), 16) == 0 and member in first: done(); name, ins = first[member], []; continue
            if re.match(r"^(\.L|L|\$[xdat]|ltmp)", m.group(2)): continue
            done(); name, ins = m.group(2), []; continue
        if m := re.match(r"^\s*[0-9a-f]+:\s+(R_\w+|[A-Z0-9_]+_RELOC\w*|[A-Z0-9_]{6,})\s+(.*)$", l):
            if ins:
                r = m.group(2).strip()
                if re.search(r"blame|\.?l?site_|\.fn_|\.loc_|anon", r) or re.match(r"\.L|\.rodata|\.blood_(blame|loc)", r): r = "DATA"
                ins[-1][2] = (ins[-1][2] + " " + r).strip()
            continue
        if m := re.match(r"^\s*([0-9a-f]+):\s+(.*)$", l): ins.append([int(m.group(1), 16), m.group(2), ""])
    done()
    if out.wait() or not have: sys.exit(f"same_code: {path} could not be taken apart")
    return have


def counts(copies):
    c = collections.Counter()
    for t in copies:
        for l in t:
            w = l.split(" ", 1)
            if JUMP.match(w[0]): c["jumps"] += 1
            if DIV.match(w[0]): c["divisions"] += 1
            if len(w) > 1 and not w[0].startswith(("lea", "nop", "add", "prfm")) and TABLE.search(w[1]): c["tables"] += 1
    return c


def number(x, y):
    """The same copies, line for line, but where the stripped one has -1 for a constant."""
    if len(x) != len(y): return False
    for s, t in zip(sorted(x, key=len), sorted(y, key=len)):
        if len(s) != len(t): return False
        # The -1 is asked for: any other constant that differs is another program.
        for k, l in zip(s, t):
            if k == l: continue
            bare = lambda v: re.sub(r"^movn? |^movl |^movq |[$#]-?(0x)?[0-9a-f]+", "", v)
            if not re.search(r"[$#](0xffffffff|-0x1|-1|0x0)\b", l) or not re.match(r"mov[nlq]?k? ", l) or bare(k) != bare(l): return False
    return True


TRAP = re.compile(r"^(callq?|bl|blx|jmpq?|b) .*__blood_trap")
ENDS = re.compile(r"^(jmpq?|b|br|retq?|ret|ud2|udf|brk|bx|hlt)( |$)")


def way(t):
    """One copy's instructions without the blocks that end in a trap and without the distances of jumps."""
    out, block = [], []
    for l in t:
        block.append(re.sub(r"(?<=[ ,])[+-]\d+$", "", l))
        if TRAP.match(l): block = []
        elif ENDS.match(l) or JUMP.match(l.split(" ", 1)[0]): out += block; block = []
    return [l for l in out + block if not re.match(r"nop|xchgw %ax|cs nop|data16", l)]


def traps(x, y):
    X, Y = sorted((way(t) for t in x), key=len), sorted((way(t) for t in y), key=len)
    return X == Y or number(X, Y)


A, B = functions(a.plain), functions(a.stripped); rows = collections.defaultdict(collections.Counter); more = []; lone = []
for n in sorted(set(A) | set(B)):
    k = package(n)
    if n not in B: rows[k]["gone"] += 1; lone.append((k, n, "only in the plain one", counts(A[n]))); continue
    if n not in A: rows[k]["new"] += 1; lone.append((k, n, "only in the stripped one", counts(B[n]))); continue
    if sorted(map(tuple, A[n])) == sorted(map(tuple, B[n])): rows[k]["same"] += 1; continue
    x, y = counts(A[n]), counts(B[n]); up = {w: (x[w], y[w]) for w in y if y[w] > x[w]}
    rows[k]["MORE" if up else "number" if number(A[n], B[n]) else "traps" if traps(A[n], B[n]) else "other"] += 1
    if up: more.append((k, n, up))
if a.diff:
    import difflib
    for n in A:
        if n in B and re.search(a.diff, package(n)) and sorted(map(tuple, A[n])) != sorted(map(tuple, B[n])) and not number(A[n], B[n]) and not traps(A[n], B[n]): print(n); print("\n".join(l for x, y in zip(map(way, A[n]), map(way, B[n])) for l in list(difflib.unified_diff(x, y, lineterm="", n=1))[2:]))
# A mask that became a branch: fewer selects, or other kinds of conditional jump. A condition and its opposite are one kind: which block comes first is the compiler's.
PAIR = {k: "/".join(p.split()) for p in ("b.lo b.hs b.cc b.cs", "b.eq b.ne cbz cbnz", "b.lt b.ge", "b.gt b.le", "b.hi b.ls", "b.mi b.pl", "b.vs b.vc", "tbz tbnz", "jb jae", "je jne", "jl jge", "jg jle", "ja jbe", "js jns", "jo jno", "jp jnp") for k in p.split()}
SELECT = re.compile(r"^(csel|csinc|csinv|csneg|csetm?|cinc|cinv|cneg|fcsel|cmov[a-z]+|set(?!end)[a-z]+|sbb[bwlq]?|bsl|bit|bif|v?p?blendv\w+)$")


def kinds(copies):
    j, s = collections.Counter(), collections.Counter()
    for t in copies:
        for l in t:
            w = l.split(" ", 1)[0]
            if JUMP.match(w): j[PAIR.get(w, w)] += 1
            elif SELECT.match(w): s[re.sub(r"^cmov.*", "cmov", re.sub(r"^set.*", "setcc", w))] += 1
    return j, s


if a.kinds:
    n_ = few = 0
    for n in sorted(set(A) & set(B), key=lambda n: (package(n), n)):
        k = package(n)
        if not any(k == w or k.endswith("_" + w) or k.startswith(w + "_") for w in want) or sorted(map(tuple, A[n])) == sorted(map(tuple, B[n])) or number(A[n], B[n]): continue
        n_ += 1; (j, s), (J, S) = kinds(A[n]), kinds(B[n]); say = []
        if sum(S.values()) < sum(s.values()): say.append(f"FEWER SELECTS {sum(s.values())} to {sum(S.values())} ({dict(s - S)} gone, {dict(S - s)} come)")
        if J - j: say.append(f"jumps come {dict(J - j)}, gone {dict(j - J)}")
        elif j - J and a.all: say.append(f"jumps gone {dict(j - J)}")
        if say: few += 1; print(k, n, "; ".join(say))
    print(f"{few} of {n_} functions that are not the same"); sys.exit(0)
# What wipes: calls of memset and its like and of anything named wipe or zero, and every store. A call that went, or a store less, is a wipe that may have gone.
WIPE = re.compile(r"memset|bzero|wipe|zero|scrub|cover|overwrite", re.I)
STORE = re.compile(r"^(st[rpu]\w*|stl\w+|stnp|stur\w*|rep)$")


def wipes(copies):
    c = collections.Counter()
    for t in copies:
        for l in t:
            w, _, rest = l.partition(" ")
            if re.match(r"^(callq?|bl|jmpq?|b)$", w) and WIPE.search(rest): c["calls: " + re.sub(r"^(@ |[-+\d? ]+)|-0x4$", "", rest)[:60]] += 1
            elif STORE.match(w) or re.match(r"^v?mov\w*$", w) and re.search(r", -?(0x[0-9a-f]+)?\(%\w+[^)]*\)$", rest): c["stores"] += 1
    return c


if a.wipes:
    n_ = few = 0; total = [collections.Counter(), collections.Counter()]
    for n in sorted(set(A) & set(B)):
        if not re.search(a.wipes, n): continue
        n_ += 1; x, y = wipes(A[n]), wipes(B[n]); total[0] += x; total[1] += y; gone = x - y
        if gone: few += 1; print(package(n), n, "gone:", dict(gone), "come:", dict(y - x), "stores", x["stores"], "to", y["stores"])
    for w, t in zip(("plain", "stripped"), total): print(f"{w}: {sum(v for k, v in t.items() if k != 'stores')} calls that wipe, {t['stores']} stores")
    print(f"{few} of {n_} functions have a wiping call or a store less"); sys.exit(0)
secret = lambda k: any(k == w or k.startswith(w + "_") or k.endswith("_" + w) for w in want)
print(f"{'package':34}{'same':>7}{'number':>7}{'traps':>7}{'other':>7}{'MORE':>7}{'gone':>7}{'new':>7}")
for k in sorted(rows, key=lambda k: (not secret(k), k)):
    if a.all or secret(k): print(f"{k:34}" + "".join(f"{rows[k][w]:>7}" for w in ("same", "number", "traps", "other", "MORE", "gone", "new")))
t = sum(rows.values(), collections.Counter()); print(f"{'all':34}" + "".join(f"{t[w]:>7}" for w in ("same", "number", "traps", "other", "MORE", "gone", "new")))
bad = 0
for k, n, up in more:
    if secret(k): bad += 1; print("MORE", k, n, ", ".join(f"{w} {u[0]} to {u[1]}" for w, u in up.items()))
for k, n, what, c in lone:
    if secret(k): bad += 1; print("NAME", k, n, what, dict(c))
print(f"{bad} to be read by a person"); sys.exit(bad > 0)
