#!/usr/bin/env python3
"""Builds reports/production/ledger.md from production.tsv and reports/ledger.tsv.

    git fetch origin main && python3 -I checks/ledger/build.py && python3 -I checks/ledger/production.py

production.tsv: platforms (comma list or "all")  item  colour  file  anchor  note.
A cell is kept only while `anchor` is in `file` at the ref (file "absent": red while no tracked file has `anchor` in its
name). A cell without a line is "nobody". Red outweighs green; then run, device, nobody (the last three need no anchor:
file "-"). The ten blockers are in blockers.md.
"""
import csv, subprocess, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
REF = sys.argv[sys.argv.index("--ref") + 1] if "--ref" in sys.argv else "origin/main"
PLATFORMS = {"mac": "Mac", "ios": "iPhone", "watch": "Apple Watch", "android": "Android", "wear": "Wear", "windows": "Windows",
             "linux": "Linux", "safari": "Safari ext.", "chrome": "Chrome ext.", "edge": "Edge ext.", "firefox": "Firefox ext.",
             "wasm": "Wasm app"}
ITEMS = {"F": "Features of the releases to 26.9", "U": "Moves across and back, mixed devices sync, side by side nothing fights (decision 73; ships first)",
         "I": "Upgrade in place of the released app, its store read where it lies (decision 74)", "S": "Secrets, Lock, decoy, no dumps",
         "T": "No stand-in or test door", "C": "Core = Rust, building compiler", "P": "Speed and size", "L": "Look as the Mac app",
         "M": "Massive testing", "H": "Real hardware", "R": "Store rules", "D": "Docs, clean build",
         "E": "Owner's steps: release build, signing, store files (shown, not counted)",
         "V": "Re-proved on Blood 0.0.27", "K": "Stack searched with a stack of its own", "G": "The gate"}
MARK = {"released": "as released", "green": "🟢", "red": "🔴", "run": "run", "device": "device", "nobody": "nobody"}
RANK = {"red": 5, "released": 4, "green": 3, "run": 2, "device": 1, "nobody": 0}


def git(*a):
    return subprocess.run(["git", "-C", str(ROOT), *a], check=True, capture_output=True, text=True, errors="replace").stdout


tracked = git("ls-tree", "-r", "--name-only", REF).splitlines()
_text, _sha = {}, {}


def cite(path, anchor):
    if path == "-":
        return "", ""
    if ":" in path:  # "commit:path", a report at a pushed commit that is not on main (Linux, the coordinator, 31 December)
        sha, rel = path.split(":", 1)
        r = subprocess.run(["git", "-C", str(ROOT), "show", f"{sha}:{rel}"], capture_output=True, text=True, errors="replace")
        return (f"`{rel}` at `vulti-wip/linux-files`", sha[:8]) if r.returncode == 0 and anchor in r.stdout else None
    if path == "absent":
        return None if any(anchor in f for f in tracked) else ("no file `" + anchor + "`", "")
    if path not in _text:
        _text[path] = git("show", f"{REF}:{path}").splitlines() if path in tracked else []
    for i, line in enumerate(_text[path]):
        if anchor in line:
            sha = git("blame", "-L", f"{i + 1},{i + 1}", "--porcelain", REF, "--", path).split()[0][:8]
            return f"`{path}`", sha
    return None


cells, stale = {}, []
for line in (HERE / "production.tsv").read_text().splitlines():
    if not line.strip() or line.startswith("#"):
        continue
    plats, item, colour, path, anchor, note = (line.split("\t") + [""] * 6)[:6]
    assert item in ITEMS and colour in MARK and (path != "-" or colour not in ("green", "red")), line
    where = cite(path, anchor)
    for p in PLATFORMS if plats == "all" else plats.split(","):
        assert p in PLATFORMS, line
        if where is None:
            stale.append((p, item, path))
        else:
            cells.setdefault((p, item), []).append((colour, *where, note))

# The accessibility session's own lines (the same format): its L and R are cells, its four topics a table of their own.
TOPICS = ["accessibility", "input", "text", "languages"]
own = set(cells)  # a newer line of production.tsv stands in place of theirs

ui = {}
UI = "reports/ui/ledger-ui.tsv"
for line in (git("show", f"{REF}:{UI}").splitlines() if UI in tracked else []):
    if not line.strip() or line.startswith("#"):
        continue
    plats, item, colour, path, anchor, note = (line.split("\t") + [""] * 6)[:6]
    where = cite(path, anchor)
    for p in plats.split(","):
        if p not in PLATFORMS:
            continue
        if where is None:
            stale.append((p, item, path))
        elif item in ITEMS and (p, item) not in own:
            cells.setdefault((p, item), []).append((colour, *where, note))
        else:
            ui[(p, item)] = (colour, note)

# The feature ledger's own counts stand beside column F.
counts = {}
for d in csv.DictReader((ROOT / "reports/ledger.tsv").open(), delimiter="\t", quoting=csv.QUOTE_NONE):
    if not d["released"].startswith("n/a"):
        c = counts.setdefault(d["platform"], [0, 0, 0])
        c[0] += 1
        c[1] += d["built"] == "yes"
        c[2] += all(d[x] == "yes" for x in ("built", "linux", "mac", "looks", "faster"))

colour = {(p, i): max((c[0] for c in cells.get((p, i), [])), key=RANK.get, default="nobody") for p in PLATFORMS for i in ITEMS}
main = git("log", "-1", "--format=%h (%cI)", REF, "--", ".", ":!reports/ledger.md", ":!reports/ledger.tsv", ":!checks/ledger",
           ":!reports/production/ledger.md").strip()
