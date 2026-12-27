#!/usr/bin/env python3
"""Every text the screens show is one the Swift app has: a key of i18n/words.

  words.py <clone of vultisig/vulti at 3f6bfc16>

The texts are found as they stand in the code: t("..."), with("..."), count(n, "...")
and the words given to say_button, notice and section. Prints what no table has.
"""
import json, re, sys
from pathlib import Path

i18n = Path(sys.argv[1]) / "i18n"
known = set()
for f in ["words/de.json", "words/en.json", "core.json"]: known |= set(json.loads((i18n / f).read_text()))
here = Path(__file__).parent
STR = r'"((?:[^"\\$]|\\.)*)"'
used = {}
for f in [*here.glob("*.blood"), *here.glob("core/*.blood"), *here.glob("screens/*.blood")]:
    if f.name in ("walk.blood", "main.blood"): continue
    for n, line in enumerate(f.read_text().splitlines(), 1):
        if line.lstrip().startswith("//"): continue
        found = re.findall(rf'\.(?:t|with)\({STR}', line) + re.findall(rf'\.count\([^"]*?, {STR}', line)
        # s.t(if a { "x" } else { "y" }), and buttons, whose words are looked up inside.
        for m in re.finditer(r'\.t\(if (.*?)\)', line): found += re.findall(rf'\{{ {STR} \}}', m[1])
        m = re.search(r'say_button\(s, mut v, "[^"]*", (.*?), \.(?:Primary|Quiet|Word|Link|Danger|Secondary)', line)
        if m: found += re.findall(STR, m[1])
        for t in found: used.setdefault(t, f"{f.relative_to(here)}:{n}")
# What another system says instead (core/os.blood).
seam = here / "core/os.blood"
for n, line in enumerate(seam.read_text().splitlines(), 1):
    if line.startswith(("    (", "const ")) and "//" not in line: [used.setdefault(t, f"core/os.blood:{n}") for t in re.findall(STR, line) if len(t) > 1]
missing = {t: w for t, w in used.items() if t and t not in known}
for t, w in sorted(missing.items(), key=lambda x: x[1]): print(f"{w}: {t}")
print(f"{len(used)} texts, {len(missing)} in no table")
