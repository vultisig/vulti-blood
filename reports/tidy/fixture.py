#!/usr/bin/env python3
"""The one fixture of blood/ui_app/tests that is written out most: the seven layers of the machine.
Every place that lists them, in that order, names app.machine.Real (tests/machine.blood) instead."""
import glob
L = "std.sys.Host, std.os.Libc, std.tasks.PoolTasks, picture.Libm, picture.Libmf, key_shares.Os, key_shares.System"
n = files = 0
for f in sorted(glob.glob("blood/ui_app/tests/*.blood")):
    if f.endswith("/machine.blood"):
        continue
    s = open(f, encoding="utf-8").read()
    if L in s:
        n += s.count(L); files += 1
        open(f, "w", encoding="utf-8").write(s.replace(L, "app.machine.Real"))
print(n, "places in", files, "files")
