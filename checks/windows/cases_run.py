"""cases_run.py PROGRAMS [WORKERS]      the app's own tests on this Windows (cases.exe and cases.tsv of cases_app.sh), each in a process of its own, as `blood test` has them. Good: it ends with 0 and says
"well". cases_known.txt names those that are for another system, with the reason, and each must still fail: one that does not is said, too. On Linux with WINE_BY=what starts Wine."""
import concurrent.futures, os, pathlib, subprocess, sys, tempfile, time
p = pathlib.Path(sys.argv[1]).resolve(); workers = int(sys.argv[2]) if len(sys.argv) > 2 else os.cpu_count(); by = [os.environ["WINE_BY"]] if "WINE_BY" in os.environ else []
known = dict(l.split("\t", 1) for l in (pathlib.Path(__file__).with_name("cases_known.txt")).read_text(encoding="utf-8").splitlines() if l and not l.startswith("#"))
rows = [l.split("\t") for l in (p / "cases.tsv").read_text(encoding="utf-8").splitlines()]; left = [r[4] for r in rows if r[1] == "left"]; rows = [r for r in rows if r[1] != "left"]
def one(r):
    n, where, slow, limit, name = r; most = max(int(limit) / 1000, 30) * 6; t = time.time()
    with tempfile.TemporaryFile() as f, tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as d:
        try: code = subprocess.run([*by, str(p / "cases.exe"), n], stdin=subprocess.DEVNULL, stdout=f, stderr=subprocess.STDOUT, timeout=most, cwd=d).returncode
        except subprocess.TimeoutExpired: code = f"not over in {most:.0f} s"
        f.seek(0); said = f.read().decode("utf-8", "replace")
    return r, code == 0 and said.replace("\r", "").endswith("well\n"), code, said, time.time() - t
good, bad, other, back = 0, [], [], []
with concurrent.futures.ThreadPoolExecutor(workers) as pool:
    for r, ok, code, said, took in pool.map(one, rows):
        key = f"{r[1]}: {r[4]}"
        if key in known: (back if ok else other).append(key); continue
        good += ok
        if not ok: bad.append(key); print(f"FAIL {key} ({code}, {took:.0f} s)\n" + "".join(f"       {l[:300]}\n" for l in said.strip().splitlines()[-12:]), flush=True)
for f in sorted({r[1] for r in rows}):   # for rows.py
    n = [f"{r[1]}: {r[4]}" for r in rows if r[1] == f]; print("file", f, len(n) - sum(k in bad or k in other for k in n), len(n), flush=True)
gone = [k for k in known if k not in {f"{r[1]}: {r[4]}" for r in rows}]
for k in back: print("FAIL it is among those for another system and it is well here:", k)
for k in gone: print("FAIL there is no such test any more:", k)
print(f"{good} of {len(rows) - len(other)} well, {len(bad)} not; {len(other)} are for another system (cases_known.txt), {len(left)} ask for what the test runner alone may have"); sys.exit(bool(bad or back or gone))
