#!/usr/bin/env python3
"""tidy.py <folder>...: std's `sort_by` becomes blood/ui_app/tidy's in every source under the folders; the count is said, and what it cannot read is an error."""
import re, sys
from pathlib import Path

n = 0
for folder in sys.argv[1:]:
    for f in sorted(Path(folder).rglob("*.blood")):
        if f.name == "tidy.blood" or f.name.endswith("_tests.blood") or "tests" in f.parts or "picture_key" in f.parts: continue
        old = f.read_text()
        new = re.sub(r"\bstd\.slice\.sort_by\(mut ", "tidy.by(mut ", old)
        # xs.sort_by(|..| ..), xs.sort_by({ .. }), xs.sort_by { .. }
        place = r"(?<![\w.\])])([A-Za-z_]\w*(?:\.\w+|\[\w+\])*)"
        new = re.sub(place + r"\.sort_by\(", r"tidy.by(mut \1, ", new)
        new = re.sub(place + r"\.sort_by \{", r"tidy.by(mut \1) {", new)
        left = [l for l in new.splitlines() if "sort_by" in l and "unstable" not in l and not l.lstrip().startswith("//")]
        if left: sys.exit(f"tidy: {f}: {left[0].strip()[:120]}")
        if new != old: n += new.count("tidy.by("); f.write_text(new)
print(f"{n} sorts by tidy.by")
