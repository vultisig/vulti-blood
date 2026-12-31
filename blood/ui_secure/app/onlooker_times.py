#!/usr/bin/env python3
"""Whether the disk tells, after any step, that the open vault was the decoy. Linux.
  onlooker.py [-v] [busy] <vulti-ui> <folder devices.sh made> [one|two]      with one device or two alone; both take five minutes on 4 cores
  busy: beside twice as many busy loops as there are cores. A save takes the vault longer than its decoy, and on a machine with other work that shows.
The same steps from the same files, many times each: once by the vault's name, once by another. After each step it looks at the folder as somebody who
finds the disk may, without the bytes in the files:
  there    which files there are            size    of each
  order    in which they were made, as the numbers count up that a disk gives its files
  room     how many numbers lie between a file and the last slot: a file that was made and replaced meanwhile took one too
  time     of change and of access, against the slots' one time: older, before, the same, after; whether something in a folder changed after it
  written  whether the step wrote the file
  says     in a file that anybody can read (JSON): its keys, and how far its times lie from one another and from the slots' one time
What only chance orders differs from run to run, so each value of each file is compared over all runs (Mann and Whitney's test). What looks as if it
followed the name is looked at again in twice as many NEW runs, and counts only if it does there too. Ends with 1 if one does.
Not seen here: the time of creation, which Linux lets nobody set. Counted and not wrong: the sizes in GROWS, which tell only somebody who has a copy of the
folder from before the session as well, and to them the bytes that changed say the same."""
import atexit, collections, concurrent.futures, ctypes, json, math, os, shutil, struct, subprocess, sys, tempfile, threading, time
from pathlib import Path
loud = "-v" in sys.argv; busy = "busy" in sys.argv; args = [a for a in sys.argv[1:] if a not in ("-v", "busy")]; app, made = (Path(a).resolve() for a in args[:2])
BOTH = {"one": [False], "two": [True]}.get("".join(args[2:]), [False, True])
room = Path(tempfile.mkdtemp(prefix="onlooker")); REAL, OTHER = "blood test one", "some other name"
RUNS = int(os.environ.get("ONLOOKER_RUNS", 10))
libc = ctypes.CDLL(None, use_errno=True)
MODIFY, ATTRIB, FROM, TO, CREATE, DELETE, ISDIR = 0x2, 0x4, 0x40, 0x80, 0x100, 0x200, 0x40000000

# What a session adds to: the slot of the vault that was open, and what is kept of the main vault's log beside it.
GROWS = ("slots/", "main/main.log", "main/roster.json", "main/activity.bin", "quick.bin", "quick-memo.bin", "quick-decoy.bin")

