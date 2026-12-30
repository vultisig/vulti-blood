#!/usr/bin/env python3
"""Every layer of the repository that is an app's disk has each function that `app.device.Disk` gives no body, and those whose default means "failed".
Android's, the web demo's and the extensions' are compiled by nobody who builds the app on Linux or a Mac: this finds what is missing there.
  disks.py [the repository]     exit 1 with a line for each that lacks one"""
import re, subprocess, sys
from pathlib import Path
root = Path(sys.argv[1] if len(sys.argv) > 1 else Path(__file__).resolve().parents[2])
service = (root / "blood/ui_app/core/device.blood").read_text(); service = service[service.index("pub service Disk {"):]; service = service[:service.index("\n}\n")]
must = set(re.findall(r"(?m)^    fn (\w+)\([^\n]*;\s*$", service)) | {"checked_read", "checked_remove"}
bad = seen = 0
for f in subprocess.run(["git", "-C", root, "ls-files", "*.blood"], capture_output=True, text=True, check=True).stdout.split("\n"):
    if not f: continue
    t = (root / f).read_text(errors="replace")
    for m in re.finditer(r"(?m)^(?:pub )?layer (\w+)[^\n]*: app\.device\.Disk\b[^\n]*\{$", t):
        body = t[m.end():t.index("\n}", m.end())]; seen += 1; lacks = sorted(must - set(re.findall(r"(?m)^    fn (\w+)", body)))
        if lacks: bad += 1; print(f"{f}:{t[:m.start()].count(chr(10)) + 1}: {m[1]} has no {', '.join(lacks)}")
print(f"{seen} disks, {bad} that lack something"); sys.exit(1 if bad or not seen else 0)
