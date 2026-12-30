#!/usr/bin/env python3
"""Builds reports/ledger.md and reports/ledger.tsv from what is in the repository.

    git fetch origin main && python3 -I checks/ledger/build.py [--ref origin/main]

Everything is read from the ref, except this folder's own inputs (read from the working tree):
  evidence.tsv  platform row column value file anchor note   a claim; kept only while `anchor` is in `file`
  presence.tsv  row platform yes|part path note              which released app has the row (paths at vulti 3f6bfc16)
  extras.tsv    platform id feature path                     what a released app has that the Mac's list lacks
  seen          the commit up to which the reports have been read for evidence
The Mac's "built" column also comes straight from reports/ui/screens-plan.md.
"""
import csv, re, subprocess, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
REF = sys.argv[sys.argv.index("--ref") + 1] if "--ref" in sys.argv else "origin/main"
FEATURES = "reports/handoff/mac/baseline-features.md"
PLAN = "reports/ui/screens-plan.md"
OWN = [":!reports/ledger.md", ":!reports/ledger.tsv", ":!checks/ledger"]
COLS = ["built", "linux", "mac", "looks", "faster"]
HEAD = {"built": "Built", "linux": "Tested on Linux", "mac": "Run on a Mac / device", "looks": "Looks right (see key)",
        "faster": "Faster than the released app"}
PLATFORMS = {"mac": "Mac app", "ios": "iOS app", "android": "Android app", "watch": "Apple Watch app", "wear": "Wear OS app",
             "safari": "Safari extension", "autofill": "AutoFill", "chrome": "Chrome extension", "wasm": "Wasm app",
             "linux": "Linux desktop", "windows": "Windows desktop"}
RANK = {"no": 0, "part": 1, "yes": 2}
# Rows of the Mac's list that are not owed on the Mac.
MAC_NA = {16: "the released Mac app does not offer it", 174: "the released Mac app does not offer it"}


def git(*a):
    return subprocess.run(["git", "-C", str(ROOT), *a], check=True, capture_output=True, text=True, errors="replace").stdout


def text(path):
    return git("show", f"{REF}:{path}")


def inputs(name, width):
    p = HERE / name
    if not p.exists():
        return []
    out = []
    for line in p.read_text().splitlines():
        if line.strip() and not line.startswith("#"):
            f = line.split("\t")
            out.append(f + [""] * (width - len(f)))
    return out


_blame, _lines = {}, {}


def lines(path):
    if path not in _lines:
        try:
            _lines[path] = text(path).splitlines()
        except subprocess.CalledProcessError:
            _lines[path] = []
    return _lines[path]


def commit(path, index):
    """(short hash, time) of the line."""
    if path not in _blame:
        out, sha, times = [], None, {}
        for l in git("blame", "--porcelain", REF, "--", path).split("\n"):
            if m := re.match(r"^([0-9a-f]{40}) \d+ \d+", l):
                sha = m[1]
            elif l.startswith("committer-time "):
                times[sha] = int(l.split()[1])
            elif l.startswith("\t"):
                out.append(sha)
        _blame[path] = [(s[:8], times[s]) for s in out]
    return _blame[path][index]


def cite(path, anchor):
    for i, l in enumerate(lines(path)):
        if anchor in l:
            return commit(path, i)
    return None


features, area = {}, ""
for l in lines(FEATURES):
    if l.startswith("### "):
        area = l[4:]
    elif m := re.match(r"^\| (\d+) \| (.*?) \| ", l):
        features[int(m[1])] = (m[2], area)
assert sorted(features) == list(range(1, 222)), "the feature list is not 221 rows"

claims, stale = {}, []
# screens-plan.md: the three lists before "## Every row" and the "## Built" list after it.
part = None
for i, l in enumerate(lines(PLAN)):
    if l.startswith("## "):
        part = {"## Not to be built here": "no", "## Not begun, and who is proposed": "no", "## In part, and what is missing": "part",
                "## Built": "yes"}.get(l)
    m = re.match(r"^\| (\d+) \| |^- \*\*(\d+)\*\* ", l)
    if part and m:
        n = int(m[1] or m[2])
        claims.setdefault(("mac", str(n), "built"), []).append((part, PLAN, *commit(PLAN, i), ""))