def says(b, at):
    """The keys and times of a JSON object, by a name for each."""
    try: d = json.loads(b)
    except ValueError: return {}
    if not isinstance(d, dict): return {}
    t = {k: v for k, v in d.items() if type(v) is int and v > 10**9} | {"the slots' time": at // 10**9}; out = {f"says {k}": 1 for k in d}
    return out | {f"says {a} to {b}": t[b] - t[a] for a in t for b in t if a < b}

def quiet(q):
    """Read, and the time of its last reading left as it is."""
    fd = os.open(q, os.O_RDONLY | os.O_NOATIME)
    with os.fdopen(fd, "rb") as h: return h.read()

class Eye:
    """Counts what is made in a folder, in its order, as a disk's numbers do."""
    def __init__(self, d):
        self.d, self.fd, self.at, self.n, self.ids = d, libc.inotify_init1(os.O_NONBLOCK), {}, 0, 0
        self.made, self.moved, self.wrote, self.folder, self.even = {}, {}, set(), {}, 0
        for p in [d, *sorted(q for q in d.rglob("*") if q.is_dir())]: self.watch(p)
    def watch(self, p):
        w = libc.inotify_add_watch(self.fd, str(p).encode(), MODIFY | ATTRIB | FROM | TO | CREATE | DELETE)
        if w < 0: raise OSError(ctypes.get_errno(), "inotify_add_watch")
        self.at[w] = str(p.relative_to(self.d))
    def drain(self):
        while True:
            try: b = os.read(self.fd, 1 << 20)
            except BlockingIOError: return
            i = 0
            while i < len(b):
                w, mask, cookie, size = struct.unpack_from("iIII", b, i); name = b[i + 16:i + 16 + size].rstrip(b"\0").decode(); i += 16 + size
                if w not in self.at: raise OSError("events were lost")
                f = os.path.normpath(f"{self.at[w]}/{name}")
                if name == "held" or name.startswith(".held"): continue  # the walk's own sign that it waits
                self.n += 1; self.ids += bool(mask & CREATE)
                if mask & ISDIR:
                    if mask & CREATE:
                        self.watch(self.d / f)
                        for q in (self.d / f).iterdir(): self.made.setdefault(str(q.relative_to(self.d)), self.ids); self.wrote.add(str(q.relative_to(self.d)))
                    continue
                if mask & ATTRIB: self.even = self.n; continue
                if mask & CREATE: self.made[f] = self.ids
                if mask & FROM: self.moved[cookie] = self.made.pop(f, self.ids)
                if mask & TO: self.made[f] = self.moved.pop(cookie, self.ids)
                if mask & DELETE: self.made.pop(f, None)
                self.wrote.add(f)
                if mask & (CREATE | FROM | TO | DELETE): self.folder[self.at[w]] = self.n
    def look(self, began):
        self.drain(); out = {}; files = {}; self.read = {}
        for q in self.d.rglob("*"):
            f = str(q.relative_to(self.d))
            if q.is_file() and q.suffix not in (".png", ".txt") and q.name not in ("held", "test-key"): files[f] = q.stat(); self.read[f] = quiet(q)
        slots = [f for f in files if f.startswith("slots/")]; last = max(self.made.get(f, 0) for f in slots); one = files[slots[0]].st_mtime_ns
        def when(t): return -2 if t < began else (t > one) - (t < one)
        rank = {f: i for i, f in enumerate(sorted((f for f in files if f in self.made), key=self.made.get))}
        for f, s in files.items():
            out[f] = dict(there=1, size=s.st_size, order=rank.get(f, -1), time=when(s.st_mtime_ns), access=when(s.st_atime_ns), written=int(f in self.wrote))
            out[f] |= says(self.read.pop(f), one)
        for f in rank: out[f]["room"] = 0 if f.startswith("slots/") else self.made[f] - last
        for p in {"."} | {os.path.dirname(f) for f in files} - {""}: out[p + "/"] = dict(there=1, time=int(self.folder.get(p, 0) > self.even))
        self.wrote = set(); return out
    def close(self): os.close(self.fd)

# With two devices one goes on only when the other was looked at: else what it does next falls into this step of the other or the next, as the machine is
# busy, and a session of the vault takes other times than one of the decoy.
# The first save of the one, too, waits until the other was looked at after opening: that is how two in three folders were red on 2026-12-27.
# Mac B's own save waits for the look at Mac A after its change: what came sooner than that look counted as a part of the change, and a save takes the vault
# longer than its decoy, so on a machine with other work the next step had one in the vault alone (2026-12-30: 22 values, all of that one save).
AFTER = {"Mac A, open": "Mac B, open", "Mac A, save": "Mac B, sync", "Mac B, sync": "Mac A, change", "Mac A, sync": "Mac B, save", "Mac B, save": "Mac A, sync"}

T_LIMIT = 90
def t_long(l):
    """A line whose wait is one of the three that are asked about: its limit is T_LIMIT."""
    body, sep, step = l.partition("  <- "); a = body.split("\t")
    if a[0] in ("waitentries", "waitentry") or (a[0] == "expect" and a[1].startswith("Linked to")): a[-1] = str(T_LIMIT)
    return "\t".join(a) + sep + step
import itertools, threading as _t
T_NTH = itertools.count(); T_SAY = _t.Lock(); T_KEEP = {}; H_IDS = {}

def walk(d, script, called, link, looks, seen=None, holds=False):
    """One device's walk; what is on its disk at each step of `looks`, by its name. `seen`: the steps that were looked at, of both devices."""
    script = "\n".join(t_long(l) for l in script.strip().split("\n"))
    lines = script.strip().split("\n"); steps = [l.split("  <- ")[0] for l in lines]
    (d / "s.txt").write_text("\n".join(steps) + "\n"); began = time.time_ns(); eye = Eye(d); out = {}
    env = dict(os.environ, VULTI_STOPS="1", VULTI_NAME=called, VULTI_LINK=str(link))
    # The jobs beside the window, and a key that keeps Get's store waiting until Lock comes.
    if holds: env |= dict(VULTI_THREADS="1", VULTI_KEY_HOLDS="1")
    p = subprocess.Popen([app, "walk", d, d / "s.txt"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env); end = time.time() + 600; took = []; last = time.time(); nth = next(T_NTH)
    try:
        for l in lines:
            while not (d / "held").exists() and p.poll() is None and time.time() < end: time.sleep(0.001)
            if not (d / "held").exists(): break
            took.append(time.time() - last)
            if "  <- " in l and looks:
                step = l.split("  <- ")[1]; out[step] = eye.look(began); H_IDS.setdefault(str(d), []).append((step, eye.ids, 0)); step = f"{called}, {step}"
                if seen is not None:
                    if step in seen: seen[step].set()
                    if step in AFTER and not seen[AFTER[step]].wait(300): break
            (d / "held").unlink(); last = time.time()
    finally:
        if time.time() >= end: p.kill()
        said = p.communicate()[0].decode(errors="replace"); eye.close(); (d / "held").unlink(missing_ok=True)
    bad = [l for l in said.splitlines() if l.startswith("FAIL")]
    with T_SAY:
        for l, s in zip(steps, took):
            a = l.split("\t")
            if a[0] in ("waitentries", "waitentry") or (a[0] == "expect" and a[1].startswith("Linked to")): print(f"T {s:.3f} {called[-1]} {a[0]} {'linked' if a[0] == 'expect' else a[1]}", flush=True)
        if bad or p.returncode:
            print(f"BAD walk {nth} {called} in {d}, exit {p.returncode}, {time.strftime('%H:%M:%S')}", flush=True)
            for i, l in enumerate(said.splitlines()): print(f"B {called[-1]} {took[i - 1] if 0 < i <= len(took) else 0:8.3f} {l[:200]}", flush=True)
    T_KEEP[str(d)] = (nth, called, took, said)
    if bad or p.returncode: raise SystemExit(f"{called}: did not go as written: " + "; ".join(bad or [said[-600:]]))
    return out

save = lambda site, p: f"nav\tadd\ntype\t#0\t{site}\ntype\t#1\tzed\ntype\t#2\t{p}\npress\tSave"
ALONE = "wait\tlocked\t8\npress\tUnlock\nwait\tkeyopen\t3\ndrop\tpicture.png\nwait\temergencyopen\t20\ntype\tVault name\t{name}\npress\tOpen\nwait\tunlocked\t10  <- open"
HOST = "wait\tlocked\t8\npress\tUnlock\nwait\tnamefalse\t3\ntype\tVault name\t{name}\npress\tUnlock\nwait\thosting\t10\nsavekey\tu.png\nwait\tunlocked\t20\nexpect\tLinked to Mac B\t5\nsleep\t1  <- open"
LOCK = "press\tLock\nwait\tlocked\t5  <- lock"
GET = "type\t#0\t{site}\n{get}\nexpect\tCopy password\t3  <- Get\npress\tCopy password  <- Get, copied"
MORE = f"{save('new.example', 'Onlooker pass 77 x')}\nwaitentries\t{{n}}\t10\nsleep\t1  <- save\nopenentry\tnew.example\npress\tCopy password  <- copy\nnav\tback\npress\tHelp: Your vault\npress\tGot it  <- help\nopenentry\tnew.example\npress\tEdit\ntype\t#2\tOnlooker pass 78 y\npress\tSave\nnav\tback\nsleep\t1  <- change"
SYNC = "waitentries\t{m}\t10\nsleep\t1  <- sync"
SITE = {False: "amber.example", True: "copper.example"}; SEED = [save("ember.example", "Ember pass 1"), "waitentries\t{n}\t10"]; SHOW = ["openentry\t{site}", "press\tShow in decoy", "nav\tback"]
# How many logins are open: in the vault, and in the decoy after a session of the vault, which leaves it what it shows, and after one of its own.
COUNT = {(False, "vault"): (1, 1), (False, "decoy"): (1, 2), (True, "vault"): (4, 1), (True, "decoy"): (4, 2)}
JOIN = "wait\tlocked\t8\nwaitfile\tu.png\t30\ndrop\tu.png\nwait\tunlocked\t20\nexpect\tLinked to Mac A\t5\nsleep\t1  <- open"

def fill(t, **k):
    for a, b in k.items(): t = t.replace("{" + a + "}", str(b))
    return t

def session(d, two, real, kind, n=0, looks=True):
    """One session in a copy of `d`'s devices, with everything it left behind at each step. `kind`: what is done in it."""
    name = REAL if real else OTHER; site = SITE[two]
    k = dict(name=name, n=n + 1, m=n + 2, site=site, get="press\tGet" if real else "gethold")
    if kind == "cut":
        s = "\n".join([ALONE, save("new.example", "Onlooker pass 77 x").removesuffix("press\tSave") + "lockstore", "wait\tlocked\t5\nsleep\t1  <- lock over the store"])
        return walk(d / "a", fill(s, **k), "Mac A", d / "link", looks, holds=True)
    if not two:
        s = "\n".join([ALONE] + ([MORE] if kind == "work" else SEED[:1] if kind == "seed" else SHOW if kind == "show" else []) + [LOCK] + ([GET] if kind == "work" else []))
        return {f"{a}": v for a, v in walk(d / "a", fill(s, **k), "Mac A", d / "link", looks).items()}
    a = [HOST]; b = [JOIN]
    if kind == "seed": a += SEED + ["sleep\t3"]; b += [f"waitentries\t{n + 1}\t10", "sleep\t1"]
    if kind == "show": a += SHOW + ["sleep\t3"]; b += ["sleep\t3"]
    if kind == "work":
        # Each takes in what the other saved.
        a += [MORE, SYNC]; b += [f"waitentries\t{n + 1}\t10\nsleep\t1  <- sync", "waitentry\tnew.example\tOnlooker pass 78 y\t10", save("far.example", "Far pass 5") + f"\nwaitentries\t{n + 2}\t10\nsleep\t3  <- save"]
    a += [LOCK]; b += [LOCK]
    if kind == "work": a += [GET]; b += [GET]
    # The code goes from one folder to the other as a camera sees it.
    (d / "a/u.png").unlink(missing_ok=True); (d / "b/u.png").unlink(missing_ok=True); shutil.rmtree(d / "link", ignore_errors=True); (d / "link").mkdir()
    os.symlink(d / "a/u.png", d / "b/u.png")
    seen = {k: threading.Event() for k in AFTER.values()} if kind == "work" and looks else None
    with concurrent.futures.ThreadPoolExecutor(2) as pool:
        x = pool.submit(walk, d / "a", fill("\n".join(a), **k), "Mac A", d / "link", looks, seen); y = pool.submit(walk, d / "b", fill("\n".join(b), **k), "Mac B", d / "link", looks, seen)
        try: x, y = x.result(), y.result()
        except SystemExit:
            for q in (x, y):
                try: q.result()
                except SystemExit: pass
            for w in "ab":
                n, c, tk, sd = T_KEEP.get(str(d / w), (-1, "Mac ?", [], "nothing kept"))
                print(f"BOTH walk {n} {c}")
                for i, l in enumerate(sd.splitlines()): print(f"O {c[-1]} {tk[i - 1] if 0 < i <= len(tk) else 0:8.3f} {l[:200]}")
            sys.stdout.flush(); raise
    return {f"Mac A, {q}": v for q, v in x.items()} | {f"Mac B, {q}": v for q, v in y.items()}

def start(two, last):
    """The files each run of this setup begins with: the decoy shows one login of the vault's, and `last` was the name of the last session."""
    d = room / f"{'two' if two else 'one'}-{last}"
    if two:
        d.mkdir()
        for x in "ab": shutil.copytree(made / "pair" / x, d / x, ignore=shutil.ignore_patterns("*.png", "held"))
    else:
        shutil.copytree(made / "base", d / "a", ignore=shutil.ignore_patterns("42-totp.png", "held")); (d / "link").mkdir()
        walk(d / "a", fill("\n".join([ALONE, save("amber.example", "Amber pass 1"), LOCK]), name=REAL), "Mac A", d / "link", False)
    session(d, two, True, "show", 0, False); session(d, two, False, "seed", 1, False)
    if last == "vault": session(d, two, True, "", 0, False)
    return d

def one(two, kind, real, i):
    last = ("vault", "decoy")[i % 2]; base = STARTS[two, last]; d = Path(tempfile.mkdtemp(dir=room)); shutil.copytree(base, d, dirs_exist_ok=True, symlinks=False, ignore=shutil.ignore_patterns("u.png"))
    out = session(d, two, real, kind, COUNT[two, last][0 if real else 1])
    if kind == "work" and two:
        with T_SAY:
            for w, m in (("a", "Mac A"), ("b", "Mac B")):
                at = H_IDS.get(str(d / w), []); room_ = out[f"{m}, lock"].get("main/help-done.json", {}).get("room")
                print(f"H {'busy' if busy else 'idle'} {'vault' if real else 'decoy'} last-{last} {i} {w} room {room_} made " + " ".join(f"{s_.replace(' ', '')}={n_}" for s_, n_, _ in at), flush=True)
    shutil.rmtree(d); return out

def odds(x, y):
    """How likely such a difference between two groups is by chance alone (Mann and Whitney, two-sided, with ties)."""
    all_ = sorted(x + y); n, m = len(x), len(y); N = n + m; at = {}; tie = 0; i = 0
    while i < N:
        j = i
        while j < N and all_[j] == all_[i]: j += 1
        at[all_[i]] = (i + j + 1) / 2; tie += (j - i) ** 3 - (j - i); i = j
    v = n * m / 12 * (N + 1 - tie / (N * (N - 1)))
    return 1.0 if v <= 0 else math.erfc(abs(sum(at[a] for a in x) - n * (N + 1) / 2) / math.sqrt(v) / math.sqrt(2))

def compare(two, kind, runs, first):
    with concurrent.futures.ThreadPoolExecutor(2 if two else 4) as pool:
        jobs = [(real, pool.submit(one, two, kind, real, first + i)) for i in range(runs) for real in (True, False)]
        got = {True: [], False: []}
        for real, j in jobs: got[real].append(j.result())
    said = {}; steps = list(got[True][0])
    for s in steps:
        for f in sorted({f for r in got.values() for x in r for f in x[s]}):
            for what in sorted({w for r in got.values() for x in r for w in x[s].get(f, {})}):
                x, y = ([r[s].get(f, {}).get(what, -10**12 if " to " in what else 0 if what == "there" or what.startswith("says") else -9) for r in got[real]] for real in (True, False))
                said[s, f, what] = (odds(x, y), x, y)
    return steps, said

def short(v):
    """The values, and how many runs had each."""
    c = collections.Counter(v); return str(v[0]) if len(c) == 1 else " ".join(f"{k}x{c[k]}" for k in sorted(c)[:12])

def keeps_reading_times():
    """Whether this disk says when a file was read, as `noatime` does not: then nothing here could see a reading."""
    f = room / "read"; f.write_bytes(b"x"); os.utime(f, (10**9, 10**9)); f.read_bytes(); t = f.stat().st_atime; f.unlink(); return t > 10**9
if not keeps_reading_times(): sys.exit(f"onlooker: {room} is on a disk that does not keep the time of reading")
loops = [subprocess.Popen([sys.executable, "-c", "while True: pass"]) for _ in range(2 * os.cpu_count() if busy else 0)]
atexit.register(lambda: [p.kill() for p in loops])

began = time.time()
with concurrent.futures.ThreadPoolExecutor(4) as pool:
    jobs = {(two, last): pool.submit(start, two, last) for two in BOTH for last in ("vault", "decoy")}
    STARTS = {k: j.result() for k, j in jobs.items()}
wrong = looked = 0
for two in BOTH:
    for kind in ("alone", "work") if two else ("alone", "work", "cut"):
        steps, said = compare(two, kind, RUNS, 0); looked += len(said)
        where = f"{'two devices' if two else 'one device'}, {dict(alone='opened and locked', work='worked in', cut='locked while the store of Get is being made')[kind]}"
        maybe = [k for k, v in said.items() if v[0] < 0.01]
        again = compare(two, kind, 2 * RUNS, RUNS)[1] if maybe else {}
        sure = [k for k in maybe if again.get(k, (1,))[0] < 1e-4]
        grows = [k for k in sure if k[2] == "size" and k[1].startswith(GROWS)]; sure = [k for k in sure if k not in grows]; wrong += len(sure)
        print(f"{where}: {len(steps)} looks, {len(said)} values, {len(maybe)} looked at again, {len(sure)} follow the name; {len(grows)} sizes that grew", flush=True)
        for s, f, what in sure: print(f"  after {s}: {f} {what}: the vault {short(again[s, f, what][1])}, the decoy {short(again[s, f, what][2])}")
        if loud: [print(f"    only once: {k} {said[k][0]:.4f}: {short(said[k][1])}, {short(said[k][2])}") for k in maybe if k not in sure and k not in grows]
print(f"{looked} values, {wrong} tell the vault from its decoy, {time.time() - began:.0f} s{', beside busy cores' if busy else ''}")
shutil.rmtree(room); sys.exit(1 if wrong else 0)
