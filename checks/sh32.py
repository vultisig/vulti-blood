#!/usr/bin/env python3
"""checks/sh32.py [FILE...]    shell scripts that macOS's own sh (bash 3.2) cannot read: a quote inside ${NAME:?...}, ${NAME:-...}, ${NAME:+...} or ${NAME:=...}.

There an apostrophe in the words of such an expansion opens a quotation, within double quotes and in a here-document too, and the script ends with "unexpected
EOF" (2026-12-31, twice: scripts/test-now/mac.sh, blood/ui_app/workspace.sh). Newer shells read it, so no run on Linux shows it. Asked of every script of
the tree that begins with sh or bash. Text alone; nothing is run. An apostrophe that is escaped, or a pair of quotes round the whole word ('...'), is told as well: write
the words without. Exit 1 with a line for each."""
import re, subprocess, sys
from pathlib import Path

root = Path(__file__).resolve().parents[1]
OPEN = re.compile(r"\$\{[A-Za-z_][A-Za-z0-9_]*:?[?\-+=]")

# The same, looked for line by line: in a here-document the walk below can lose its place, for the words there have apostrophes of their own.
WORDS = re.compile(r"\$\{[A-Za-z_][A-Za-z0-9_]*:?[?\-+=][^}\"'$]*[A-Za-z]'[A-Za-z ,.;)}]")

def faults(t):
    """The lines on which an apostrophe stands in the words of an expansion. Outside of double quotes a pair of apostrophes is an ordinary quotation."""
    out = []; line = 1; i = 0; quoted = False; depth = []      # depth: for each open ${, whether it began inside double quotes
    while i < len(t):
        c = t[i]
        if c == "\n": line += 1
        if c == "\\": i += 2; line += t[i - 1:i] == "\n"; continue
        if c == "#" and not quoted and not depth and (i == 0 or t[i - 1] in " \t\n;"):
            while i < len(t) and t[i] != "\n": i += 1
            continue
        if c == "'" and depth and depth[-1]: out.append(line); i += 1; continue
        if c == "'" and not quoted:
            j = t.find("'", i + 1)
            if j < 0: break
            line += t.count("\n", i, j); i = j + 1; continue
        if c == '"': quoted = not quoted
        m = OPEN.match(t, i)
        if m: depth.append(quoted); i = m.end(); continue
        if c == "}" and depth: quoted = depth.pop()
        i += 1
    return out + [t.count("\n", 0, m.start()) + 1 for m in WORDS.finditer(t) if "\n" not in m[0] and not t[t.rfind("\n", 0, m.start()) + 1:].lstrip().startswith("#")]

def scripts():
    for f in subprocess.run(["git", "-C", str(root), "ls-files", "-z"], capture_output=True, text=True, check=True).stdout.split("\0"):
        p = root / f
        if not f or p.is_symlink() or not p.is_file() or f.startswith("reports/"): continue
        with open(p, "rb") as h: first = h.readline(80)
        if f.endswith(".sh") or re.match(rb"#!.*\b(ba)?sh\b", first): yield f

def main(a):
    n = bad = 0
    for f in a or scripts():
        n += 1
        for line in sorted(set(faults((Path(f) if a else root / f).read_text(errors="replace")))): bad += 1; print(f"sh32: {f}:{line}: an apostrophe in the words of ${{...}}: macOS's sh cannot read it")
    print(f"sh32: {n} scripts, {bad} faults"); return 1 if bad else 0
if __name__ == "__main__": sys.exit(main(sys.argv[1:]))
