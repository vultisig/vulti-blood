#!/usr/bin/env python3
"""parts.py: the notices of one app, made from THIRD-PARTY-NOTICES.md by checks/notices/parts.txt, and the program held to them.
   parts.py put PLATFORM FOLDER           THIRD-PARTY-NOTICES.md with that platform's rows and words alone, NOTICE and LICENSE
   parts.py print PLATFORM                the first of them
   parts.py linked PLATFORM FILE ... [--part]    FILE: what the program was linked from or its linker's map, with Blood's function names in it. Fails when something is
                                          linked that no line of parts.txt knows or whose row this platform lacks. A row whose code is not there is said; with --exact it fails too. --part: a program
                                          that holds a part of the app (an extension, a helper), where that is no news. --if-named: a program without names is let through, and said
   parts.py table                         every row has one line and every line one row; the licences' words are there
   parts.py blood REPOSITORY COMMIT ...   every file that Blood's own notices name, of what an app takes from there, has a line
Platforms: mac ios watch wasm android wear linux windows."""
import os, re, subprocess, sys
from pathlib import Path
root = Path(__file__).resolve().parents[2]; ALL = "mac ios watch wasm android wear linux windows agent".split()
# What an app takes from Blood's repository besides std and the runtime (blood/ui_app/workspace.sh).
TAKEN = "abi ui verify image objc cbor color gpu motion".split()
# A chapter of the licences' words: what its rows' licence cell has.
WORDS = {"MIT License": r"\bMIT\b", "Apache License 2.0": "Apache-2.0", "LLVM Exceptions": "LLVM Exceptions", "BSD-3-Clause": "BSD-3-Clause", "BSD License (Zstandard)": "Zstandard's", "Unicode License V3": "Unicode License",
         "HPND-sell-variant": "HPND", "FDLIBM": "FDLIBM", "Mozilla Public License": "MPL-2.0", "zlib/libpng": "zlib"}


def die(s): sys.exit(f"notices: {s}")


class Table:
    def __init__(self, text):
        self.rows, self.own, self.blood, self.files, self.absent = [], set(), set(), {}, []
        for l in text.splitlines():
            if not l or l[0] == "#": continue
            kind, rest = l.split(" ", 1)
            if kind == "row":
                on, begins, what = [x.strip() for x in rest.split(" | ", 2)] if rest.count(" | ") >= 2 else die(f"not a row: {l}")
                on = ALL if on == "all" else [] if on == "none" else on.split()
                if set(on) - set(ALL): die(f"no such platform: {l}")
                self.rows.append((on, begins, None if what == "-" else what))
            elif kind == "own": self.own |= set(rest.split())
            elif kind == "blood": self.blood |= set(rest.split())
            elif kind == "file":
                f, to = rest.split(" | ", 1); self.files[f] = to
                if to.startswith("absent "): self.absent.append((f, re.compile(to[7:])))
            else: die(f"what is {kind}?")

    def line(self, cells):
        """The line of a row of the notices."""
        hit = [r for r in self.rows if cells[0].startswith(r[1]) or (len(cells) == 4 and cells[1].startswith(r[1]))]
        if len(hit) != 1: die(f"{len(hit)} lines of parts.txt for the row: {cells[0][:90]}")
        return hit[0]


table = Table((root / "checks/notices/parts.txt").read_text("utf-8"))


def cells(l): return [c.strip() for c in l.strip().strip("|").split("|")]


def chapters(text):
    """(heading, lines) of the file."""
    out = [("", [])]
    for l in text.split("\n"):
        if re.match(r"#+ ", l): out.append((l, []))
        else: out[-1][1].append(l)
    return out


UNREAD = "No outside cryptographer has reviewed this app. "


def worded(text):
    """The file as this build says it: without the word that nobody has read the app, once the owner has said VULTI_REVIEWED=yes for a release build (release/lib.sh, vb_reviewed)."""
    if text.count(UNREAD) != 1: die(f"THIRD-PARTY-NOTICES.md does not say once: {UNREAD}")
    return text.replace(UNREAD, "") if os.environ.get("VB_KIND") == "release" and os.environ.get("VULTI_REVIEWED") == "yes" else text


def made(platform, text=None):
    """The notices for one platform: rows that are not its own are left out, a table without rows and the words of a licence without rows too."""
    text = (root / "THIRD-PARTY-NOTICES.md").read_text("utf-8") if text is None else text
    if platform is None: return text
    out, kept = [], []
    for head, lines in chapters(text):
        name = head.lstrip("# ")
        if head.startswith("### "):
            want = [w for k, w in WORDS.items() if name.startswith(k)]
            if len(want) != 1: die(f"which rows is the chapter '{name}' for?")
            if any(re.search(want[0], c) for c in kept): out += [head] + lines
            continue
        body, i, had, left = [], 0, 0, 0
        while i < len(lines):
            if not lines[i].startswith("|"): body.append(lines[i]); i += 1; continue
            t = []
            while i < len(lines) and lines[i].startswith("|"): t.append(lines[i]); i += 1
            mine = [l for l in t[2:] if platform in table.line(cells(l))[0]]; had += len(t) - 2; left += len(mine); kept += [cells(l)[-1] for l in mine]
            body += t[:2] + mine if mine else []
        if not had or left: out += ([head] if head else []) + body
    return worded(re.sub(r"\n{3,}", "\n\n", "\n".join(out)))


