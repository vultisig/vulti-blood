#!/usr/bin/env python3
"""Walks on all cores, and what came of them.
  walks.py run <walker> <folder> [--minutes M] [--steps N] [--from SEED] [--jobs J] [--mix 1,1h,2,2h,3,3h,4,4h]
  walks.py shrink <walker> <file of lines> [<out>]      the shortest walk with the same fault
  walks.py stay <walker> <out.tsv> [--steps N] [--every N] [--devices 1]    one long walk: memory, handles, threads and time per step as it goes
  walks.py table <folder>                               what a run has reached, and every fault by its signature
A walk is `kind` (devices, 4: two people with a vault each, who share; h: with faults of disk and network; r: and with reads that fail) and `seed`. A program that traps, or says nothing for a minute, is a fault too: its
walk is made again line by line to learn the last one. Faults of one signature are kept once, with how often and the first seeds."""
import argparse, collections, concurrent.futures as cf, json, os, re, subprocess, sys, tempfile, threading, time
from pathlib import Path
QUIET = 60

def signature(text):
    t = re.sub(r"^FAULT ", "", text.strip())
    t = re.sub(r"\b[ABC]: ", "", t); t = re.sub(r"\b[ABC]\b", "X", t)
    t = re.sub(r"\b[0-9a-f]{6}\b", "ID", t)
    t = re.sub(r"(LOST: |^)(card|wifi|identity|key|secret|note|id|file|[\w.-]*\.(example|uk|0\.7)|garnet|\S*example\S*)( Thing)?( \d+)?( [^ ]*)*?(?= (ID|is on|is not))", r"\1ENTRY", t)
    return re.sub(r"\d+", "N", t)[:200]

def trap_of(said):
    lines = [l for l in said.splitlines() if l.strip()]
    for i, l in enumerate(lines):
        if "trap" in l.lower() or "panick" in l.lower() or "Sanitizer" in l:
            return "TRAP " + re.sub(r"0x[0-9a-f]+|\d+", "N", " | ".join(x.strip() for x in lines[i:i + 4]))[:300]
    return "TRAP " + (re.sub(r"\d+", "N", lines[-1])[:200] if lines else "nothing said")

def again(app, lines, quiet=QUIET):
    """The fault of these lines, or None; and how many of them were done."""
    with tempfile.NamedTemporaryFile("w", suffix=".walk", delete=False) as f: f.write("\n".join(lines) + "\n")
    try:
        try: r = subprocess.run([app, "again", f.name], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=quiet)
        except subprocess.TimeoutExpired as e: return "HANG", len(re.findall(rb"(?m)^\d+\t", e.stdout or b""))
        said = r.stdout.decode(errors="replace"); n = len(re.findall(r"(?m)^\d+\t", said))
        if r.returncode == 0: return None, n
        last = said.strip().splitlines()[-1]
        return (last if last.startswith("FAULT") else trap_of(said)), n
    finally: os.unlink(f.name)

