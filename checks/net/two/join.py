"""join.py OUT_A OUT_B: what half.py's two sides wrote, put together: for each thing how long it took, median and worst, and what never came. The two clocks' error is said:
it is in every time that begins on one machine and ends on the other. Exit 1 when something never came, or a half did not go as written."""
import json, pathlib, statistics, sys
H = [json.loads(next(pathlib.Path(p).rglob(f"{w}.json")).read_text()) for p, w in zip(sys.argv[1:3], "ab")]; a, b = H
assert (a["mode"], a["rounds"], a["start"]) == (b["mode"], b["rounds"], b["start"])
E = {(h["me"], e["round"], e["name"]): e for h in H for e in h["events"] if e["name"] != "way"}; ways = {}
for h in H:
    for e in h["events"]:
        if e["name"] == "way": ways.setdefault(e.get("said") or "not connected", []).append(h["me"])
rows = {}; bad = 0
def row(name, k, frm, to, what=""):
    r = rows.setdefault(name, []); f, t = E.get(frm), E.get(to); r.append((k, (t["ms"] - f["ms"]) / 1000 if f and t and t["ok"] else None if f else "not asked"))
for k in range(a["rounds"]):
    K, L = "ab" if k % 2 == 0 else "ba"
    begun = max(E[w, k, "open.launched"]["ms"] for w in "ab" if (w, k, "open.launched") in E)
    for w in "ab":
        e = E.get((w, k, "start.linked")); rows.setdefault("both apps started to linked", []).append((k, (e["ms"] - begun) / 1000 if e and e["ok"] else None))
    for i in range(4):
        n = 4 * k + i; f, to = (K, L) if i % 2 == 0 else (L, K); row("a login saved to seen", n, (f, k, f"save{n}.press"), (to, k, f"save{n}.seen"))
    for w, name in (("lock1", "code asked to shown: after a lock"), ("lock2", "code asked to shown: after a lock"), ("restart1", "the same, the asking app just started"), ("restart2", "the same, the asking app just started"),
                    ("frozenK", "the same, the open one was frozen for 60 s"), ("frozenL", "the same, the asking one was frozen for 60 s"), ("cutK", "the same, the open one had no network for 30 s"), ("cutL", "the same, the asking one had none for 30 s")):
        c = E.get((K, k, f"{w}.clear"))
        q = E.get((L, k, f"{w}.asks"))
        if c and not c["ok"] and (not q or c["ms"] < q["ms"]): rows.setdefault(name, []).append((k, "an older one was still up")); continue
        row(name, k, (L, k, f"{w}.asks"), (K, k, f"{w}.shown"))
print(f"VULTI_NET={a['mode']}, {a['rounds']} rounds. The way, at each look: " + ", ".join(f"{w} {len(v)}" for w, v in ways.items()))
for h in H: print(f"the clock of {h['me']}: {h['clock']}")
print("\n| | n | median | worst | never in its time (a link 70 s, a login 15 s, a code 24 s) |\n|---|---|---|---|---|")
for n, r in rows.items():
    good = [v for _, v in r if isinstance(v, float)]; never = [k for k, v in r if v is None]; odd = [(k, v) for k, v in r if isinstance(v, str)]; bad += len(never) + len(odd)
    print(f"| {n} | {len(r)} | " + (f"{statistics.median(good):.2f} s | {max(good):.2f} s" if good else "- | -") + f" | {len(never)}" + (f" (rounds {', '.join(map(str, sorted(set(never))))})" if never else "") + (f"; odd: {odd}" if odd else "") + " |")
for h in H:
    for w in h["wrong"][:6]: print(f"BAD   {h['me']}: {w}"); 
    bad += len(h["wrong"])
print(f"\ntwo: {'FAILED' if bad else 'ok'}: {bad} things did not come or go as written"); sys.exit(bad > 0)
