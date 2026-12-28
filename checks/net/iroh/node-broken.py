#!/usr/bin/env python3
"""Check that the offline node tests notice lifecycle mistakes in disposable copies."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

SOURCE = Path(__file__).resolve().parents[3] / "blood/net/iroh/node"
CASES = [
    ("queue jumps after removal", "id.serial < b.slots[first]", "id.serial > b.slots[first]"),
    ("a dial is accepted twice", "&& s.state is .Dialling", "&& !(s.state is .Queued)"),
    ("an incoming stream wakes nobody", "signal(move old)", "old.release()"),
    ("end leaves waiters asleep", "signal(move changed)", "changed.release()"),
    ("cancellation is ignored", "f.wait_cancel(.Some(ns))", "f.wait_timeout(ns)"),
    ("expiry looks like shutdown", "return .Interrupted", "return .Closed"),
    ("the configured bound slips", "b.slots.len() >= b.limit", "b.slots.len() > b.limit"),
]


def run(folder):
    result = subprocess.run(["blood", "test"], cwd=folder, text=True, capture_output=True,
                            stdin=subprocess.DEVNULL, timeout=180,
                            env={**os.environ, "BLOOD_OFFLINE": "1", "BLOOD_TOOLCHAIN_AUTO": "0"})
    counts = re.search(r"picked=(\d+) executed=(\d+) passed=(\d+) failed=(\d+) skipped=0 refused=0",
                       result.stdout + result.stderr)
    if not counts:
        raise SystemExit("missing results or a test did not build")
    picked, ran, passed, failed = map(int, counts.groups())
    if not picked or picked != ran or passed + failed != ran or result.returncode != int(failed > 0):
        raise SystemExit("incomplete run")
    return picked, failed


with tempfile.TemporaryDirectory(prefix="iroh-node-") as scratch:
    folder = Path(scratch) / "node"
    folder.mkdir()
    for path in SOURCE.glob("*.blood"):
        shutil.copyfile(path, folder / path.name)
    target = folder / "node.blood"
    original = target.read_text()
    count, failures = run(folder)
    if failures:
        raise SystemExit("unmodified tests failed")
    for name, old, replacement in CASES:
        if original.count(old) != 1:
            raise SystemExit(f"stale edit: {name}")
        target.write_text(original.replace(old, replacement))
        picked, failed = run(folder)
        if picked != count or not failed:
            raise SystemExit(f"missed: {name}")
        print(f"caught: {name} ({failed}/{picked} failed)", flush=True)
