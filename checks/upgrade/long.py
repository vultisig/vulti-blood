"""long.py <vulti-ui with got.patch> <work folder> <version> <new folder> [changes, 10]: ours and a released device of one vault, both open and linked, for many
changes in a row; what a sync does with one or two says little of what it does with thirty. Runs as move.py does (long.sh).
  saved, changed, deleted   so many logins each, in turn on ours and on the released one; seconds until the other shows it, under 1 in the middle
  quiet                     50 s with nobody doing anything: the link stands, asked 20 times a second; what goes over it is said, not judged
  again                     both locked, opened by code, so many saved each way once more
Ours says how far it is by marks that each have a name of their own; when one does not come, or the released one has not what it should, all stops there."""
import pathlib, sys

N = int(sys.argv[5]) if len(sys.argv) > 5 else 10
del sys.argv[5:]
here = pathlib.Path(__file__).resolve().parent
# What share.py has before its cases: the released version as a program that answers, ours as one that runs a list of steps.
exec(compile((here / "share.py").read_text().split("\ndef out():")[0], str(here / "share.py"), "exec"))
WAIT = 60
seconds = {}


def quietly(*a):
    """As `ask`, and says nothing."""
    v.stdin.write("\t".join(map(str, a)) + "\n")
    v.stdin.flush()
    for l in v.stdout:
        if l.startswith("= "):
            return l[2:].strip()
    stop("the released version ended")


def stop(why):
    print("WRONG", why, flush=True)
    if a.poll() is None:
        a.terminate()
    print("STOPPED: nothing after this was looked at", flush=True)
    sys.exit(1)


def mark(name, most=WAIT + 10):
    """When ours came to this mark."""
    f, end = at / f"d0/mark.{name}", time.time() + most
    while time.time() < end:
        if f.exists():
            return f.stat().st_mtime
        if a.poll() is not None:
            break
        time.sleep(0.005)
    stop(f"ours did not come to the mark {name}")


def until(there, what):
    end = time.time() + WAIT
    while time.time() < end:
        if there():
            return time.time()
        time.sleep(0.01)
    stop(f"the released one, {WAIT} s: {what}")


def theirs(site):
    return quietly("ofsite", "B", site)


def linked(what):
    if quietly("linked", "B") != "linked":
        stop(f"not linked: {what}")


def on_ours(kind, k, there):
    t = mark(f"{kind}{k}")
    seconds.setdefault(f"{kind[1:]}, ours to theirs", []).append(until(there, f"{kind}{k} of ours") - t)
    linked(f"after {kind}{k} of ours")
    time.sleep(0.3)


def on_theirs(kind, k, *what):
    if (at / f"d0/mark.their-{kind}{k}").exists():
        stop(f"ours said {kind}{k} of theirs before it was made")
    quietly(*what)
    t = time.time()
    seconds.setdefault(f"{kind[1:]}, theirs to ours", []).append(max(0.0, mark(f"their-{kind}{k}") - t))
    linked(f"after {kind}{k} of theirs")


def saves(x):
    l = []
    for k in range(N):
        l += ["nav\tadd", f"type\t#0\to{x}{k}.example", "type\t#1\tada", f"type\t#2\tOurs-{k}!w", "press\tSave", f"mark\t{x}saved{k}"]
        l += [f"waitentry\tt{x}{k}.example\tTheirs-{k}!w\t{WAIT}", f"mark\ttheir-{x}saved{k}", "sleep\t0.5"]
    return l


def saved(x):
    for k in range(N):
        on_ours(f"{x}saved", k, lambda: f"Ours-{k}!w" in theirs(f"o{x}{k}.example"))
        on_theirs(f"{x}saved", k, "login", "B", f"t{x}{k}.example", "ada", f"Theirs-{k}!w")


def opened(name, lines):
    """Both open by the code that ours shows."""
    p = start(0, name, HOST(OURS, f"{name}.png") + ["sleep\t4", f"mark\topen-{name}"] + lines + LOCK)
    shown(f"{name}.png")
    ask("scan", "B", f"{name}.png")
    ask("end", "B")
    return p


def ended(p, what):
    p.wait(120)
    bad = [l for l in (at / f"{p.name}.log").read_text(errors="replace").splitlines() if l.startswith("FAIL")]
    check(not bad and p.returncode == 0, f"{what}: ours did each step {bad[:3]}")
    ask("lock", "B")


def loopback():
    return int(next(l for l in open("/proc/net/dev") if "lo:" in l).split()[1])


ask("shipped")
a = start(0, "make", ["wait\tlocked\t8", "press\tAdd vault", "press\tThis computer, a phone", "press\tContinue", f"type\tVault name\t{OURS}", f"type\tVault name again\t{OURS}", "press\tCreate vault",
                      "wait\tshowqr\t10", "savekey\tset.png", "wait\temergencyformtrue,unlocked,finished\t90", "press\tSaved on my other device", "wait\tunlocked\t10", "sleep\t2"] + LOCK)
shown("set.png")
ask("scan", "B", "set.png")
ask("end", "B")
ends(a, "one vault on ours and on a released device")
ask("lock", "B")

l = saves("p")
for k in range(N):
    l += [f"openentry\top{k}.example", "press\tEdit", f"type\t#2\tOurs-{k}!new", "press\tSave", f"mark\tpchanged{k}"]
    l += [f"waitentry\ttp{k}.example\tTheirs-{k}!new\t{WAIT}", f"mark\ttheir-pchanged{k}", "nav\tback", "sleep\t0.5"]
for k in range(N):
    # The second Delete is the question's.
    l += [f"openentry\top{k}.example", "press\tDelete", "press\tDelete", f"mark\tpdeleted{k}", f"waitgone\ttp{k}.example\t{WAIT}", f"mark\ttheir-pdeleted{k}", "sleep\t0.5"]
a = opened("many", l + ["sleep\t58", "mark\tquiet"])
mark("open-many")
linked("both open")
saved("p")
for k in range(N):
    on_ours("pchanged", k, lambda: f"Ours-{k}!new" in theirs(f"op{k}.example"))
    on_theirs("pchanged", k, "repassword", "B", theirs(f"tp{k}.example").split("|")[0], f"Theirs-{k}!new")
for k in range(N):
    on_ours("pdeleted", k, lambda: not theirs(f"op{k}.example"))
    on_theirs("pdeleted", k, "delete", "B", theirs(f"tp{k}.example").split("|")[0])
time.sleep(3)
went = [loopback()]
for _ in range(5):
    end = time.time() + 10
    while time.time() < end:
        linked("while nobody did anything")
        time.sleep(0.05)
    went.append(loopback())
if (at / "d0/mark.quiet").exists():
    stop("ours was done before the quiet time was over")
check(True, f"quiet, 50 s: the link stood; KB over the loopback in each 10 s: {[(y - x) // 1000 for x, y in zip(went, went[1:])]}")
ended(a, "many changes")
a = opened("again", saves("q") + ["sleep\t2"])
mark("open-again")
linked("both open again")
saved("q")
ended(a, "after a lock")
for k, x in seconds.items():
    x.sort()
    # A change that is not sent of itself still comes, by the comparison of the logs 2 s later: that is a fault, and only the time shows it.
    want = N * (2 if k.startswith("saved") else 1)
    check(len(x) == want and x[len(x) // 2] < 1, f"{k}: {len(x)} of {want}, seconds: median {x[len(x) // 2]:.2f}, most {x[-1]:.2f}")
print(f"{good} good, {wrong} wrong")
v.stdin.close()
v.wait(20)
sys.exit(wrong > 0)
