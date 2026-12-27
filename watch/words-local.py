#!/usr/bin/env python3
"""A TRIAL, not part of the drop-in: the watch app's word lists with only what its Swift can show.

  watch/words-local.py <checkout of vulti> <folder to write words/*.json into>

The app copies i18n/words/*.json whole into every target (1.28 MB in the watch app), keyed by the English text as it
stands in the code (apple/Shared/Core/Words.swift). Kept here, for each language: an entry whose key is a string
literal in one of the Swift files that apple/project.yml gives the target VultiWatch (EVERY literal, not only those in
tr(...): too many rather than too few), or a key of i18n/core.json (the core's ready-made text). Each file is written
as the app's own tool writes it (one space of indent, keys in the file's order), so that only entries go.
The lists in the checkout are not touched. Plain Python 3.
"""
import json, re, sys
from pathlib import Path

app, out = Path(sys.argv[1]), Path(sys.argv[2])
yml = (app / "apple/project.yml").read_text().splitlines()
start = next(i for i, l in enumerate(yml) if l.startswith("  VultiWatch:"))
files = []
for l in yml[start + 1:]:
    if re.match(r"  \S", l): break
    if m := re.match(r"\s+- (?:path: )?(\S+)\s*$", l):
        p = app / "apple" / m[1]
        if p.is_dir(): files += sorted(p.rglob("*.swift"))
        elif p.suffix == ".swift" and "bindings" not in p.parts: files.append(p)
literal = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
keys = set()
for f in files:
    for m in literal.finditer(f.read_text()):
        t = m[1]
        if "\\" in t:   # Swift's escapes, as far as a key can have them; a literal that does not read is no key
            try: t = json.loads('"' + t.replace("\\'", "'") + '"')
            except ValueError: continue
        keys.add(t)
core = json.loads((app / "i18n/core.json").read_text())
keys |= set(core)
out.mkdir(parents=True, exist_ok=True)
before = after = 0
for f in sorted((app / "i18n/words").glob("*.json")):
    table = json.loads(f.read_text())
    kept = {k: v for k, v in table.items() if k in keys}
    text = json.dumps(kept, ensure_ascii=False, indent=1) + "\n"
    (out / f.name).write_text(text)
    before += f.stat().st_size; after += len(text.encode())
    print(f"{f.name}: {len(kept)} of {len(table)} entries, {len(text.encode())} of {f.stat().st_size} bytes")
print(f"{len(files)} Swift files, {len(keys)} literals and core keys; {after} of {before} bytes")
