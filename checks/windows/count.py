"""count.py LINES      adds up what the groups of the core's cases said (core.sh cases, runner.sh cases); ends with 1 when one is wrong, trapped or said nothing."""
import re, sys
rows = [l for l in open(sys.argv[1]) if l.strip()]; got = [re.search(r"(\d+) cases, (\d+) damaged arguments, (\d+) traps, (\d+) wrong", l) for l in rows]
n = [sum(int(g[i]) for g in got if g) for i in (1, 2, 3, 4)]; silent = [l.split(":")[0] for l, g in zip(rows, got) if not g]
deep = max([int(x) for l in rows for x in re.findall(r"deepest stack: (\d+)", l)] or [0])
print(f"core: {len(rows)} runs, {n[0]:,} cases, {n[1]:,} with a damaged argument, {n[2]} traps, {n[3]} wrong, deepest stack {deep} KiB" + (f"; NO ANSWER: {', '.join(silent)}" if silent else ""))
sys.exit(bool(silent or n[2] or n[3] or len(rows) != 48))
