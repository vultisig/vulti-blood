#!/usr/bin/env python3
"""Random walks through the real program (`vulti-ui walk`), whose memory is searched after each Lock for every password the walk made. Linux.
  memory.py <vulti-ui> <folder walk.sh made> <walker> [--walks N] [--from SEED] [--steps N] [--jobs J]
The steps are those of a walk of one device (`walker one`), said in the script lines of blood/ui_app/walk.blood; a press that has nothing to press there
does nothing. The passwords come from files (`typefile`), so that neither the script nor the program's log has one. As a check of the search itself, each
walk is also searched while its vault is open: one in which nothing is found then counts for nothing. Prints counts and steps, never a secret.
Exit 1 with one that is left."""
import argparse, concurrent.futures as cf, os, re, shutil, subprocess, sys, tempfile, time
from pathlib import Path
OPEN = ["press\tUnlock", "drop\tpicture.png", "wait\temergencyopen\t20", "type\tVault name\tblood test one", "press\tOpen", "wait\tunlocked\t10"]
NOT = ("Delete vault", "Lock", "Unlock", "Scan", "Add device", "picture ", "Hide", "Export", "Create", "Forget")

def script(walker, seed, steps, folder):
    """Its lines, and for each the secrets that have been typed by then."""
    said = subprocess.run([walker, "one", str(seed), str(steps), "1"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=120).stdout.decode(errors="replace")
    out, words, hosts = [], [], []
    def put(*lines): out.extend((l, len(words)) for l in lines)
    def secret(text):
        # One of its own: the walk's may be in another walk's file, and must be long enough not to be met by chance.
        w = f"Wm{seed}x{len(words)}-" + "".join(chr(97 + (seed * 31 + len(words) * 17 + i * i * 7) % 26) for i in range(14)); words.append(w)
        (folder / f"f{len(words)}").write_text(w); return f"f{len(words)}"
    put(*OPEN); n = 0
    for l in said.splitlines():
        m = re.match(r"\d+\tA\t(.*)", l)
        if not m: continue
        a = m[1].split("\t"); k = a[0]
        if k == "add":
            f = secret(a[3]); host = f"site{len(words)}.example"; hosts.append(host)
            put("nav\tadd", f"type\t#0\t{host}", f"type\t#1\t{a[2]}", f"typefile\t#2\t{f}", "press\tSave", "nav\tback")
        elif k == "edit" and hosts: put(f"openentry\t{hosts[int(a[1]) % len(hosts)]}", "press\tEdit", f"typefile\t#2\t{secret('')}", "press\tSave", "press\tReveal", "read", "nav\tback")
        elif k == "item" and a[1] == "wifi": put("nav\titem:wifi", "type\t#0\tNet", f"typefile\t#1\t{secret('')}", "press\tSave", "nav\tback")
        elif k == "note": put("nav\tnewnote", f"typefile\t#0\t{secret('')}", *(["nav\tback"] if len(words) % 2 else ["lock", *OPEN]))
        elif k == "look" and hosts: put(f"openentry\t{hosts[int(a[1]) % len(hosts)]}", "press\tReveal", "read", "press\tCopy password")
        # Not into any field that is there: this program may be at another page than the walk was, a plain field is told of, and then stands in the walk's own log.
        elif k in ("type", "paste") and "Zq7" in m[1]: continue
        elif k == "type" and a[2]: put(f"type\t#{a[1]}\t{a[2]}")
        elif k == "press" and not a[1].startswith(NOT): put(f"press\t{a[1]}")
        elif k in ("lock", "open", "kill", "quit", "idle"): put("lock", *OPEN)
        n += 1
        if n % 40 == 0: put("lock", *OPEN)
    put("lock"); return out, words

def count(pid, words):
    c = dict.fromkeys(range(len(words)), 0)
    if not words: return c
    find = re.compile(b"|".join(w.encode() for w in words)); at = {w.encode(): i for i, w in enumerate(words)}
    with open(f"/proc/{pid}/mem", "rb", 0) as mem:
        for line in open(f"/proc/{pid}/maps"):
            m = re.match(r"([0-9a-f]+)-([0-9a-f]+) (r\S+) \S+ \S+ \S+\s*(.*)", line)
            if not m or "[v" in m[4] or "w" not in m[3]: continue
            try: mem.seek(int(m[1], 16)); b = mem.read(int(m[2], 16) - int(m[1], 16))
            except OSError: continue
            for x in find.finditer(b): c[at[x[0]]] += 1
    return c

def walk(a, seed):
    with tempfile.TemporaryDirectory(prefix="memory") as t:
        d = Path(t) / "v"; shutil.copytree(Path(a.made) / "wrong", d); (d / "held").unlink(missing_ok=True)
        steps, words = script(a.walker, seed, a.steps, d); (d / "s.txt").write_text("\n".join(s for s, _ in steps) + "\n")
        log = open(Path(t) / "log", "w+b"); p = subprocess.Popen([a.app, "walk", d, d / "s.txt"], stdout=log, stderr=subprocess.STDOUT, env=dict(os.environ, VULTI_STOPS="1"))
        seen, locks, left, i, end = 0, 0, [], 0, time.time() + 240
        while i < len(steps):
            while not (d / "held").exists() and p.poll() is None and time.time() < end: time.sleep(0.001)
            if not (d / "held").exists(): break
            s, n = steps[i]
            if s == "lock":
                locks += 1; c = count(p.pid, words[:n]); more = {k: v for k, v in c.items() if v}
                if more: left.append((i, sum(more.values()), len(more), [x.split("\t")[0] + " " + x.split("\t")[1] if "\t" in x else x for x, _ in steps[max(0, i - 6):i]]))
            elif i + 1 < len(steps) and steps[i + 1][0] == "lock": seen += sum(1 for v in count(p.pid, words[:n]).values() if v)
            (d / "held").unlink(); i += 1
        p.kill() if i < len(steps) else None; p.wait(); log.seek(0); said = log.read().decode(errors="replace")
        trap = next((l for l in said.splitlines() if "blood trap" in l), "")
        return seed, i, len(steps), len(words), locks, seen, left, trap

q = argparse.ArgumentParser(); q.add_argument("app"); q.add_argument("made"); q.add_argument("walker")
for n, v in (("--walks", 8), ("--from", 1), ("--steps", 120), ("--jobs", 2)): q.add_argument(n, type=int, default=v, dest="seed" if n == "--from" else None)
a = q.parse_args(); a.app = os.path.abspath(a.app); a.walker = os.path.abspath(a.walker); bad = locks = steps = words = blind = 0
with cf.ThreadPoolExecutor(a.jobs) as pool:
    for seed, i, n, w, l, seen, left, trap in pool.map(lambda s: walk(a, s), range(a.seed, a.seed + a.walks)):
        locks += l; steps += i; words += w; blind += not seen
        for at, places, k, before in left: print(f"seed {seed}, step {at}: {k} secrets in {places} places after Lock; before it: " + "; ".join(before), flush=True)
        if trap or i < n: print(f"seed {seed}: ended at step {i} of {n}. {trap[:200]}", flush=True)
        bad += bool(left) + bool(trap or i < n)
print(f"{a.walks} walks, {steps} steps, {words} secrets, {locks} searches after Lock, {bad} walks with something wrong; {blind} in which the search found nothing while open")
sys.exit(1 if bad or blind == a.walks else 0)
