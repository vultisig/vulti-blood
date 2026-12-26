"""One run's numbers out of the two logs, ms: from B reading the code (the drop) on."""
import re, sys
n, k, load = sys.argv[1:4]; W = "/private/tmp/claude-501/s/599319929471/scratchpad/mac3/relay/runs/"
B = open(W + n + "-B.log").read().split("\n"); A = open(W + n + "-A.log").read().split("\n")
def clock(s):
    m = re.match(r"\[vulti\] (\d+):(\d+):(\d+\.\d+)", s); return (int(m[1])*3600 + int(m[2])*60 + float(m[3]))*1000 if m else None
out = {}
drops = [i for i, x in enumerate(B) if "  ok   drop " in x] + [len(B)]
for w, (i, j) in zip(("pair", "unlock"), zip(drops, drops[1:])):
    seg = B[i:j]
    start = next((clock(x) for x in seg if "browser ready" in x and "auto" not in x), None)
    con = next((x for x in seg if "connected over" in x), None); path = next((x for x in seg if "tailcat path" in x), None)
    done = next((re.search(r"(\d+) ms", x)[1] for x in seg if re.search(r"  ok   wait (emergencyformtrue|unlocked)", x) and int(re.search(r"(\d+) ms", x)[1]) > 100), "-")
    ping = int(re.search(r", (\d+) ms", path)[1]) if path else None
    out[w] = (round(clock(path) - 1000 - ping - start) if path and start else "-", re.search(r"over (\w+), (\d+)", con)[2] if con else "-", done, ping or "-", re.search(r"path: (\w+)", path)[1] if path else "-")
end = [x.strip() for x in (A[-3:] + B[-3:]) if "DONE" in x or "LIMIT" in x or "FAIL" in x or "TRAP" in x]
print("\t".join([n, k, load] + [str(x) for w in ("pair", "unlock") for x in out.get(w, ("-",)*5)] + [" ".join(end)]))