def shrink(app, lines, jobs=4, say=lambda *_: None):
    head, body = [l for l in lines if l.startswith("seed\t")], [l for l in lines if l and not l.startswith(("seed\t", "#"))]
    fault, n = again(app, head + body)
    if fault is None: return None, lines
    want = signature(fault); body = body[:n]; size = max(1, len(body) // 2)
    first, body = body[:1], body[1:]                       # the setup stays
    quiet = 15 if fault != "HANG" else 20
    def bad(rest): f, _ = again(app, head + first + rest, quiet); return f is not None and signature(f) == want
    with cf.ThreadPoolExecutor(jobs) as pool:
        while True:
            cut, at = False, 0
            while at < len(body):
                tries = [(k, body[:k] + body[k + size:]) for k in range(at, len(body), size)][:jobs]
                good = next((t for t, b in zip(tries, pool.map(bad, [t[1] for t in tries])) if b), None)
                if good: body, at, cut = good[1], good[0], True
                else: at = tries[-1][0] + size
            say(f"{len(body)} lines, by {size}")
            if size == 1 and not cut: break
            size = max(1, size // 2) if not cut or size > 1 else 1
    fault, _ = again(app, head + first + body)
    return fault, head + first + body

class Tally:
    def __init__(s): s.lock = threading.Lock(); s.n = collections.Counter(); s.states = {}; s.ways = collections.Counter(); s.changes = collections.Counter(); s.faults = {}; s.slow = []

def batch(app, kind, seed, count, steps, t, folder):
    """`count` walks from `seed`; one that ends the program is written down, and the next one goes on after it."""
    devices, harsh = kind[0], {"h": ["harsh"], "r": ["blind"]}.get(kind[1:], []); end = seed + count
    while seed < end:
        p = subprocess.Popen([app, "many", str(seed), str(end - seed), str(steps), devices] + harsh, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        beat = [time.time()]; hung = [False]
        def watch():
            while p.poll() is None:
                time.sleep(1)
                if time.time() - beat[0] > QUIET: hung[0] = True; p.kill(); return
        threading.Thread(target=watch, daemon=True).start()
        at, tail, lines = seed, [], None
        for raw in p.stdout:
            beat[0] = time.time(); l = raw.decode(errors="replace").rstrip("\n"); w = l.split("\t")
            if lines is not None and w[0] != "END": lines.append(l); continue
            tail = (tail + [l])[-12:]
            if w[0] == "SEED":
                at = int(w[1]); t.lock.acquire(); t.n["walks"] += 1; t.n["walks " + kind] += 1; t.lock.release()
            elif w[0] == "BEGIN": lines = []; what = w[3]
            elif w[0] == "END": found(app, t, folder, what, kind, at, lines); lines = None
            elif w[0] == "STATE":
                with t.lock: t.states.setdefault(w[1], [kind, int(w[2])])
            elif w[0] == "WAY":
                with t.lock: t.ways[w[1] + " > " + w[2]] += 1
            elif w[0].startswith("CHANGE "):
                with t.lock: t.changes["\t".join(w[:-1])[7:]] += int(w[-1])
            elif w[0] == "SLOW":
                with t.lock: t.slow.append([kind] + w[1:])
            elif w[0] == "DONE":
                with t.lock: t.n["steps"] += int(w[2].split()[0]); t.n["done"] += int(w[3].split()[0])
        p.wait()
        if p.returncode in (0, 1) and not hung[0]: return
        # It ended in the middle of `at`: the same walk, each line said.
        r = subprocess.Popen([app, "one", str(at), str(steps), devices] + harsh, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        try: said = r.communicate(timeout=3 * QUIET)[0]
        except subprocess.TimeoutExpired: r.kill(); said = r.communicate()[0]
        said = said.decode(errors="replace")
        lines = [f"seed\t{at}\t{devices}"] + [l.split("\t", 1)[1] for l in said.splitlines() if re.match(r"\d+\t[A-CW]\t", l)]
        # By the step it stood at, or, where it came to its end after all, by the one that took longest: hiding a key in a picture takes a minute here
        # and is no fault, and another's hang must not lie under it.
        slow = sorted(((int(x[2].split()[0]), x[4:]) for x in (l.split("\t") for l in said.splitlines()) if x[0] == "SLOW" and len(x) > 5), reverse=True)
        step = lines[-1].split("\t")[1:] if r.returncode != 0 or not slow else slow[0][1]
        what = ("HANG at " + re.sub(r"[A-Z][\w ]* picture \d+", "a picture of the gallery", " ".join(step[:2]))) if hung[0] else trap_of("\n".join(tail)) if any("trap" in x for x in tail) else trap_of(said)
        with t.lock: t.n["steps"] += len(lines) - 1
        found(app, t, folder, what, kind, at, lines); seed = at + 1

def found(app, t, folder, what, kind, seed, lines):
    k = signature(what)
    with t.lock:
        f = t.faults.setdefault(k, dict(n=0, seeds=[], what=what, kind=kind)); f["n"] += 1
        if len(f["seeds"]) < 8: f["seeds"].append([kind, seed, len(lines) - 1])
        new = f["n"] == 1 or len(lines) < f["len"]
        if new: f["len"] = len(lines); f["file"] = "fault-%03d.walk" % (list(t.faults).index(k) + 1); (folder / f["file"]).write_text("# " + what + "\n" + "\n".join(lines) + "\n")
        if f["n"] == 1: print(f"{time.strftime('%H:%M:%S')} NEW {kind} seed {seed}: {what[:220]}", flush=True)

def save(t, folder, since):
    with t.lock:
        d = dict(n=dict(t.n), seconds=round(time.time() - since), states=t.states, ways=dict(t.ways), changes=dict(t.changes), faults=t.faults, slow=t.slow[:200])
        (folder / "tally.json").write_text(json.dumps(d, indent=1, ensure_ascii=False))

def run(a):
    folder = Path(a.folder); folder.mkdir(parents=True, exist_ok=True); t = Tally(); since = time.time(); end = since + a.minutes * 60
    mix = a.mix.split(","); seed = a.seed; lock = threading.Lock()
    def one(_):
        nonlocal seed
        while time.time() < end:
            with lock: at = seed; seed += 5
            batch(a.walker, mix[(at // 5) % len(mix)], at, 5, a.steps, t, folder)
            save(t, folder, since)
    with cf.ThreadPoolExecutor(a.jobs) as pool: list(pool.map(one, range(a.jobs)))
    save(t, folder, since); table(folder)

def table(folder):
    d = json.loads((Path(folder) / "tally.json").read_text()); n = d["n"]
    print(f"{n.get('walks', 0)} walks, {n.get('steps', 0)} steps ({n.get('done', 0)} of them did something), {d['seconds']} s, {n.get('steps', 0) / max(1, d['seconds']):.0f} steps a second; {len(d['states'])} states, {len(d['ways'])} ways between them")
    print("walks by kind: " + ", ".join(f"{k[6:]}: {v}" for k, v in sorted(n.items()) if k.startswith("walks ")))
    for k, f in sorted(d["faults"].items(), key=lambda x: -x[1]["n"]): print(f"{f['n']:5} {f['file']} ({f['len']} lines, {', '.join('%s/%d' % (s[0], s[1]) for s in f['seeds'][:4])})  {f['what'][:230]}")
    if d["slow"]: print(f"{len(d['slow'])} steps over 3 s, the first: " + "; ".join(" ".join(s) for s in d["slow"][:3]))

def stay(a):
    """One program that stays open. The model and the lines grow with it, and so does the vault, by what the walk adds: a rise is a question, not a verdict."""
    p = subprocess.Popen([a.walker, "one", str(a.seed), str(a.steps), a.devices], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    rows, n, ms, times, tail, since = [], 0, 0, [], [], time.time()
    def look():
        s = dict(l.split(":", 1) for l in open(f"/proc/{p.pid}/status") if ":" in l)
        times.sort(); at = lambda q: times[min(len(times) - 1, int(q * len(times)))] if times else 0
        rows.append((n, round(time.time() - since), int(s["VmRSS"].split()[0]) // 1024, len(os.listdir(f"/proc/{p.pid}/fd")), int(s["Threads"]), round(sum(times) / max(1, len(times)), 2), at(.5), at(.99), max(times or [0])))
        Path(a.out).write_text("steps\tseconds\tMB\thandles\tthreads\tms a step\tmedian\t99 of 100\tmost\n" + "\n".join("\t".join(map(str, r)) for r in rows) + "\n"); times.clear()
    for raw in p.stdout:
        l = raw.decode(errors="replace").rstrip("\n"); tail = (tail + [l[:300]])[-6:]
        m = re.search(r"\]  (\d+) ms$", l)
        if not m: continue
        n += 1; times.append(int(m[1]))
        if n % a.every == 0:
            try: look()
            except (OSError, KeyError): pass
    p.wait(); print(Path(a.out).read_text() if rows else "nothing measured"); print(f"ended: {p.returncode}, after {n} steps, {time.time() - since:.0f} s; " + tail[-1])

if __name__ == "__main__":
    p = argparse.ArgumentParser(); q = p.add_subparsers(dest="what", required=True)
    r = q.add_parser("run"); r.add_argument("walker"); r.add_argument("folder"); r.add_argument("--minutes", type=float, default=1); r.add_argument("--steps", type=int, default=200)
    r.add_argument("--from", dest="seed", type=int, default=1); r.add_argument("--jobs", type=int, default=os.cpu_count()); r.add_argument("--mix", default="1,1h,2,2h,3,3h,4,4h")
    s = q.add_parser("shrink"); s.add_argument("walker"); s.add_argument("file"); s.add_argument("out", nargs="?"); s.add_argument("--jobs", type=int, default=4)
    y = q.add_parser("stay"); y.add_argument("walker"); y.add_argument("out"); y.add_argument("--steps", type=int, default=20000); y.add_argument("--every", type=int, default=1000); y.add_argument("--devices", default="1"); y.add_argument("--from", dest="seed", type=int, default=1)
    q.add_parser("table").add_argument("folder")
    a = p.parse_args()
    if a.what == "run": run(a)
    elif a.what == "stay": stay(a)
    elif a.what == "table": table(a.folder)
    else:
        fault, lines = shrink(os.path.abspath(a.walker), Path(a.file).read_text().splitlines(), a.jobs, say=lambda x: None)
        if fault is None: sys.exit("no fault")
        text = "# " + fault + "\n" + "\n".join(l for l in lines if not l.startswith("#")) + "\n"
        (Path(a.out).write_text(text) if a.out else None); print(text)
