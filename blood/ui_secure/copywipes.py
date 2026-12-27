#!/usr/bin/env python3
"""Finds wipes that overwrite a silent copy: copywipes.py [-v] <folder or file>...
Proven on 0.0.23 by forms_tests.blood (linux.sh forms). Leaves the secret where it was: `match x { .A { t } => { let c = t; wipe c } }` and `if x is .Some(p) { let c = p; .. }`
of a borrowed or `mut` parameter or its field; `for b in xs { let c = b; .. }` always; `let c = xs[i]; ..`. Sound: the same `match` and `is` of a local that owns, `match move x`,
`for b in mut xs`, `for b in move xs`, a field of a `mut` parameter, `std.mem.replace(..) is .Some(p)`, what a call gives. LIST: `for t in [e.a, e.b]` makes copies that nobody wipes. CLONE: `let p = x.clone(); wipe p`. OPT: `let t = e.totp ?? ..` copies the whole value (seen in a loop; `let t = a.b?` in a small function did not: look), and so does `.trim()`;
`let .Some(t) = e.totp else` lends it. A `clone()` of a short text lies inline, in a map too, where no wipe finds what a move left: `Entry.twin()`, `vault.text.own`.
It reads text, not types. A name is followed back to where it is bound, line by line within its function; what cannot be told is `?`, to be read by a person. -v: also what is sound."""
import collections, pathlib, re, sys
WIPE = re.compile(r"(?:\b(?:zeroize|wipe_in_place|volatile_zero|volatile_zero_slice|wipe_spare|empty)\(\s*mut\s+([a-z_]\w*)((?:\.\w+|\[[^\]]*\])*)|\b([a-z_]\w*)((?:\.(?!wipe\b|zeroize\b|end\b)\w+|\[[^\]]*\])*)\.(?:wipe|zeroize|end)\(\))")
FN = re.compile(r"^\s*(?:@\w+[^\n]*\s)?(?:pub\s+)?(?:priv\s+)?(?:fn|test)\b")
LIST = re.compile(r"\bfor\s+\w+\s+in\s+\[\s*(?=[^\]]*\b[a-z]\w*\.[a-z]\w*\s*[,\]])([^\]]*)\]")
def code(line): return re.sub(r'"(?:\\.|[^"\\])*"', '""', line).split("//")[0]
def bound(name, lines, start, at, col):
    """How `name` was last bound before column `col` of line `at`: (kind, text)."""
    n = re.escape(name)
    for i in range(at, start - 1, -1):
        s = lines[i][:col] if i == at else lines[i]
        found = []
        for m in re.finditer(rf"\blet\s+(?:mut\s+)?{n}\b\s*(?::[^=]*?)?=\s*", s): found.append((m.start(), "let", s[m.end():]))
        for m in re.finditer(rf"\bfor\s+{n}\s+in\s+((?:mut|move)?)\b\s*", s): found.append((m.start(), "for", m[1] + " " + s[m.end():]))
        for m in re.finditer(rf"\bis\s+\.?\w[\w.]*\s*[({{][^)}}]*\b{n}\b[^)}}]*[)}}]", s): found.append((m.start(), "is", s[:m.start()]))
        for m in re.finditer(rf"\blet\s+[.(][^=]*\b{n}\b[^=]*=\s*", s): found.append((m.start(), "let-pattern", s[m.end():]))
        for m in re.finditer(rf"(?:^|[,|])\s*\.\w+\s*[({{][^=]*?\b{n}\b[^=]*?[)}}]\s*(?:if [^=]*(?:==[^=]*)?)?=>", s): found.append((m.start(), "match", i))
        if FN.match(s) or i == start:
            for m in re.finditer(rf"\b(mut|move)?\s*\b{n}\s*:", s): found.append((m.start(), "param", m[1] or ""))
        for m in re.finditer(rf"\|(?:[^|]*?[ ,(])??(?:(mut|move)\s+)?{n}\b[^|]*\|", s): found.append((m.start(), "closure", m[1] or ""))
        if found: return max(found, key=lambda f: f[0])[1:] + (i,)
    return ("?", "", at)
CLONED = re.compile(r"\blet\s+(\w+)\s*=[^;]*\.clone\(\)\s*;\s*(?:std\.text\.zeroize\(mut\s+\1\)|\1\.(?:wipe|zeroize)\(\))")
BORROWED = re.compile(r"\blet\s+\w+\s*=\s*[a-z_]\w*(?:\.\w+|\[[^\]]*\])*\.(\w+)\s*\?")
def match_head(lines, start, i):
    depth = 0
    for k in range(i, start - 1, -1):
        s = lines[k]
        if k != i or True:
            m = list(re.finditer(r"\bmatch\s+(move\s+)?([^{]*)\{", s))
            body = s if k != i else s.split("=>")[0]
            depth += body.count("}") - body.count("{")
            if m and depth < 0: return bool(m[-1][1]), m[-1][2]
            if m and k == i: return bool(m[-1][1]), m[-1][2]
    return None, ""
