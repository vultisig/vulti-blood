"""Lists what memcheck said of `leak taint`, by the call that it was in, and
fails for more or fewer places than are meant to be. Those are verdicts, which
the caller learns anyway: is a key all zeros, was the tag right."""
import re, sys

meant = {"shared": (1, "is a key all zeros"), "open 0": (1, "was the tag right"), "client": (2, "is the private key, or the relay's, all zeros")}
stage, seen = "", {}
block = None
lines = open(sys.argv[1]).read().splitlines()
for l in lines:
    if l.startswith("== ") and "==" not in l[3:]:
        stage = l[3:]
        continue
    t = re.sub(r"^==\d+==\s?", "", l)
    if re.match(r"(Conditional jump|Use of uninit|Syscall param|Invalid )", t):
        block = [t]
    elif block is not None and re.match(r"\s+(at|by) 0x", t):
        block.append(re.sub(r"\s+(at|by) ", "", t))
    elif block is not None:
        seen.setdefault(stage, []).append(block)
        block = None
bad = 0
for stage in {**seen, **meant}:
    got = seen.get(stage, [])
    n, why = meant.get(stage, (0, "nothing"))
    ok = len(got) == n and all("Conditional" in b[0] for b in got)
    bad += not ok
    print(f"{stage}: {len(got)} places, {n} meant ({why}){'' if ok else ': NOT AS MEANT'}")
    for b in got:
        print("   ", b[0], "|", " < ".join(re.sub(r"\$[0-9a-f]{32}", "", w).split(" (")[0] for w in b[1:4]))
ended = any(l.startswith("== end 1, trap 0") for l in lines)
print(f"taint: {sum(map(len, seen.values()))} places, {bad} stages not as meant, {'ran to the end' if ended else 'DID NOT END'}")
sys.exit(bad > 0 or not ended)
