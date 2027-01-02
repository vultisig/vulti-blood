#!/usr/bin/env python3
"""Every text the screens show is one the Swift app has, a key of i18n/words, or one of ours in every language (blood/i18n/own).

  words.py <clone of vultisig/vulti that holds the commit of VULTI_SRC in release/pins>

  words.py --tables <folder of i18n/words>     the same of the tables that a package is made with: each build that takes words asks it first, and stops

The tables are that commit's, whatever is checked out: the releases take theirs from it. (Against older ones it once said that nothing was missing, while
33 texts had no translation in what was released.)

The texts are found as they stand in the code: t("..."), with("..."), count(n, "...")
and the words given to say_button, notice and section. Prints what no table has, and what of ours nothing asks for.
"""
import json, re, subprocess, sys
from pathlib import Path

here = Path(__file__).resolve().parent
pin = re.search(r"(?m)^VULTI_SRC=([0-9a-f]{40})$", (here.parents[1] / "release/pins").read_text())[1]
folder = Path(sys.argv[2]) if sys.argv[1:2] == ["--tables"] else None
def table(name):
    if folder: return set(json.loads((folder / f"{name}.json").read_text()))
    r = subprocess.run(["git", "-C", sys.argv[1], "show", f"{pin}:i18n/words/{name}.json"], capture_output=True, text=True)
    if r.returncode: sys.exit(f"words.py: {sys.argv[1]} does not hold vultisig/vulti {pin}: {r.stderr.strip()}")
    return set(json.loads(r.stdout))
LANGUAGES = ["de", "es", "fr", "it", "ja", "ko", "nl", "pl", "pt-BR", "zh-Hans"]
known = set.intersection(*map(table, LANGUAGES))
own = {f.stem: json.loads(f.read_text()) for f in sorted((here.parent / "i18n/own").glob("*.json")) if f.stem != "en"}   # English: its singulars alone
theirs = set(known); known |= set.intersection(*map(set, own.values())) | {"Touch ID", "Face ID", "UWB", "Bluetooth"}   # Names, the same in every language
STR = r'"((?:[^"\\$]|\\.)*)"'
used = {}
for f in [*here.glob("*.blood"), *here.glob("core/*.blood"), *here.glob("screens/*.blood"), *here.glob("groups/*.blood"), *here.glob("on_mac/*.blood")]:
    if f.name in ("walk.blood", "main.blood"): continue
    for n, line in enumerate(f.read_text().splitlines(), 1):
        if line.lstrip().startswith("//"): continue
        found = re.findall(rf'\.(?:t|with)\({STR}', line) + re.findall(rf'\.count\([^"]*?, {STR}', line)
        # s.t(if a { "x" } else { "y" }), and buttons, whose words are looked up inside.
        for m in re.finditer(r'\.t\(if (.*?)\)', line): found += re.findall(rf'\{{ {STR} \}}', m[1])
        m = re.search(r'say_button\(s, mut v, "[^"]*", (.*?), \.(?:Primary|Quiet|Word|Link|Danger|Secondary)', line)
        if m: found += re.findall(STR, m[1])
        for t in found: used.setdefault(t, f"{f.relative_to(here)}:{n}")
# A text with a name: t(app.places.UNREAD_SAID). One that is a constant nowhere here is told, for it cannot be looked up.
src = {f: f.read_text() for f in sorted(here.rglob("*.blood")) if "tests" not in f.parts and ".blood" not in f.parts}
# The phones' own sheets say texts of theirs with the same words.
phones = [f.read_text() for d in ("ios/ext", "ios/ui_shell", "android/ui_shell") for f in (here.parents[1] / d).glob("*.blood")]
named = {}
space = lambda f: m[1].split('.')[-1] if (m := re.search(r'(?m)^namespace ([\w.]+)', src[f])) else f.stem
for f, text in src.items():
    for m in re.finditer(rf'(?m)^\s*(?:pub )?const (\w+): str = {STR}\s*(?://.*)?$', text): named.setdefault(m[1], {})[space(f)] = m[2]
unnamed = []
for f, text in src.items():
    for n, line in enumerate(text.splitlines(), 1):
        if line.lstrip().startswith("//"): continue
        for of, name in re.findall(r'\.(?:t|with)\(((?:\w+\.)*)([A-Z][A-Z0-9_]+)[,)]', line):
            # The namespace's own, or that of the one it names; else every one of this name.
            all_of = named.get(name, {})
            one = all_of.get(of.rstrip(".").split(".")[-1] if of else space(f))
            if not all_of: unnamed.append(f"{f.relative_to(here)}:{n}: {name}: no text has this name")
            for x in [one] if one is not None else all_of.values(): used.setdefault(x, f"{f.relative_to(here)}:{n}")
