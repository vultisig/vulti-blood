#!/usr/bin/env python3
"""Check the isolated test service against the held interface, read only."""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[3]
patch = (root / "reports/net/iroh-back/road.patch").read_text()
tests = (root / "blood/net/iroh/node/contract_tests.blood").read_text()


def methods(source, service):
    block = source.split("shareable service " + service + " {", 1)[1].split("\n}", 1)[0]
    rows = re.findall(r"^    fn (\w+)(.+);$", block, re.M)
    if len(rows) != len(dict(rows)):
        raise SystemExit("duplicate method")
    return dict(rows)


actual = methods("\n".join(line[1:] for line in patch.splitlines() if line.startswith("+")), "Second")
subset = methods(tests, "Contract")
expected = {name: sig for name, sig in actual.items() if name not in {"key", "start"}}
if len(actual) != 16 or len(expected) != 14 or subset != expected:
    raise SystemExit("Second contract changed or the test service diverged")
print("14/16 signatures checked, excluding key and start")
