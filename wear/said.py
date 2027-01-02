#!/usr/bin/env python3
"""said.py test|experiment|nothing PACKAGE...     a Wear package (.apk, .aab) says of itself on its pages what it was meant to, and neither of the other two.
said.py --words test|experiment                the words
A test build or a rehearsal: test. A release: experiment, until the owner calls it reviewed (release/lib.sh, vb_reviewed): then nothing. In the released app's
place nothing either, the owner's order of 2 January 2027: what nobody has reviewed is said in the notices inside the package, and release/check.py asks for it there."""
import sys, zipfile
WORDS = {"test": "TEST BUILD. Test vaults only.", "experiment": "An experiment. Test vaults only."}
if sys.argv[1:2] == ["--words"] and sys.argv[2:] and sys.argv[2] in WORDS: print(WORDS[sys.argv[2]]); sys.exit()
if len(sys.argv) < 3 or sys.argv[1] not in [*WORDS, "nothing"]: sys.exit(__doc__)
for p in sys.argv[2:]:
    with zipfile.ZipFile(p) as z:
        code = [z.read(n) for n in z.namelist() if n.endswith(".dex")]
    if not code: sys.exit(f"said: {p}: no code in it")
    said = [k for k, w in WORDS.items() if any(w.encode() in c for c in code)] or ["nothing"]
    if said != [sys.argv[1]]: sys.exit(f"said: {p}: its pages say {' and '.join(said)}, meant was {sys.argv[1]}")
    print(f"said: {p.rsplit('/', 1)[-1]}: {said[0]}")
