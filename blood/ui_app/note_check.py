#!/usr/bin/env python3
"""The notes' Markdown (core/note_text.blood) against a second reading of the Swift's: its own regular expressions and edits
(NoteEditor.swift 48 to 478 and 666 to 867 at 3f6bfc16), on thousands of made-up notes.
  note_check.py <workspace, made by workspace.sh> [how many] [seed]
  note_check.py --keep <file> [how many] [seed]     the cases alone: tests/d_note_cases.blood, for the tests that need no Python
Python's `re` stands for NSRegularExpression: for these patterns, over text of these letters, the two agree. No Swift is run."""
import os, random, re, subprocess, sys, tempfile

LINE = re.compile(r"^([ \t]*)(?:(#{1,6})[ \t]+|([-*+])[ \t]+\[([ xX])\](?:[ \t]+|$)|([-*+])[ \t]+|([0-9]{1,9})([.)])[ \t]+|(>+)[ \t]?)")
RULE = re.compile(r"^[ \t]*([-*_])(?:[ \t]*\1){2,}[ \t]*$")
PICTURE = re.compile(r"^!\[[^\]\n]*\]\(vulti:([A-Za-z0-9_-]{1,64})\)[ \t]*$")
ROW = re.compile(r"^[ \t]*\|.*\|[ \t]*$")
MARKS = re.compile(r"[|:]|(?<=\|)[ \t]*-{3,}[ \t]*(?=\|)")
CODE = re.compile(r"`([^`\n]+)`")
IMAGE = re.compile(r"!\[([^\]\n]*)\]\(([^)\s]+)\)")
LINK = re.compile(r"(?<!!)\[([^\]\n]+)\]\(([^)\s]+)\)")
BOLD = re.compile(r"(\*\*|__)(?=\S)(.+?)(?<=\S)\1")
# ICU's \w has the marks that combine; its \b looks past them, to the letter they stand on.
ITALIC = re.compile(r"(?<![*\w\u0300-\u036f])\*(?=[^\s*])(.+?)(?<=[^\s*])\*(?!\*)|(?<![_\w\u0300-\u036f])_(?=[^\s_])(.+?)(?<=[^\s_])_(?![\w\u0300-\u036f])")
STRIKE = re.compile(r"~~(?=\S)(.+?)(?<=\S)~~")
URL = re.compile(r"(?:https?://|mailto:)[^\s<>()\[\]]+[^\s<>()\[\].,;:!?'\"]")
SIZE, STEP, BOX = 14, 21, 16

def urls(r):
    i = 0
    while m := URL.search(r, i):
        k = m.start()
        while k > 0 and "\u0300" <= r[k - 1] <= "\u036f": k -= 1
        if k > 0 and re.match(r"\w", r[k - 1]): i = m.start() + 1; continue
        yield m; i = m.end()

def openable(u): return re.match(r"(?i)(https|http|mailto):", u) is not None

def lines(t):
    at = 0
    while at < len(t):
        e = t.find("\n", at); e = len(t) if e < 0 else e
        yield at, e
        at = e + 1

def looks(t):
    out, fence = set(), False
    def put(a, b, what, x=0, y=0):
        if b > a: out.add((a, b - a, what, x, y))
    def inline(a, b):
        r, taken = t[a:b], []
        def free(m): return all(not (m.start() < y and x < m.end()) for x, y in taken)
        for m in CODE.finditer(r):
            put(a + m.start(), a + m.end(), "Mono"); put(a + m.start(1), a + m.end(1), "Back")
            put(a + m.start(), a + m.start() + 1, "Hidden"); put(a + m.end() - 1, a + m.end(), "Hidden"); taken.append(m.span())
        for m in IMAGE.finditer(r):
            if free(m): put(a + m.start(), a + m.end(), "Faint"); taken.append(m.span())
        for m in LINK.finditer(r):
            if free(m):
                put(a + m.start(), a + m.start() + 1, "Hidden"); put(a + m.end(1), a + m.end(), "Hidden")
                if openable(m[2]): put(a + m.start(1), a + m.end(1), "Link", a + m.start(2), len(m[2]))
                taken.append(m.span())
        for m in urls(r):
            if free(m): put(a + m.start(), a + m.end(), "Link", a + m.start(), len(m[0])); taken.append(m.span())
        for p, what, n in ((BOLD, "Bold", 2), (ITALIC, "Italic", 1), (STRIKE, "Struck", 2)):
            for m in p.finditer(r):
                if free(m):
                    put(a + m.start(), a + m.end(), what)
                    put(a + m.start(), a + m.start() + n, "Hidden"); put(a + m.end() - n, a + m.end(), "Hidden")
    for a, b in lines(t):
        l = t[a:b]
        if l.strip().startswith("```"): put(a, b, "Mono"); put(a, b, "Faint"); fence = not fence; continue
        if fence: put(a, b, "Mono"); put(a, b, "Back"); continue
        if not l: continue
        if RULE.match(l): put(a, b, "Hidden"); put(a, b, "Drawn", 6); continue
        m = PICTURE.match(l)
        if m: put(a, b, "Picture", a + m.start(1), len(m[1])); continue
        if ROW.match(l):
            put(a, b, "Mono")
            for m in MARKS.finditer(l): put(a + m.start(), a + m.end(), "Faint")
            inline(a, b); continue
        m, rest = LINE.match(l), a
        if m:
            rest = a + m.end()
            level = sum(2 if c == "\t" else 1 for c in m[1]) // 2
            hide = "Clear" if not t[rest:b].strip() else "Hidden"
            if m[2]: put(a, b, "Heading", len(m[2])); d = 1
            elif m[3]:
                put(a, b, "In", level * STEP + BOX + 8); put(a, rest, "Box", a + m.start(4) - 1); d = 3
                if m[4] != " ": put(rest, b, "Struck"); put(rest, b, "Muted"); d = 4
            elif m[5]: put(a, b, "In", (level + 1) * STEP); d = 2
            elif m[6]:
                put(a + m.start(6), a + m.end(7), "Gold"); put(a, a + m.end(1), "Hidden"); put(a + m.start(6), rest, "Number", level * STEP); d = 0
            else: put(a, b, "In", level * STEP + 14 * len(m[8])); put(rest, b, "Muted"); d = 5
            if d: put(a, rest, "Drawn", d); put(a, rest, hide)
        inline(rest, b)
    return out