# The wasm app's own table of the 221 (made by web-demo/rows.py): its built and tested-on-Linux columns.
# Decision 75 renames web to wasm; the page is read under either name.
DEMO = "reports/wasm/demo.md" if lines("reports/wasm/demo.md") else "reports/web/demo.md"
for i, l in enumerate(lines(DEMO)):
    if m := re.match(r"^\| (\d+) \| .*? \| (works|works, not walked|stand-in|stand-in, not walked|not possible|not in the app) \| ", l):
        state, at = m[2], commit(DEMO, i)
        built = "yes" if state.startswith("works") else "part" if state.startswith("stand-in") else "no"
        claims.setdefault(("wasm", m[1], "built"), []).append((built, DEMO, *at, state))
        if state in ("works", "stand-in"):
            claims.setdefault(("wasm", m[1], "linux"), []).append(("yes" if state == "works" else "part", DEMO, *at, "walked"))

for plat, row, col, value, path, anchor, note in (r[:7] for r in inputs("evidence.tsv", 7)):
    assert plat in PLATFORMS and col in COLS and value in RANK, (plat, row, col, value)
    c = cite(path, anchor) if anchor else None
    if c is None:
        stale.append((plat, row, col, path, anchor))
        continue
    claims.setdefault((plat, row, col), []).append((value, path, *c, note))


def verdict(key):
    found = claims.get(key)
    if not found:
        return ("no evidence", "", "", "")
    # The newest line wins, the worse one of the same moment. For "built", a claim of evidence.tsv (checked against
    # the code) outweighs screens-plan.md.
    found = [f for f in found if f[1] != PLAN] or found
    v = min(found, key=lambda f: (-f[3], RANK[f[0]]))
    return (v[0], v[1], v[2], v[4])


presence = {}
for row, plat, value, path, note in (r[:5] for r in inputs("presence.tsv", 5)):
    presence[(plat, int(row))] = (value, path)
# The Linux and Windows sessions' own reading of the released desktop app replaces ours.
for plat in ("linux", "windows"):
    page = lines(f"reports/{plat}/released-rows.tsv")[1:]
    if page:
        presence = {k: v for k, v in presence.items() if k[0] != plat}
    for l in page:
        f = l.split("\t")
        if len(f) > 2 and f[0].isdigit() and f[2] in ("has", "differs"):
            presence[(plat, int(f[0]))] = ("yes", f"reports/{plat}/released-rows.tsv")
extras = {}
for plat, ident, name, path in (r[:4] for r in inputs("extras.tsv", 4)):
    extras.setdefault(plat, []).append((ident, name, path))


def rows_of(plat):
    """(id, feature, released) in scope of the platform."""
    if plat == "mac":
        for n, (name, _) in features.items():
            yield str(n), name, "n/a: " + MAC_NA[n] if n in MAC_NA else "yes"
    else:
        for n, (name, _) in features.items():
            # The wasm app is ours, no released app: it is held against the whole list.
            if plat == "wasm":
                yield str(n), name, "demo"
            elif (plat, n) in presence:
                yield str(n), name, presence[(plat, n)][0]
    for ident, name, path in extras.get(plat, []):
        yield ident, name, "extra"


ledger = {p: [(i, name, rel, {c: verdict((p, i, c)) for c in COLS}) for i, name, rel in rows_of(p)] for p in PLATFORMS}


def scoped(p):
    return [r for r in ledger[p] if not r[2].startswith("n/a")]


def full(r):
    return all(r[3][c][0] == "yes" for c in COLS)


def score(r):
    v = [r[3][c][0] for c in COLS]
    return (sum({"yes": 1, "part": 0.5}.get(x, 0) for x in v), [RANK.get(x, 0) for x in v],
            0 if "-" not in r[0] else 1, int(r[0].split("-")[-1]))


before = {}
old = ROOT / "reports/ledger.tsv"
if old.exists():
    for d in csv.DictReader(old.open(), delimiter="\t", quoting=csv.QUOTE_NONE):
        before.setdefault(d["platform"], 0)
        before[d["platform"]] += not d["released"].startswith("n/a") and all(d[c] == "yes" for c in COLS)

with old.open("w") as f:
    w = csv.writer(f, delimiter="\t", lineterminator="\n", quoting=csv.QUOTE_NONE, escapechar="\\")
    w.writerow(["platform", "id", "feature", "released"] + [x for c in COLS for x in (c, c + "_file", c + "_commit", c + "_note")])
    for p, rows in ledger.items():
        for i, name, rel, v in rows:
            w.writerow([p, i, name, rel] + [x for c in COLS for x in v[c]])

