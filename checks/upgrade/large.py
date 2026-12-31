"""large.py <vulti-ui> <work folder> <version> <new folder> <logins>: a vault of many logins on a released device and on the Blood APP.
Runs as move.py does. The app is added to the released vault, then two unlocks shown by the released version, with a new login made on each side while both are
open; the login must arrive at the other. With `released` after the number: the same between two released devices, and no app. Said: how long a summary is, for it goes in one frame of at most 1 MiB in the released versions."""
import sys
no_app = "released" in sys.argv[6:]
sys.argv, n = sys.argv[:5], int(sys.argv[5])
import re, pathlib
src = (pathlib.Path(__file__).resolve().parent / "move.py").read_text()
exec(compile(src[:src.index("# ---- the released vault")], "move.py", "exec"))
exec(compile(src[src.index("def together("):src.index("# ---- device out")], "move.py", "exec"))
ask("solo", "A", NAME, 5)
print("     ", ask("many", "A", 9, n))
ask("shown", "A", "a.tsv")
A = tsv("a.tsv")
if no_app:
    ask("addkey", "A", NAME, "two.txt")
    picture("two")
    ask("scan", "C", "two.png")
    print("     ", ask("end", "A"), ask("end", "C"))
    ask("lock", "A"), ask("lock", "C")
    for k in range(2):
        ask("host", "A", NAME, f"alone{k}.txt")
        picture(f"alone{k}")
        ask("scan", "C", f"alone{k}.png")
        print("     ", ask("end", "A"), ask("end", "C"))
        ask("login", "A", f"a{k}.example", "you", f"From-A{k}!word"), ask("login", "C", f"c{k}.example", "you", f"From-C{k}!word")
        print(f"      two released devices, {k}: at C", ask("has", "C", f"From-A{k}!word", 30), "| at A", ask("has", "A", f"From-C{k}!word", 30))
        ask("lock", "A"), ask("lock", "C")
    v.stdin.close()
    sys.exit(v.wait(20))
ask("addkey", "A", NAME, "add.txt")
picture("add")
p = blood("b2", ["wait\tlocked\t8", "press\tScan", "drop\tadd.png", "wait\temergencyformtrue,unlocked,failed\t150", "state", "press\tSaved on my other device", "wait\tunlocked\t20", f"waitentries\t{entries(A)}\t60", "state", "sleep\t2", "lock", "wait\tlocked\t10"], "added", wait=False)
print("     ", ask("end", "A"))
done(p, "added")
together("b2", "A", entries(A), "out")
print(f"{good} good, {wrong} wrong")
v.stdin.close()
v.wait(20)
sys.exit(wrong > 0)
