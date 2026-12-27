#!/usr/bin/env python3
# logfind.py MARKERFILE LOGTEXT   counts the lines of a `log show` text that carry the marker, by process label, pid and library. Prints no line.
import re, sys, collections
m = open(sys.argv[1]).read(); c = collections.Counter()
for l in open(sys.argv[2], errors="replace"):
    if m in l:
        f = l.split(None, 7); rest = f[7] if len(f) > 7 else ""
        proc = rest.split(":", 1)[0]; lib = re.search(r"^[^:]+: \(([^)]+)\)", rest); asi = "ASI found" in rest
        c[(proc, f[4] if len(f) > 4 else "?", lib.group(1) if lib else "-", "level " + f[3], "ReportCrash ASI line" if asi else "")] += 1
print("marker lines:", sum(c.values()) or "0 (NOT FOUND)")
for k, v in sorted(c.items()): print(v, *k)
