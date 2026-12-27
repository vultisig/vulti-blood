#!/usr/bin/env python3
# run-app.py SCRATCH UDID [KIND:MODE ...]   the TEST app in my own simulator: each case once; a new vbct-app*.ips within 30 s?
import csv, glob, json, os, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import find
S, U = sys.argv[1], sys.argv[2]
cases = [c.split(":") for c in sys.argv[3:]] or [(k, m) for k in ("segv", "trap", "abrt", "exc", "fatal", "bloodsegv") for m in ("plain", "handlers")] + [("bloodtrap", "plain"), ("bloodtrap", "handlers")]
marker = open(f"{S}/marker.txt", "rb").read()
host = os.path.expanduser("~/Library/Logs/DiagnosticReports")
home = subprocess.run(["xcrun", "simctl", "getenv", U, "HOME"], capture_output=True, text=True).stdout.strip()
ID = "org.vulti.blood.crashtest"; AFTER = float(os.environ.get("AFTER", "6"))
def mine(): return set(glob.glob(f"{host}/vbct-app*")) | set(glob.glob(f"{home}/Library/Logs/CrashReporter/vbct-app*"))
def running(): return subprocess.run(["xcrun", "simctl", "spawn", U, "launchctl", "list"], capture_output=True, text=True).stdout.count(ID) > 0
rows = []; start = time.strftime("%Y-%m-%d %H:%M:%S"); made = []
for kind, mode in cases:
    name = f"app-{kind}-{mode}"; errp = f"{S}/out/{name}.stderr"; inside = home + "/" + errp.replace("/private/", "", 1)
    for p in (errp, inside):
        if os.path.exists(p): os.remove(p)
    before = mine()
    env = dict(os.environ, SIMCTL_CHILD_VB_CT_KIND=kind, SIMCTL_CHILD_VB_CT_MODE=mode, SIMCTL_CHILD_VB_CT_AFTER=str(AFTER), SIMCTL_CHILD_CFLOG_FORCE_STDERR="YES")
    if os.environ.get("SCRIPT"): env["SIMCTL_CHILD_VB_SCRIPT"] = open(os.environ["SCRIPT"]).read()
    subprocess.run(["xcrun", "simctl", "launch", "--terminate-running-process", f"--stderr={errp}", U, ID], env=env, capture_output=True)
    t0 = time.time(); time.sleep(AFTER + 1); gone = None; new = set(); seen = None
    if os.environ.get("SHOT"): subprocess.run(["xcrun", "simctl", "io", U, "screenshot", f"{S}/out/{name}.png"], capture_output=True)
    while True:
        if gone is None and not running(): gone = time.time()
        new = mine() - before
        if new and seen is None: seen = time.time()
        if gone and (new or time.time() > gone + 30): break
        if time.time() > t0 + AFTER + 60: break
        time.sleep(0.5)
    err = b""
    for p in (inside, errp):
        if os.path.exists(p): err = open(p, "rb").read(); open(errp, "wb").write(err); break
    r = {"platform": "sim app", "kind": kind, "modes": mode, "process_ended": "yes" if gone else "NO", "output_bytes": len(err),
         "output_marker": "FOUND" if find.search(marker, err) else "NOT FOUND", "report_appeared": "yes" if new else "no",
         "report_after_crash_s": f"{seen - gone:.1f}" if (seen and gone) else "", "report_marker": "", "report_forms": "", "report_registers": "", "exception": "", "asi": ""}
    for f in new:
        made.append(f); data = open(f, "rb").read(); got = find.search(marker, data)
        r["report_marker"] = "FOUND" if got else "NOT FOUND"
        r["report_forms"] = " ".join(sorted({g.split("-", 1)[1] if g.startswith("word") else g for g in got}))
        r["report_registers"] = " ".join(find.registers(marker, data))
        for extra in os.environ.get("ALSO", "").split("|"):
            if extra and extra.encode() in data: r["report_forms"] += f" [test-vault text #{os.environ['ALSO'].split('|').index(extra)} FOUND]"
        try:
            b = json.loads(data.split(b"\n", 1)[1]); e = b.get("exception", {}); r["exception"] = f"{e.get('type')} {e.get('signal')}"; r["asi"] = "yes" if b.get("asi") else "no"
        except Exception as x: r["exception"] = "unparsed"
    rows.append(r); print(",".join(str(v) for v in r.values()), flush=True)
end = time.strftime("%Y-%m-%d %H:%M:%S"); tag = os.environ.get("TAG", "app")
with open(f"{S}/out/{tag}.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0])); w.writeheader(); w.writerows(rows)
open(f"{S}/out/{tag}.files", "a").write("".join(x + "\n" for x in made)); open(f"{S}/out/{tag}.window", "w").write(f"{start}\n{end}\n")