def owns(e, lines, start, i, deep=0):
    """Whether the place `e` lies in something this function owns: True, False, None."""
    m = re.match(r"([a-z_]\w*)((?:\.\w+|\[[^\]]*\])*)$", e.strip())
    if not m or deep > 4: return True if e.strip().endswith(")") else None
    if "[" in m[2]: return False
    kind, text, k = bound(m[1], lines, start, i, len(lines[i]))
    if kind == "param": return text == "move"
    if kind == "closure": return False
    if kind == "for": return text.startswith("move")
    if kind == "let":
        t = re.split(r"[;}]", text)[0].strip()
        return True if t.startswith("move ") or not re.fullmatch(r"[a-z_][\w.\[\]]*", t) else owns(t, lines, start, max(k - 1, start), deep + 1)
    if kind == "match": moved, head = match_head(lines, start, k); return True if moved else owns(head, lines, start, max(k - 1, start), deep + 1) if head else None
    if kind == "is":
        t = re.search(r"([\w.\[\]]+(?:\([^()]*\))?)\s*$", text); return True if re.search(r"\bmove\s+[\w.]+$|\)\s*$", text.strip()) else owns(t[1], lines, start, max(k - 1, start), deep + 1) if t else None
    return None
def judge(name, rest, lines, start, at, col, deep=0):
    kind, text, i = bound(name, lines, start, at, col)
    if deep > 4: return "?", kind
    if kind == "let":
        e = re.split(r"[;}]", text)[0].strip()
        if e.startswith("move "): return "sound", "let = move"
        m = re.fullmatch(r"([a-z_]\w*)((?:\.\w+|\[[^\]]*\])*)", e)
        if not m: return ("sound", "let = made or called") if e else ("?", "let over lines")
        if m[1] == "self" or "[" in m[2]: return "COPY", f"let {name} = {e}"
        v, why = judge(m[1], m[2], lines, start, i, lines[i].index("let") + 1 if i == at else len(lines[i]), deep + 1)
        src = bound(m[1], lines, start, i, col if i == at else len(lines[i]))[0]
        if src in ("match", "is", "for", "closure") and v != "sound": return "COPY", f"let {name} = {e}, from a {why}"
        return ("sound" if v == "sound" else "?"), f"let {name} = {e}, {why}"
    if kind == "for":
        if text.startswith(("mut", "move")): return "sound", "for in mut or move"
        e = text.strip()
        if re.match(r"(std\.mem\.replace|\[)", e): return "sound", "for in a made list"
        return "COPY", "for " + name + " in " + e.split("{")[0].strip()
    if kind == "is":
        t = text.strip()
        if re.search(r"\bmove\s+[\w.]+$|\)\s*$", t): return "sound", "is of a moved or made value"
        root = re.search(r"([a-z_]\w*)((?:\.\w+|\[[^\]]*\])*)$", t)
        o = owns(root[0], lines, start, i) if root else None
        what = "binding of `" + (root[0] if root else t[-30:]) + " is`"
        return ("sound" if o else "?" if o is None else "COPY"), what
    if kind == "match":
        moved, head = match_head(lines, start, i)
        if moved: return "sound", "match move"
        if moved is None: return "?", "match whose head was not found"
        o = owns(head, lines, start, max(i - 1, start))
        return ("sound" if o else "?" if o is None else "COPY"), f"match {head.strip()}"
    if kind == "let-pattern": return ("sound", "let pattern of a moved or made value") if re.match(r"\(?move\b|[\w.]+[(<]", text) else ("?", "let pattern")
    if kind == "param": return ("sound", f"{text} parameter") if text else ("?", "read parameter")
    if kind == "closure": return ("sound", f"{text} of a closure") if text else ("?", "closure's read parameter")
    return "?", "not found"
def files(a):
    p = pathlib.Path(a)
    return [p] if p.is_file() else [f for f in sorted(p.rglob("*.blood")) if ".blood/" not in str(f) and "/target/" not in str(f)]
loud = "-v" in sys.argv; n = collections.Counter(); seen = 0
for a in [x for x in sys.argv[1:] if x != "-v"]:
    for f in files(a):
        lines = [code(l) for l in f.read_text(errors="replace").split("\n")]; seen += 1; start = 0
        for i, s in enumerate(lines):
            if FN.match(s): start = i
            for m in CLONED.finditer(s): n["CLONE"] += 1; print(f"CLONE {f}:{i + 1}: {m[0].strip()}")
            for m in BORROWED.finditer(s): n["OPT"] += 1; print(f"OPT   {f}:{i + 1}: {m[0].strip()}")
            for m in LIST.finditer(s): n["LIST"] += 1; print(f"LIST  {f}:{i + 1}: for in [{m[1]}]")
            for m in WIPE.finditer(s):
                name, rest = (m[1], m[2]) if m[1] else (m[3], m[4])
                if name in ("std", "ui"): continue
                v, why = judge(name, rest or "", lines, start, i, m.start())
                n[v] += 1
                if v != "sound" or loud: print(f"{v:5} {f}:{i + 1}: {why}")
print(f"{seen} files, {sum(n.values()) - n['LIST'] - n['CLONE'] - n['OPT']} wipes: {n['sound']} sound, {n['COPY']} of a copy, {n['?']} to read; {n['LIST']} lists of fields, {n['CLONE']} wipes of a clone, {n['OPT']} `let x = a.b ?`", file=sys.stderr)
