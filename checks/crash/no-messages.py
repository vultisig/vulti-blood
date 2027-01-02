#!/usr/bin/env python3
"""No host of ours says a trap's text (decision 63): it has values in it, such as an index that was made from a secret. The kind, a number, may be said.

  no-messages.py [FOLDER...]      by default the apps' own hosts; a toolkit's pkg/ui may be given too

Looks for the use of blood_last_trap_msg, whatever its prefix, outside of declarations and tests, and for an iOS view's `failed`, which is
handed it by the toolkit, that logs what it got. Exit 1: there is one."""
import re, sys
from pathlib import Path

root = Path(__file__).resolve().parents[2]
folders = [Path(a) for a in sys.argv[1:]] or [root / d for d in ("android/ui_shell", "ios/ui_shell", "ios/ext", "mac/ui-shell", "linux", "windows", "desktop", "blood/ui_app", "blood/ui_shell", "watch")]
bad = looked = 0
for folder in folders:
    for f in sorted(folder.rglob("*")):
        if f.suffix not in (".c", ".m", ".h", ".inc", ".swift", ".kt", ".java", ".blood") or re.search(r"(^|/)(tests?|check|test_stubs)(/|$)|_tests?\.", str(f.relative_to(folder))): continue
        looked += 1
        for n, line in enumerate(f.read_text(errors="replace").splitlines(), 1):
            if re.search(r"\.failed = .*Log\(.*, why\)", line) or re.search(r"\w*last_trap_msg\s*\(", line) and not re.match(r"\s*(extern\b|(BLOOD_\w+ )?const char \*\s*\w*last_trap_msg\(void\);)", line):
                bad += 1; print(f"{f}:{n}: {line.strip()[:160]}")
if not looked: sys.exit("nothing was looked at")
print(f"{looked} files, {bad} uses of a trap's text")
sys.exit(1 if bad else 0)
