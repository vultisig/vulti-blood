#!/usr/bin/env python3
"""Writes reports/mac/ffi-inventory.{md,tsv} and coverage.md from inventory.py's JSON and coverage.tsv.

  report.py <vulti checkout> <inventory.json> <reports/mac>

coverage.tsv is written by reading both sources, not by a program:
id, feature, secrets, state, status, where in Blood, what of vulti-core, note.
"""
import json, re, sys
from collections import Counter, defaultdict
from pathlib import Path

root, inv, out = Path(sys.argv[1]), json.load(open(sys.argv[2])), Path(sys.argv[3])
cov = {}
for l in (Path(__file__).with_name("coverage.tsv")).read_text().splitlines():
    c = (l.split("\t") + [""] * 8)[:8]; cov[c[0]] = c
H, A = inv["hits"]["app"], inv["hits"]["macautofill"]
key = lambda i: (i["owner"] + "." if i["owner"] else "") + i["name"]
sites = lambda k: sorted(set(H.get(k, []) + A.get(k, [])), key=lambda s: (s.split(":")[0], int(s.split(":")[1])))
short = lambda s: s.replace("apple/", "").replace("Shared/", "")
CALL = ("function", "constructor", "method")
calls = [i for i in inv["items"] if i["kind"] in CALL]
used = [i for i in calls if sites(key(i))]
backs = [i for i in inv["items"] if i["kind"] == "callback"]
assert {key(i) for i in used + backs} == set(cov), "coverage.tsv and the inventory differ"

# Reached only with VULTI_RUST on: RustCore.sites, .list, .imports in the Swift.
GATED = {k for k in cov if k.startswith(("EntryIndex.", "LoginImport."))} | set(
    "siteClean siteToStore siteWithoutWww siteLookup siteOfLogin siteLabels entryIndex foldersInOrder foldersInside folderMoved folderNamed "
    "fileType fileSize titleLetter planPasswordImport planImportRows importNotIn newLogin".split())
FEATURES = [("unlock-sessions", "Unlock"), ("vault-session", "Vault session, decoy, activity"), ("list", "List model"), ("items", "Items and edits"),
    ("import-export", "Import, export, backup"), ("generator", "Password generator"), ("health", "Password health"), ("totp", "One-time codes"),
    ("passkeys", "Passkeys"), ("pairing-sync", "Pairing and sync"), ("sharing", "Sharing"), ("cosign", "Co-signers"), ("emergency", "Emergency key"),
    ("ssh", "SSH"), ("quick", "Quick access (locked)"), ("sites", "Sites"), ("pictures", "Pictures"), ("files", "Files"),
    ("agent-tools", "Agent tools: ask-first grants"), ("setup-reshare", "Setup, reshare, add device"), ("vaults-names", "Vault names and slots")]
callback = lambda i: any("KeyProvider" in p[1] for p in i["params"]) or key(i) in ("SessionInitiator.finish",)
sig = lambda i: "(" + ", ".join(f"{a}: {t}" for a, t, _ in i["params"]) + ")" + (" throws" if i["throws"] else "") + (f" -> {i['result']}" if i["result"] else "")

# Types the Mac reaches: named in its Swift, or in a signature or field of what it uses.
types = {i["name"]: i for i in inv["items"] if i["kind"] in ("record", "enum", "error", "object")}
reach, todo = set(), [n for n in types if sites(n)]
words = lambda i: re.findall(r"\w+", " ".join(t for _, t, _ in i["params"]) + " " + i["result"])
for i in used: todo += words(i) + ([i["owner"]] if i["owner"] else [])
while todo:
    n = todo.pop()
    if n in types and n not in reach: reach.add(n); todo += words(types[n])
reach.add("VultiError")

kt = "\n".join(p.read_text(errors="ignore") for d in ("android", "desktop") for p in (root / d).rglob("*.kt"))
def elsewhere(i):
    r, k = [], key(i)
    if inv["hits"]["ios"].get(k) or inv["hits"]["watch"].get(k): r.append("iPhone or watch")
    n = i["name"]
    if i["kind"] in CALL and i["name"] != "init" and re.search(rf"(?<!fun )\b{n}\(", kt): r.append("Kotlin (by name)")
    if inv["hits"]["harness"].get(k): r.append("Mac harness")
    return ", ".join(r) or "nothing found"

with open(out / "ffi-inventory.tsv", "w") as f:
    f.write("id\tkind\tfeature\tsecrets\tstate\tcallback\tonly with VULTI_RUST\tstatus\tBlood\tvulti-core\tnote\tsignature\tcall sites\n")
    for i in used + backs:
        c = cov[key(i)]
        f.write("\t".join([key(i), i["kind"], c[1], c[2], c[3], "yes" if callback(i) or i in backs else "", "yes" if key(i) in GATED else "", *c[4:8], sig(i), " ".join(sites(key(i)))]) + "\n")

STAT = ["covered", "covered-harness", "export_missing", "logic_missing", "glue"]
def table(rows, head):
    return "\n".join(["| " + " | ".join(head) + " |", "|" + "---|" * len(head)] + ["| " + " | ".join(str(c).replace("|", "\\|") for c in r) + " |" for r in rows])
