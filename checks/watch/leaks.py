#!/usr/bin/env python3
"""leaks.py <folder of swift.sh>: what `WatchTalk --leaks` said of the watch's process on each core (nine runs each), and whether each fault was seen.

Exit 1: a secret in the log, or anything stored or written that should not be; a fault not seen; or more copies of a secret left in memory on Blood than on
the Rust: all steps together, Blood's median run above the Rust's highest (the counts swing with what the heap overwrites). The Swift around
the core is the same file on both. The counts (-v) go to the coordinating session and not into this repository."""
import statistics, sys
from pathlib import Path

at = Path(sys.argv[1])
def read(name):
    rows = [l.split("\t") for l in (at / name).read_text().splitlines()]
    if len(rows) < 20 or any(len(r) != 4 for r in rows): sys.exit(f"leaks: {name} is not whole:\n" + (at / name).read_text()[-400:])
    return {(s, w): int(n) for _, s, w, n in rows}
runs = {c: [read(f"leaks-{c}{i}.txt") for i in "123456789"] for c in ("Rust", "Blood")}
bad = 0
CLEAN = ("the log", "stored")
for (step, what), _ in runs["Blood"][0].items():
    if step not in CLEAN or what == "lines": continue
    n = max(r[step, what] for r in runs["Blood"]); bad += n > 0
    print(f"{step}: {what}: {n}")
if min(r["the log", "lines"] for r in runs["Blood"]) < 20: bad += 1; print("the log was not there to look at")
# The core never has this one: the watch's Swift keeps the key and does the exchange (`SoftwareDeviceKey.ecdh`); only what comes of it goes in. Said, not judged.
SWIFTS = "the key its parts are sealed to"
secrets = sorted({w for s, w in runs["Blood"][0] if s not in CLEAN + ("size",)})
for w in secrets:
    all_ = {c: sorted(sum(n for (s, x), n in r.items() if x == w and s not in CLEAN) for r in runs[c]) for c in runs}
    if w == SWIFTS and "-v" not in sys.argv: print(f"memory: {w}: Swift's alone, on both"); continue
    more = statistics.median(all_["Blood"]) > all_["Rust"][-1] and w != SWIFTS; bad += more
    print(f"memory: {w}: {'MORE than' if more else 'no more than'} on the Rust" + (f" (medians {statistics.median(all_['Blood'])}, {statistics.median(all_['Rust'])}; highest {all_['Blood'][-1]}, {all_['Rust'][-1]})" if "-v" in sys.argv else ""))
rest = runs["Blood"][0]
for f, (step, what) in {"log": ("the log", "the share's secret part"), "disk": ("stored", "other files written"), "stored": ("stored", "something of a vault it left"), "memory": ("the vault is left", "the key its parts are sealed to")}.items():
    r = read(f"leaks-fault-{f}.txt"); seen = r[step, what] > max(x[step, what] for x in runs["Blood"]); bad += not seen
    print(f"fault '{f}': {'seen' if seen else 'NOT SEEN'}")
print(f"leaks: {bad} wrong; {rest['size', 'bytes of memory looked at'] >> 20} MB of the watch's process read at each of 4 steps, 9 runs on each core")
sys.exit(bad > 0)