main = git("log", "-1", "--format=%h (%cI)", REF, "--", ".", *OWN).strip()
seen = (HERE / "seen").read_text().strip() if (HERE / "seen").exists() else ""
unread = git("diff", "--name-only", f"{seen}..{REF}", "--", "reports", "blood/ui_app/tests", "android", "web-demo", "wasm", *OWN).split() if seen else []

md = ["# The ledger: how far each platform is", "",
      f"Built by `checks/ledger/build.py` from main {main}; do not edit. Released app: vultisig/vulti `3f6bfc16`. "
      "Every cell with a value has its file and commit in `ledger.tsv` and in the source lists below.", "",
      "**Reading it.** *yes* needs a cited line that is still in the repository; *part* is some of the feature; *no* is a cited "
      "failure or difference; *no evidence* is neither. A test is cited, not rerun by this script. An emulator is not a device; "
      "a run of the Swift app over the Blood core is not a run of the Blood app. *Fully evidenced* is yes in all five.", "",
      "**Looks right** (decision 61): on the Mac, looks like the released Mac app; on every other platform, draws as the "
      "Blood Mac app does, not as that platform's released app. **Faster** is against the released app of the platform. "
      "Linux desktop: the cloud machines are the target (decision 60). Windows: a run under Wine is not a run on Windows.", "",
      "**The bar is the released apps** (decision 67), and they differ from the pin `3f6bfc16` the rows were read at. Only "
      "differences a session has written down are counted (so far rows 72-114 and 208-212, `reports/ui/screens-b.md`).", "",
      "## Counts (yes, +part)", "",
      "| Platform | Rows in scope | " + " | ".join(HEAD[c] for c in COLS) + " | Fully evidenced |",
      "|---|--:|" + "--:|" * 6]
for p, title in PLATFORMS.items():
    rows = scoped(p)
    cells = []
    for c in COLS:
        y = sum(r[3][c][0] == "yes" for r in rows)
        q = sum(r[3][c][0] == "part" for r in rows)
        cells.append(f"{y}" + (f" (+{q})" if q else ""))
    md.append(f"| {title} | {len(rows)} | " + " | ".join(cells) + f" | {sum(map(full, rows))} |")
md += ["", "The wasm app is held against the whole list (it is no released app).", "", "## The ten rows furthest from done", ""]
for p, title in PLATFORMS.items():
    rows = sorted(scoped(p), key=score)
    if not rows:
        continue
    level = sum(score(r)[:2] == score(rows[0])[:2] for r in rows)
    md += [f"### {title}", ""]
    if level > 10:
        md += [f"{level} rows are level at the bottom; the first ten by number.", ""]
    md += ["| # | Feature | " + " | ".join(COLS) + " |", "|---|---|" + "---|" * 5]
    md += [f"| {r[0]} | {r[1]} | " + " | ".join(r[3][c][0] for c in COLS) + " |" for r in rows[:10]]
    md.append("")
if stale:
    md += ["## Citations that no longer hold (not counted)", ""]
    md += [f"- {p} {r} {c}: `{path}`" for p, r, c, path, _ in stale] + [""]
for p, title in PLATFORMS.items():
    if not ledger[p]:
        continue
    keys = {}
    md += [f"## {title}: every row", "", "| # | Feature | " + " | ".join(COLS) + " |", "|---|---|" + "---|" * 5]
    for i, name, rel, v in ledger[p]:
        if rel.startswith("n/a"):
            md.append(f"| {i} | {name} | {rel} |||||")
            continue
        cells = []
        for c in COLS:
            value, path, sha, note = v[c]
            cells.append(value + (f" [{keys.setdefault((path, sha), len(keys) + 1)}]" if path else ""))
        md.append(f"| {i} | {name} | " + " | ".join(cells) + " |")
    if keys:
        md += ["", "Sources: " + "; ".join(f"[{n}] `{path}` {sha}" for (path, sha), n in keys.items())]
    md.append("")
(ROOT / "reports/ledger.md").write_text("\n".join(md).rstrip() + "\n")

for p in PLATFORMS:
    now = sum(map(full, scoped(p)))
    print(f"{p}: {len(scoped(p))} rows, {now} fully evidenced" + (f" (was {before[p]})" if p in before and before[p] != now else ""))
print(f"stale citations: {len(stale)}; files changed since the evidence was read ({seen or 'never'}): {len(unread)}")
for u in unread:
    print("  " + u)