# What stands in the brackets of t(...) and of a button, over as many lines as it takes: t(if a { "x" }
#     else { "y" }). Only what is a value there, "{ ... }" or the whole of it, not what is compared.
def inside(text, at):
    depth, i, q = 1, at, False
    while i < len(text) and depth:
        ch = text[i]
        if q:
            if ch == "\\": i += 1
            elif ch == '"': q = False
        elif ch == '"': q = True
        elif ch in "([{": depth += 1
        elif ch in ")]}": depth -= 1
        i += 1
    return text[at:i - 1]
for f, text in src.items():
    if f.name in ("walk.blood", "main.blood") or f.parent.name not in (here.name, "core", "screens", "groups", "on_mac"): continue
    for m in re.finditer(r"\.(?:t|with)\(|(?<!fn )say_button\(|(?<!fn )asks_banner\(", text):
        got = inside(text, m.end())
        found = re.findall(rf"\{{ {STR} \}}", got) if m[0] != "asks_banner(" else re.findall(rf"\({STR}, ", got)
        # Those with a name too: t(if gone { LOST_ALL } else { SHUT }).
        found += [x for n in re.findall(r"\{ ([A-Z][A-Z0-9_]{2,}) \}", got) for x in named.get(n, {}).values()] if m[0] in (".t(", ".with(") else []
        for x in found:
            if x: used.setdefault(x, f"{f.relative_to(here)}:{text.count(chr(10), 0, m.start()) + 1}")
# What a question's box says on its button and over its field.
for f, text in src.items():
    for x in re.findall(rf"\b(?:go|field): {STR}", text):
        if x: used.setdefault(x, str(f.relative_to(here)))
# The colours of a vault, looked up by their number.
for t in re.findall(STR, re.search(r"fn vault_name\(.*?\n\}", (here / "screens/orbit_art.blood").read_text(), re.S)[0]): used.setdefault(t, "screens/orbit_art.blood")
# A scan's filters and edges, looked up by their number.
for t in re.findall(STR, re.search(r"const FILTERS: [^=]*= \[(.*?)\]", (here / "screens/pdf_scan.blood").read_text(), re.S)[1]): used.setdefault(t, "screens/pdf_scan.blood")
for t in re.findall(STR, re.search(r"let edges = \[(.*?)\]", (here / "screens/pdf_view.blood").read_text(), re.S)[1]): used.setdefault(t, "screens/pdf_view.blood")
for t in re.findall(STR, re.search(r"let names = \[(.*?)\]", (here / "screens/pdf_view.blood").read_text(), re.S)[1]): used.setdefault(t, "screens/pdf_view.blood")
# What Android's own boxes say, by Phone.words(CONTEXT, "...", "...").
for f in sorted((here.parents[1] / "android/ui_shell/java/com/vulti/blood").glob("*.java")):
    for m in re.finditer(rf'\bwords\(\w+, ({STR}(?:, {STR})*)\)', f.read_text()):
        for t in re.findall(STR, m[1]): used.setdefault(t, f.name)
# What another system says instead (core/os.blood).
seam = here / "core/os.blood"
for n, line in enumerate(seam.read_text().splitlines(), 1):
    if line.startswith(("    (", "const ")) and "//" not in line: [used.setdefault(t, f"core/os.blood:{n}") for t in re.findall(STR, line) if len(t) > 1]
missing = {t: w for t, w in used.items() if t and t not in known}
for t, w in sorted(missing.items(), key=lambda x: x[1]): print(f"{w}: {t}")
bad = [f"{l}: not in every language of ours: {t}" for l, d in own.items() for t in set().union(*map(set, own.values())) - set(d)]
bad += unnamed
bad += [f"{l}: other places than in the English: {t}" for l, d in own.items() for t, v in d.items() for x in (v.values() if isinstance(v, dict) else [v]) if sorted(re.findall(r"\{\d\}", t)) != sorted(re.findall(r"\{\d\}", x))]
bad += [f"{l}: the released app has it by now: {t}" for l, d in own.items() for t in d if t in theirs]
bad += [f"{l}: no screen asks for it: {t}" for l, d in own.items() for t in d if t not in used and not any(f'"{t}"' in x for x in [*src.values(), *phones])]
# What of ours is not needed is the tree's own matter, and stops no package.
if folder: bad = [x for x in bad if "the released app has it by now" not in x and "no screen asks for it" not in x]
print("\n".join(bad + [f"{len(used)} texts, {len(missing)} in no table, {len(own)} languages of ours"]))
sys.exit(1 if missing or bad or len(own) != 10 else 0)
