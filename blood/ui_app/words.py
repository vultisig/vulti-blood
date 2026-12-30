#!/usr/bin/env python3
"""Every text the screens show is one the Swift app has, a key of i18n/words, or one of ours in every language (blood/i18n/own).

  words.py <clone of vultisig/vulti at 3f6bfc16>

The texts are found as they stand in the code: t("..."), with("..."), count(n, "...")
and the words given to say_button, notice and section. Prints what no table has, and what of ours nothing asks for.
"""
import json, re, sys
from pathlib import Path

i18n = Path(sys.argv[1]) / "i18n"
known = set()
for f in ["words/de.json", "words/en.json", "core.json"]: known |= set(json.loads((i18n / f).read_text()))
here = Path(__file__).resolve().parent
own = {f.stem: json.loads(f.read_text()) for f in sorted((here.parent / "i18n/own").glob("*.json"))}
theirs = set(known); known |= set.intersection(*map(set, own.values())) | {"Touch ID", "Face ID"}   # Apple's names, the same in every language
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
# The colours of a vault, looked up by their number.
for t in re.findall(STR, re.search(r"fn vault_name\(.*?\n\}", (here / "screens/orbit_art.blood").read_text(), re.S)[0]): used.setdefault(t, "screens/orbit_art.blood")
# What another system says instead (core/os.blood).
seam = here / "core/os.blood"
for n, line in enumerate(seam.read_text().splitlines(), 1):
    if line.startswith(("    (", "const ")) and "//" not in line: [used.setdefault(t, f"core/os.blood:{n}") for t in re.findall(STR, line) if len(t) > 1]
missing = {t: w for t, w in used.items() if t and t not in known}
for t, w in sorted(missing.items(), key=lambda x: x[1]): print(f"{w}: {t}")
bad = [f"{l}: not in every language of ours: {t}" for l, d in own.items() for t in set().union(*map(set, own.values())) - set(d)]
bad += [f"{l}: other places than in the English: {t}" for l, d in own.items() for t, x in d.items() if sorted(re.findall(r"\{\d\}", t)) != sorted(re.findall(r"\{\d\}", x))]
bad += [f"{l}: the released app has it by now: {t}" for l, d in own.items() for t in d if t in theirs]
bad += [f"{l}: no screen asks for it: {t}" for l, d in own.items() for t in d if t not in used]
print("\n".join(bad + [f"{len(used)} texts, {len(missing)} in no table, {len(own)} languages of ours"]))
sys.exit(1 if missing or bad or len(own) != 10 else 0)