def names(files):
    b = b"\0".join(f.read_bytes() for p in files for f in (sorted(p.rglob("*.ll")) if p.is_dir() else [p]))
    return {n.decode() for n in re.findall(rb"blood\$([A-Za-z0-9_.<>]+)", b)}, b


def linked(platform, files):
    got, b = names(files); faults, spare = [], []
    if len(got) < 20: die(f"{files[0]} has no names of Blood's functions in it: stripped?")
    seen = {}
    for n in got:
        top = re.sub(r"^(vulti_(app|mac)|agent_net)_", "", n.split(".")[0]); seen.setdefault(top, n)
    for top, n in sorted(seen.items()):
        known = top in table.own or top in table.blood or any(w and not w.startswith("data:") and re.search(w, n) for _, _, w in table.rows)
        if not known: faults.append(f"{top} is linked ({n}) and parts.txt has no line for it: whose work is it?")
    for on, begins, what in table.rows:
        if not what: continue
        there = what[5:].encode() in b if what.startswith("data:") else any(re.search(what, n) for n in got)
        if there and platform not in on: faults.append(f"linked, and its notice is not in this app: {begins}")
        if not there and platform in on: spare.append(f"not linked, and this app gives notice of it: {begins}")
    for f, r in table.absent:
        n = next((n for n in got if r.search(n)), None)
        if n: faults.append(f"Blood's {f} is linked ({n}) and parts.txt says it is not: it needs a row")
    return got, faults, spare


def main(a):
    if not a or a[0] not in ("put", "print", "linked", "table", "blood"): sys.exit(__doc__)
    if a[0] in ("put", "print", "linked") and (len(a) < 2 or a[1] not in ALL): die("which platform? " + " ".join(ALL))
    if a[0] == "print": sys.stdout.write(made(a[1])); return 0
    if a[0] == "put":
        to = Path(a[2]); to.mkdir(parents=True, exist_ok=True); (to / "THIRD-PARTY-NOTICES.md").write_text(made(a[1]), "utf-8")
        for f in ("NOTICE", "LICENSE"): (to / f).write_bytes((root / f).read_bytes())
        print(f"notices: {a[1]}: {sum((to / f).stat().st_size for f in ('THIRD-PARTY-NOTICES.md', 'NOTICE', 'LICENSE'))} bytes in three files"); return 0
    if a[0] == "linked":
        files = [Path(x) for x in a[2:] if not x.startswith("--")]
        if "--if-named" in a and len(names(files)[0]) < 20: print(f"notices: {files[0].name} has no names in it, so it was NOT compared with the notices: checks/notices/linked.sh compiles the same sources and does"); return 0
        got, faults, spare = linked(a[1], files)
        if "--exact" in a: faults += spare
        elif "--part" not in a: [print(f"notices: {x}") for x in spare]
        said = f"{a[1]}: {len(got)} functions of Blood's"
    elif a[0] == "table":
        text = made(None); rows = [cells(l) for _, ls in chapters(text) for i, l in enumerate(ls) if l.startswith("|") and i > 1 and not (set(l) <= set("|-")) and not (i + 1 < len(ls) and set(ls[i + 1]) <= set("|-") and ls[i + 1])]
        used = [table.line(r) for r in rows]; faults = [f"parts.txt has a line for no row: {b}" for o, b, w in table.rows if not any(u[1] == b for u in used)]
        for f, to in table.files.items():
            if to != "tests" and not to.startswith("absent ") and not any(to == r[1] for r in table.rows): faults.append(f"the file {f} is sent to a row that is not there: {to}")
        for p in ALL:
            t = made(p); lic = [cells(l)[-1] for l in t.split("\n") if l.startswith("| ")]
            for k, w in WORDS.items():
                if any(re.search(w, c) for c in lic) != any(h.lstrip("# ").startswith(k) for h, _ in chapters(t)): faults.append(f"{p}: a row's licence without its words, or the other way about: {k}")
        said = f"{len(rows)} rows, {len(table.rows)} lines"
    else:
        faults, n = [], 0
        for c in a[2:]:
            t = subprocess.run(["git", "-C", a[1], "show", f"{c}:THIRD-PARTY-NOTICES.md"], capture_output=True, text=True, check=True).stdout
            for f in sorted(set(re.findall(r"`((?:std|pkg|compiler/llvm/runtime)/[A-Za-z0-9_./-]*)`", t))):
                if f.endswith(("_tests.blood", "/fixtures/")) or (f.startswith("pkg/") and f.split("/")[1] not in TAKEN): continue
                n += 1
                if not any(f == k or (k.endswith("/") and f.startswith(k)) for k in table.files): faults.append(f"Blood's notices at {c[:9]} name {f}, and parts.txt has no line for it")
        said = f"{n} files that Blood gives notice of"
    for f in faults: print(f"notices: {f}", file=sys.stderr)
    print(f"notices: {said}, faults={len(faults)}"); return 1 if faults else 0


if __name__ == "__main__": sys.exit(main(sys.argv[1:]))