def maps(t):
    skip, hid, own = [False] * len(t), [False] * len(t), set()
    for a, n, w, x, y in looks(t):
        if w in ("Hidden", "Clear"):
            for i in range(a, a + n): skip[i] = True; hid[i] |= w == "Hidden"
        if w == "Drawn": own.add(a)
    return skip, hid, own

def caret(t, p, old):
    skip, _, own = maps(t)
    if p >= len(t) or not skip[p]: return p
    lo = hi = p
    while lo > 0 and skip[lo - 1]: lo -= 1
    while hi < len(t) and skip[hi]: hi += 1
    if (lo == 0 or t[lo - 1] == "\n") and lo in own: return lo - 1 if p < old <= hi and lo > 0 else hi
    if p == lo: return p
    return hi if p >= old else lo

def span(t, a, n):
    s = t.rfind("\n", 0, a) + 1
    last = a + n - 1 if n else a
    e = t.find("\n", last) if last < len(t) else -1
    return s, len(t) if e < 0 else e + 1

def newline(t, at):
    s, e = span(t, at, 0); l = t[s:e].rstrip("\n"); m = LINE.match(l)
    if not m or m[2] or at - s < m.end(): return None
    if not l[m.end():].strip(): return s, len(l), "", s, 0
    nxt = m[1] + m[3] + " [ ] " if m[3] else m[1] + str(int(m[6]) + 1) + m[7] + " " if m[6] else m[0]
    return at, 0, "\n" + nxt, at + 1 + len(nxt), 0

def backspace(t, at):
    if at == 0: return None
    s, e = span(t, at - 1, 0); l = t[s:e].rstrip("\n"); m = LINE.match(l)
    if m and at == s + m.end(): return s, m.end(), "", s, 0
    _, hid, _ = maps(t)
    if not hid[at - 1]: return None
    q = at - 2
    while q >= s and hid[q]: q -= 1
    return (q, 1, "", q, 0) if q >= s else None

def wrap(t, a, n, m):
    k = len(m)
    if not n: return a, 0, m + m, a + k, 0
    c = t[a:a + n]
    if a >= k and t[a - k:a] == m and a + n + k <= len(t) and t[a + n:a + n + k] == m: return a - k, n + 2 * k, c, a - k, n
    if c.startswith(m) and c.endswith(m) and n >= 2 * k: return a, n, c[k:n - k], a, n - 2 * k
    return a, n, m + c + m, a + k, n

def line(t, a, n, kind):
    s, e = span(t, a, n); block = t[s:e]; ls = block.split("\n")
    trailing = ls[-1] == "" and len(ls) > 1
    if trailing: ls.pop()
    def parse(l):
        m = LINE.match(l)
        if not m: i = re.match(r"[ \t]*", l)[0]; return i, None, 0, l[len(i):]
        k = "Heading" if m[2] else "Check" if m[3] else "Bullet" if m[5] else "Number" if m[6] else "Quote"
        return m[1], k, len(m[2] or ""), l[m.end():]
    p = [parse(l) for l in ls]; al = all(x[1] == kind for x in p)
    level = p[0][2] + 1 if kind == "Heading" and p[0][1] == "Heading" else 1
    out, num = [], 1
    for i, k, _, body in p:
        if not body and len(ls) > 1 and k is None: out.append(i); continue
        if kind == "Heading": mark = "" if level > 3 else "#" * level + " "
        elif kind == "Number": mark = "" if al else f"{num}. "; num += 1
        else: mark = "" if al else {"Bullet": "- ", "Check": "- [ ] ", "Quote": "> "}[kind]
        out.append(i + mark + body)
    j = "\n".join(out) + ("\n" if trailing else "")
    first, total = len(out[0]) - len(ls[0]), len(j) - len(block)
    sel = max(s, a + first)   # and the end goes with the letter it was at
    return s, len(block), j, sel, max(0, a + n + total - sel)