n = {k: sum(v == k for (p, i), v in colour.items() if i not in "KGE") for k in MARK}
STEPS = ["## Where we stand on the six steps (decision 77)", "", "| Step | Cells | 🟢 | 🔴 | open |", "|---|---|--:|--:|--:|"]
apps = list(PLATFORMS)
gate = cells.get(("mac", "G"), [])
current = None
for title, items in [("1. Main green", "M"), ("2. Pins to Blood 0.0.27 (compiler suite, core re-proof)", "CV"),
                     ("3. Upgrade and mixed-fleet runs committed", "UI"), ("4. Release check green per platform", "T"),
                     ("5. Separate apps first", "FUSTCPLMHRDV"), ("6. Upgrade in place", "IH")]:
    v = [colour[(p, i)] for p in apps for i in items]
    if current is None and any(x != "green" for x in v):
        current = title
    if title.startswith("1.") and gate:
        # Step 1 is the gate's own line, not a column: met at a commit, and how far main has gone past it.
        sha = gate[0][3].split()[-1]
        since = len(git("log", "--format=%h", f"{sha}..{REF}", "--", ".", ":!reports", ":!checks").split())
        STEPS.append(f"| {title} | gate | met at `{sha}`; {since} commits outside reports and checks since | | |")
        current = None
        continue
    STEPS.append(f"| {title} | {', '.join(items)} | {v.count('green')} | {v.count('red')} | {len(v) - v.count('green') - v.count('released') - v.count('red')} |")
STEPS += ["", f"**Current step: {current}** (the first whose cells are not all green).", ""]
if (HERE / "steps.md").exists():
    STEPS += [(HERE / "steps.md").read_text().rstrip(), ""]

md = ["# Towards production: the bar, platform by item", "",
      f"Built by `checks/ledger/production.py` from main {main}; do not edit. The bar is point 4 of `BRIEF.md`, plus the release-build (E) and 0.0.27 (V) columns. Nothing here says "
      "ready, secure, verified or equivalent.", "",
      "🟢 a report shows the whole item ran there, with counts. 🔴 a report shows it failing or missing. **run**: a check exists "
      "and has not been run or reported there. **device**: needs a device (which and what: below). **nobody**: no check or no "
      "owner of one (who should: below). **as released**: the released app has it alike and decision 55 keeps it. "
      "Column **E** is the owner's: shown, not counted. The extensions rewritten in Blood are a plan and no condition: left out. "
      "", "",
      f"**{n['green']} green, {n['released']} as released, {n['red']} red, {n['run']} run, {n['device']} device, {n['nobody']} nobody.**", "", *STEPS,
      "| Platform | " + " | ".join(i for i in ITEMS if i not in "KG") + " | Rows built / fully evidenced |", "|---|" + "---|" * (len(ITEMS) - 2) + "---|"]
for p, title in PLATFORMS.items():
    key = "chrome" if p in ("edge", "firefox") else p
    c = counts.get(key)
    tail = "" if p in ("edge", "firefox") else f"{c[1]} / {c[2]} of {c[0]}" if c else ""
    # Memory cells: heap only until a report shows the stack searched with a stack of its own (item "K" lines).
    row = [MARK[colour[(p, i)]] + ("" if i != "S" or (p, "K") in cells else " heap") for i in ITEMS if i not in "KG"]
    md.append(f"| {title} | " + " | ".join(row) + f" | {tail} |")
md += ["", "Columns: " + "; ".join(f"**{k}** {v.lower()}" for k, v in ITEMS.items() if k not in "KG") + ". **S** marked *heap*: the stack has not been searched with a stack of its own.", ""]
blockers = HERE / "blockers.md"
if blockers.exists():
    md += [blockers.read_text().rstrip(), ""]
md += ["## Accessibility, input, text, languages (the accessibility session's lines, `reports/ui/ledger-ui.md`)", "",
       "| Platform | " + " | ".join(t.capitalize() for t in TOPICS) + " |", "|---|" + "---|" * len(TOPICS)]
md += [f"| {title} | " + " | ".join(MARK.get(ui.get((p, t), ("nobody",))[0], "nobody") for t in TOPICS) + " |"
       for p, title in PLATFORMS.items() if any((p, t) in ui for t in TOPICS)]
md += [""] + [f"- {PLATFORMS[p]}, {t}: {c}; {note}" for (p, t), (c, note) in ui.items() if c != "green"] + [""]
md += ["## What each cell rests on", ""]
for i, title in ITEMS.items():
    if i == "G":
        continue
    md += [f"### {i}: {title}", ""]
    seen = {}
    for p in PLATFORMS:
        for col, path, sha, note in cells.get((p, i), []):
            seen.setdefault((col, path, sha, note), []).append(PLATFORMS[p])
    md += [f"- {MARK[col]} {', '.join(ps)}: {note}" + (f" ({path}{' ' + sha if sha else ''})" if path else "") for (col, path, sha, note), ps in seen.items()]
    bare = [PLATFORMS[p] for p in PLATFORMS if (p, i) not in cells]
    if bare:
        md.append(f"- nobody {', '.join(bare)}: not judged")
    md.append("")
if stale:
    md += ["## Citations not on main (not counted)", ""] + [f"- {p} {i}: `{f}`" for p, i, f in stale]
(ROOT / "reports/production/ledger.md").write_text("\n".join(md).rstrip() + "\n")
print(n, "stale:", len(stale))
for s in stale:
    print("  ", *s)
