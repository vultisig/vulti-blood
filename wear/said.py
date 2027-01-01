#!/usr/bin/env python3
"""said.py test|release PACKAGE...     a Wear package (.apk, .aab) says on its pages that it is a test build, or does not, as it is meant to.
Red for a release that says it, for a test build that does not, and for a package with no code to look at."""
import sys, zipfile
WORDS = b"TEST BUILD. Test vaults only."
if len(sys.argv) < 3 or sys.argv[1] not in ("test", "release"): sys.exit(__doc__)
want = sys.argv[1] == "test"
for p in sys.argv[2:]:
    with zipfile.ZipFile(p) as z:
        code = [z.read(n) for n in z.namelist() if n.endswith(".dex")]
    if not code: sys.exit(f"said: {p}: no code in it")
    if (said := any(WORDS in c for c in code)) != want:
        sys.exit(f"said: {p}: " + ("a release says TEST BUILD on its pages" if said else "a test build does not say so on its pages"))
    print(f"said: {p.rsplit('/', 1)[-1]}: " + ("TEST BUILD on its pages" if said else "a release, no word of a test"))
