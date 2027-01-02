#!/usr/bin/env python3
"""No screen names another system's settings, keys or lock (core/os.blood).

  names.py       each text in the sources that names something of a Mac's has a row there, and no row says a thing of another system's

What is drawn at run time is looked at by the sweep of all screens (tests/a11y_tests.blood) with the same names (tests/os_names.blood).
"""
import re, sys
from pathlib import Path

here = Path(__file__).parent
STR = r'"((?:[^"\\]|\\.)*)"'
seam = (here / "core/os.blood").read_text()
rows = dict.fromkeys(re.findall(rf'^    \({STR}[,\n ]', seam, re.M))
MAC = re.compile(r"Touch ID|this Mac|\bmacOS|System Settings|\bSafari|[Kk]eychain|Finder|menu bar|the Trash|to Trash|your iPhone|In Passwords")
# Where no other system comes: the Mac's own menus, its loop, its files, and names that macOS gives.
OWN = {"main.blood", "screens/d_menus.blood", "core/os.blood"}
# The section that has it is not there on another system (`Os.agent`), and the names of browsers.
GONE = {"New key on this Mac", "The key never leaves this Mac and asks for Touch ID each time. Or paste a key below.",
        "ssh and git sign with your SSH keys through Vulti. Vulti stays in the menu bar and opens at login.", "Safari",
        # An iPhone alone has an Apple Watch (screens/d_watch.blood).
        "In the Watch app, press Install next to Vulti under Available Apps. It may be inside Apps.", "Open Watch app"}
bad = 0
for f in sorted([*here.glob("*.blood"), *here.glob("core/*.blood"), *here.glob("screens/*.blood"), *here.glob("groups/*.blood")]):
    if str(f.relative_to(here)) in OWN: continue
    for n, line in enumerate(f.read_text().splitlines(), 1):
        if line.lstrip().startswith("//"): continue
        for t in re.findall(STR, line):
            if MAC.search(t) and t not in rows and t not in GONE: print(f"{f.relative_to(here)}:{n}: no row in core/os.blood: {t}"); bad = 1
text = "".join(f.read_text() for f in here.glob("**/*.blood") if "tests" not in f.parts and f.name != "os.blood")
for t in rows:
    if t not in text: print(f"core/os.blood: nothing says this any more: {t}"); bad = 1
print(f"{len(rows)} rows")
sys.exit(bad)