def link(t, a, n):
    c = t[a:a + n]
    if openable(c): return a, n, "[](" + c.replace(" ", "%20") + ")", a + 1, 0
    w = c or "link"
    return a, n, f"[{w}](https://)", a + len(w) + 3, 8

def table(t, a, n):
    lead = "" if a == 0 or t[a - 1] == "\n" else "\n"
    return a, n, lead + "| Column | Column |\n| --- | --- |\n|  |  |\n", a + len(lead) + 2, 6

def code(t, a, n):
    c = t[a:a + n]
    return (a, n, "```\n" + c + "\n```", a + 4, n) if "\n" in c else wrap(t, a, n, "`")

def title(t):
    for l in t.split("\n"):
        if not l or l.strip().startswith("```") or RULE.match(l): continue
        m = LINE.match(l); x = l[m.end():] if m else l
        x = LINK.sub(lambda m: m[1], IMAGE.sub("", x))
        for k in ("**", "__", "~~", "`"): x = x.replace(k, "")
        x = " ".join(x.replace("|", " ").split())
        if all(c in "-:*_ " for c in x): continue
        return x[:100]
    return ""

PARTS = ["a", "b c", " ", "  ", "\t", "\n", "\n", "\n", "- ", "* ", "+ ", "- [ ] ", "- [x] ", "* [X]", "1. ", "12) ", "999999999. ", "1234567890. ", "# ", "## ", "####### ", "> ", ">> ", "---", "***",
         "_ _ _", "```", "`", "``", "**", "*", "__", "_", "~~", "~", "|", "| --- |", ":", "![", "[", "]", "](", ")", "(", "!", "](vulti:ab_1-Z)", "![](vulti:ab12)", "https://a.example/x?y=1", "http://", "mailto:a@b.example",
         "x.", ",", "'", "é", "ß", "字", "\u00a0", "\u0301", "word", "9", "\\", "[t](https://a.example)", "[t](b)", "![i](https://a)"]

def main():
    keep = sys.argv[1] == "--keep"
    if keep: sys.argv.pop(1)
    ws, n, seed = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 4000, int(sys.argv[3]) if len(sys.argv) > 3 else 1
    rnd, out = random.Random(seed), []
    def edit(e): return "-" if e is None else f"{e[0]},{e[1]},{e[2].encode().hex()},{e[3]},{e[4]}"
    for _ in range(n):
        t = "".join(rnd.choice(PARTS) for _ in range(rnd.randint(0, 14)))
        a = rnd.randint(0, len(t)); b = rnd.randint(a, len(t)) if rnd.random() < .6 else a; o = rnd.randint(0, len(t))
        want = [" ".join(sorted(f"{x[0]},{x[1]},{x[2]},{x[3]},{x[4]}" for x in looks(t))), str(caret(t, a, o)), edit(newline(t, a)), edit(backspace(t, a))]
        want += [edit(wrap(t, a, b - a, m)) for m in ("**", "*", "~~")]
        want += [edit(line(t, a, b - a, k)) for k in ("Heading", "Bullet", "Number", "Check", "Quote")]
        want += [edit(link(t, a, b - a)), edit(table(t, a, b - a)), edit(code(t, a, b - a)), title(t).encode().hex()]
        out.append(";".join([t.encode().hex(), str(a), str(b - a), str(o)] + want))
    if keep:
        with open(ws, "w") as f: f.write("/// Made by note_check.py --keep: do not edit. A line is a note, a place, a length, another place, and what comes of them.\nnamespace app.d_note_cases\n\npub const CASES: str = \"" + "\\n".join(out) + "\"\n")
        return
    with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False) as f: f.write("\n".join(out))
    env = dict(os.environ, NOTE_CASES=f.name)
    r = subprocess.run(["blood", "test", "app", "-k", "made-up notes of a second reading"], cwd=ws, env=env, capture_output=True, text=True)
    os.unlink(f.name)
    s = r.stdout + r.stderr
    print("\n".join(l for l in s.split("\n") if l and not l.startswith(("warning", "note", "query")) and "rerun" not in l)[:3000])
    sys.exit(0 if "passed=1" in s and "failed=0" in s else 1)

if __name__ == "__main__": main()
