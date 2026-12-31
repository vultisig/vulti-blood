#!/usr/bin/env python3
"""How long two devices that open together take to say "Linked", by the onlooker's own way in (a folder as the link, jobs in line), one version beside another.
  links.py <starts> <name>=<vulti-ui>=<folder devices.sh made> ...      beside twice as many busy loops as there are cores; the versions take turns
For each start and device: from pressing Unlock (B: from dropping the code) to unlocked, and from unlocked to Linked, in ms; NEVER after 60 s. Test vaults alone."""
import concurrent.futures, os, shutil, subprocess, sys, tempfile, time
from pathlib import Path
A = "wait\tlocked\t8\npress\tUnlock\nwait\tnamefalse\t3\ntype\tVault name\tblood test one\npress\tUnlock\nwait\thosting\t30\nsavekey\tu.png\nwait\tunlocked\t60\nexpect\tLinked to Mac B\t60\nsleep\t1"
B = "wait\tlocked\t8\nwaitfile\tu.png\t60\ndrop\tu.png\nwait\tunlocked\t60\nexpect\tLinked to Mac A\t60\nsleep\t1"
def walk(app, d, script, called, link):
    lines = script.split("\n"); (d / "s.txt").write_text(script + "\n"); at = time.time(); took = {}; end = at + 240; when = {}
    p = subprocess.Popen([app, "walk", d, d / "s.txt"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=dict(os.environ, FORCED=str(d / "forced"), **({"LD_PRELOAD": os.environ["PRE"]} if "PRE" in os.environ else {}), VULTI_STOPS="1", VULTI_NAME=called, VULTI_LINK=str(link)))
    for l in lines:
        while not (d / "held").exists() and p.poll() is None and time.time() < end: time.sleep(0.001)
        if not (d / "held").exists(): break
        now = time.time(); took[l] = (now - at) * 1000; when[l] = (at * 1000, now * 1000); at = now; (d / "held").unlink()
    if time.time() >= end: p.kill()
    said = p.communicate()[0].decode(errors="replace"); bad = [l for l in said.splitlines() if l.startswith("FAIL")]
    un = took.get("wait\tunlocked\t60"); li = next((v for k, v in took.items() if k.startswith("expect")), None)
    a, b = when.get("wait\tunlocked\t60", (0, 0)); f = [tuple(map(float, x.split())) for x in (d / "forced").read_text().split("\n") if x] if (d / "forced").exists() else []
    f = [t for e, t in f if a <= e <= b + 1]; said_disk = f", of it the disk {sum(f):.0f} in {len(f)}" if f else ""
    return (said_disk, un, None if bad or li is None else li, "; ".join(bad))
starts = int(sys.argv[1]); versions = [v.split("=") for v in sys.argv[2:]]; got = {v[0]: [] for v in versions}
loops = [subprocess.Popen([sys.executable, "-c", "while True: pass"]) for _ in range(0 if "IDLE" in os.environ else 2 * os.cpu_count())]
try:
    for i in range(starts):
        for name, app, made in versions:
            r = Path(tempfile.mkdtemp()); (r / "link").mkdir()
            for x in "ab": shutil.copytree(Path(made) / "pair" / x, r / x, ignore=shutil.ignore_patterns("*.png", "held"))
            os.symlink(r / "a/u.png", r / "b/u.png")
            with concurrent.futures.ThreadPoolExecutor(2) as pool:
                x = pool.submit(walk, app, r / "a", A, "Mac A", r / "link"); y = pool.submit(walk, app, r / "b", B, "Mac B", r / "link"); x, y = x.result(), y.result()
            got[name].append((x, y)); shutil.rmtree(r)
            f = lambda v: "NEVER" if v is None else f"{v:.0f}"
            print(f"LINK {name} start {i + 1}: A unlocked {f(x[1])}{x[0]}, linked {f(x[2])} | B unlocked {f(y[1])}{y[0]}, linked {f(y[2])} {x[3]} {y[3]}", flush=True)
finally: [p.kill() for p in loops]
for name, rs in got.items():
    for k, who in enumerate("AB"):
        v = sorted(r[k][2] if r[k][2] is not None else 10**9 for r in rs); print(f"LINKS {name} {who}: median {v[len(v) // 2]:.0f}, worst {v[-1]:.0f} ms of {len(v)}")
