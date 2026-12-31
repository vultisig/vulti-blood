#!/usr/bin/env python3
"""looks.py INFO.plist ID     what iOS wants to be told of a build with VB_LOOKS=1 (reports/net/phone-away.md): the background mode, and the task's name."""
import plistlib, sys
from pathlib import Path

p = Path(sys.argv[1]); d = plistlib.loads(p.read_bytes())
assert "UIBackgroundModes" not in d and "BGTaskSchedulerPermittedIdentifiers" not in d, f"{p} has them"
d["UIBackgroundModes"] = ["fetch"]
d["BGTaskSchedulerPermittedIdentifiers"] = [sys.argv[2] + ".look"]
p.write_bytes(plistlib.dumps(d))
