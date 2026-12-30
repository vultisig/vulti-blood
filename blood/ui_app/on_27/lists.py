#!/usr/bin/env python3
"""From Blood 0.0.27 on, in the workspace's copy of the core: a list of entries is given back zeroed once its entries are wiped (app.given_back.list).
An entry without a code, an item or a file has in the bytes of that part what lay on the stack when it was made: a piece of the password read before it.
  lists.py <folder>/app"""
import sys
from pathlib import Path
app = Path(sys.argv[1])
for name, old, new in [
    ("mac/wire.blood", "pub fn wipe_all(mut all: Vec<vault.entry.Entry>) { for e in mut all { wipe(mut e) } }", "pub fn wipe_all(mut all: Vec<vault.entry.Entry>) { for e in mut all { wipe(mut e) }; app.given_back.list(mut all) }"),
    ("sync/reconcile.blood", "    for e in mut list { e.wipe() }\n    list.clear()\n", "    for e in mut list { e.wipe() }\n    app.given_back.list(mut list)\n"),
    ("sync/reconcile.blood", "    for v in mut list { v.entry.wipe() }\n    list.clear()\n", "    for v in mut list { v.entry.wipe() }\n    app.given_back.list(mut list)\n"),
]:
    f = app / name; t = f.read_text()
    if t.count(old) != 1: sys.exit(f"lists.py: {name} is not as expected")
    f.write_text(t.replace(old, new))