kinds = Counter(i["kind"] for i in inv["items"]); uk = Counter(i["kind"] for i in used); rk = Counter(types[n]["kind"] for n in reach)
n = lambda f: sum(1 for i in used if f(i))
C = lambda i: cov[key(i)]
md = [(Path(__file__).with_name("inventory-head.md")).read_text().rstrip(), "", "## Totals", "",
    table([[a, kinds[k], v, kinds[k] - v] for a, k, v in [("free functions", "function", uk["function"]), ("constructors", "constructor", uk["constructor"]), ("methods", "method", uk["method"]),
        ("**callables**", None, len(used))] if k] + [["**callables**", len(calls), len(used), len(calls) - len(used)], ["callback methods (Swift gives them)", kinds["callback"], len(backs), 0]]
        + [[a, kinds[k], rk[k], kinds[k] - rk[k]] for a, k in [("objects", "object"), ("records", "record"), ("enums", "enum"), ("errors", "error")]],
        ["Item", "In vulti-ffi", "The Mac app uses", "It does not"]), "",
    "Of the callables the Mac app uses:", "",
    f"- **carry secrets:** {n(lambda i: C(i)[2] != 'none')} (in {n(lambda i: C(i)[2] == 'in')}, out {n(lambda i: C(i)[2] == 'out')}, both {n(lambda i: C(i)[2] == 'inout')})",
    f"- **call back into Swift:** {n(callback)}; **async:** 0",
    f"- **state:** {n(lambda i: C(i)[3] == 'makes')} make an object, {n(lambda i: C(i)[3] == 'reads')} read one, {n(lambda i: C(i)[3] == 'changes')} change one, {n(lambda i: C(i)[3] == 'none')} hold nothing",
    f"- **can throw:** {n(lambda i: i['throws'])}",
    f"- **reached only with `VULTI_RUST` on:** {n(lambda i: key(i) in GATED)} (a Release build has it off and uses the Swift that was there)", ""]
md.append("## By feature\n")
rows = []
for f, name in FEATURES:
    u = [i for i in used if C(i)[1] == f]
    rows.append([f"[{name}](#{re.sub(r'[^a-z0-9 -]', '', name.lower()).replace(' ', '-')})", len(u), sum(len(sites(key(i))) for i in u), sum(C(i)[2] != "none" for i in u), sum(callback(i) for i in u), sum(C(i)[3] != "none" for i in u)])
md += [table(rows, ["Feature", "Callables", "Call sites", "With secrets", "Call back", "Touch an object"]), ""]
for f, name in FEATURES:
    u = [i for i in used if C(i)[1] == f]
    r = []
    for i in u:
        s = [short(x) for x in sites(key(i))]
        r.append([f"`{key(i)}`" + (" †" if key(i) in GATED else ""), C(i)[2], C(i)[3], "yes" if callback(i) else "", ", ".join(s[:4]) + (f" and {len(s) - 4} more" if len(s) > 4 else "")])
    md += [f"### {name}\n", table(r, ["Call", "Secrets", "State", "Calls back", "Call sites"]), ""]
md += ["## Callbacks\n", table([[f"`{key(i)}`", C(i)[2], C(i)[7]] for i in backs], ["Swift gives", "Secrets", "Note"]), "",
    "## What the Mac app does not use\n", "\"Kotlin (by name)\" means the name is called somewhere in `android/` or `desktop/`: a method there may be another type's.\n",
    table([[f"`{key(i)}`", i["kind"], elsewhere(i)] for i in calls if not sites(key(i))], ["Item", "Kind", "Used by"]), "",
    "Types it does not reach: " + (", ".join(f"`{t}`" for t in types if t not in reach) or "none") + ".", "",
    "## Types it reaches\n"] + [f"- **{k}s:** " + ", ".join(f"`{t}`" for t in types if t in reach and types[t]["kind"] == k) for k in ("object", "record", "enum", "error")]
(out / "ffi-inventory.md").write_text("\n".join(md) + "\n")

md = []
tot = Counter(C(i)[4] for i in used)
suffix = [key(i) for i in used if re.search(r"[Ss]uffix|site roots|normalised hosts", C(i)[7])]
md += ["## Totals\n", table([
    ["**Covered**", tot["covered"] + tot["covered-harness"], ""], ["with an export made as an interface (`vb_*`)", tot["covered"], ""], ["with an export made for a test harness", tot["covered-harness"], "takes keys or a whole session as bytes, random bytes as input"],
    ["**Export missing**", tot["export_missing"], "the logic is in Blood, in pieces or inside"], ["**Logic missing**", tot["logic_missing"], f"in vulti-ffi alone {n(lambda i: C(i)[4] == 'logic_missing' and 'ffi:' in C(i)[7])}, in vulti-core {n(lambda i: C(i)[4] == 'logic_missing' and 'core:' in C(i)[7])} (one is in both)"],
    ["**Only glue**", tot["glue"], "a field, a constant, or reading and writing its own object"], ["**All**", len(used), ""]], ["Status", "Callables", ""]), "",
    f"{len(suffix)} calls need the Public Suffix List, by their notes: " + ", ".join(f"`{s}`" for s in suffix) + ".", "", "## By feature\n"]
rows = []
for f, name in FEATURES:
    c = Counter(C(i)[4] for i in used if C(i)[1] == f); rows.append([name, sum(c.values())] + [c[s] or "" for s in STAT])
md += [table(rows + [["**All**", len(used)] + [tot[s] for s in STAT]], ["Feature", "All", "Covered", "Covered, harness export", "Export missing", "Logic missing", "Glue"]), ""]
for f, name in FEATURES:
    md += [f"### {name}\n", table([[f"`{key(i)}`", C(i)[4].replace("_", " "), C(i)[5], C(i)[7]] for i in used if C(i)[1] == f], ["Call", "Status", "In Blood", "Note"]), ""]
head = Path(__file__).with_name("coverage-head.md").read_text().rstrip()
(out / "coverage.md").write_text(head + "\n\n" + "\n".join(md))
print(dict(tot), "suffix", len(suffix), "secrets", n(lambda i: C(i)[2] != "none"), "callbacks", n(callback))
print("types", {k: (kinds[k], rk[k]) for k in ("object", "record", "enum", "error")})
