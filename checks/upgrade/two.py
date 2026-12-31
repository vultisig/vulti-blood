"""two.py <vulti-ui with apple.patch> <work folder> <version> <new folder>: two vaults, both on a released device (26.7 and later, its two homes) and both in the
Blood app. Runs as move.py does. The released device makes both; the app is added to one, then to the other with "Add another vault", Scan. Then for each vault, by
codes that either side shows: unlock, a login made on each side arrives on the other. Then one vault open on one side, the other on the other side: neither gets
anything of the other's, and what was made meanwhile comes with that vault's next unlock. Then a code of the vault that is
not in front is scanned: that one comes to the front and opens.
At the end every login of each vault, both sides, is exactly what it must be."""
import atexit, json, os, pathlib, re, subprocess, sys, time

here = pathlib.Path(__file__).resolve().parent
src = (here / "move.py").read_text()
app, work, version, at = pathlib.Path(sys.argv[1]).resolve(), pathlib.Path(sys.argv[2]).resolve(), sys.argv[3], pathlib.Path(sys.argv[4])
exec(compile(src[src.index("import base64"):src.index("here = ")] + src[src.index("real = json"):src.index("def tsv(")] + src[src.index("def add("):src.index("# ---- the released vault")], "move.py", "exec"))
atexit.register(lambda: v.poll() is None and v.kill())
NAMES = ["first vault", "other vault"]
made = [[], []]
home = at / "b"
for d in ("own", "group"):
    (home / d).mkdir(parents=True)


def two(op, n, *a):
    return ask("two", op, n, *a)


def shown(n, op, name):
    two(op, n, NAMES[n], f"{name}.txt")
    picture(name)


def login(n, tag):
    """The app's lines that make one; noted."""
    made[n].append((f"{tag}.example", f"{tag.title()}!word"))
    return add(*made[n][-1])


def there(n):
    """Every login of that vault, and none else."""
    return [f"waitentries\t{len(made[n])}\t30"] + ["\t".join(["compare", h, "me" if h.startswith("app") else "you", w, ""]) for h, w in made[n]]


def released(n, tag):
    made[n].append((f"{tag}.example", f"{tag.title()}!word"))
    two("login", n, made[n][-1][0], "you", made[n][-1][1])
    return made[n][-1]


def right(n, what, later=""):
    """`later`: made in the app while the released device was in its other vault; it comes with this vault's next unlock."""
    want = sorted(w for h, w in made[n] if h != later)
    check(two("all", n) == ",".join(want), f"{what}: the released device has the {len(want)} logins of the {NAMES[n]}, and no other")


def front(n):
    """The app with that vault in front: a process of its own (installed.py)."""
    active = home / "group/active-vault"
    if (active.read_text() if active.exists() else "0") != str(n):
        blood("b", ["wait\tlocked\t8", "press\tSwitch to", "sleep\t2"], f"front{time.time():.0f}")
    check((active.read_text() if active.exists() else "0") == str(n), f"the app has the {NAMES[n]} in front")


LOCK = ["sleep\t2", "lock", "wait\tlocked\t5"]
two("new", 0)
for n in (0, 1):
    two("solo", n, NAMES[n])
    two("open", n, NAMES[n])
    released(n, f"made{n}")
    # ---- the app is added: the second one beside the first
    shown(n, "hostAdd", f"add{n}")
    begin = ["wait\tlocked\t8"] + (["press\tAdd another vault", "sleep\t1", "press\tScan", "sleep\t1", "press\tDone", "wait\tscanning\t20"] if n else ["press\tScan"])
    p = blood("b", begin + ["state", f"drop\tadd{n}.png", "wait\temergencyformtrue,unlocked,failed\t60", "state", "press\tSaved on my other device", "wait\tunlocked\t10"] + there(n) + LOCK, f"added{n}", wait=False)
    check(two("end", n).startswith("AddedDevice"), f"the app is added to the {NAMES[n]}")
    done(p, f"added{n}")


def unlock(n, tag, theirs):
    """Both open that vault; who shows the code: the released device, or the app. A login from each side."""
    front(n)
    if theirs:
        shown(n, "hostUnlock", tag)
        begin = ["wait\tlocked\t8", "press\tScan", f"drop\t{tag}.png", "wait\tunlocked\t60"]
    else:
        (at / f"{tag}.png").unlink(missing_ok=True)
        begin = ["wait\tlocked\t8", "press\tUnlock", "wait\tnamefalse\t3", f"type\tVault name\t{NAMES[n]}", "press\tUnlock", "wait\thosting\t10", f"savekey\t{tag}.png", "wait\tunlocked\t90"]
    before, make = there(n), login(n, f"app-{tag}")
    mine = made[n][-1][1]
    host = f"rel-{tag}"
    p = blood("b", begin + before + make + [f"waitentry\t{host}.example\t{host.title()}!word\t40", "sleep\t3", "lock", "wait\tlocked\t5"], tag, wait=False)
    if not theirs:
        two("scan", n, f"{tag}.png")
    check(two("end", n).startswith("Unlocked"), f"{tag}: unlocked")
    check(two("has", n, 40, mine).startswith("yes"), f"{tag}: the app's login is on the released device")
    released(n, host)
    done(p, tag)
    right(n, tag)
    two("lock", n)


for n, tag, theirs in ((0, "a0", True), (1, "a1", True), (0, "b0", False), (1, "b1", False), (1, "c1", True), (0, "c0", True)):
    unlock(n, tag, theirs)

# ---- each side has the other vault open, for half a minute: they can reach each other, and have nothing to say
for n in (0, 1):
    m = 1 - n
    # The app opens the one with the released device, which then opens the other alone.
    front(n)
    shown(n, "hostUnlock", f"apart{n}")
    p = blood("b", ["wait\tlocked\t8", "press\tScan", f"drop\tapart{n}.png", "wait\tunlocked\t60", "sleep\t4"] + there(n) + ["sleep\t6"] + login(n, f"app-apart{n}") + ["sleep\t25"] + there(n) + LOCK, f"apart{n}", wait=False)
    check(two("end", n).startswith("Unlocked"), f"apart{n}: unlocked")
    time.sleep(2)
    two("open", m, NAMES[m])
    released(m, f"rel-apart{m}")
    time.sleep(25)
    right(m, f"apart{n}: with the app in the {NAMES[n]}", f"app-apart{m}.example")
    done(p, f"apart{n}")
    two("lock", m)

# ---- a code of the vault that is not in front: the app brings that one to the front and opens it, as a released device does
for n in (1, 0):
    front(1 - n)
    shown(n, "hostUnlock", f"across{n}")
    p = blood("b", ["wait\tlocked\t8", "press\tScan", f"drop\tacross{n}.png", "wait\tunlocked\t60"] + there(n) + login(n, f"app-across{n}") + LOCK, f"across{n}", wait=False)
    check(two("end", n).startswith("Unlocked"), f"across{n}: the released device unlocked")
    check(two("has", n, 40, made[n][-1][1]).startswith("yes"), f"across{n}: the app's login is on the released device")
    done(p, f"across{n}")
    right(n, f"across{n}")
    check((home / "group/active-vault").read_text() == str(n), f"across{n}: the {NAMES[n]} is in front now")
    two("lock", n)

# ---- and all of it once more, with what was made apart
unlock(0, "z0", True)
unlock(1, "z1", True)
print(f"{good} good, {wrong} wrong")
v.stdin.close()
v.wait(20)
sys.exit(wrong > 0)
