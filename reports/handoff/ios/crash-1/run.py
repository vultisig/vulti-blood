#!/usr/bin/env python3
# run.py mac|sim SCRATCH [UDID]     runs every case of the plain test programs once, waits 30 s after the last,
# and writes SCRATCH/out/<platform>.csv. Looks only at files whose name begins with a test process's own name.
import csv, glob, json, os, shutil, subprocess, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import find

plat, S = sys.argv[1], sys.argv[2]
udid = sys.argv[3] if len(sys.argv) > 3 else None
marker_file = f"{S}/marker.txt"; marker = open(marker_file, "rb").read()
host = os.path.expanduser("~/Library/Logs/DiagnosticReports")
places = [host, host + "/Retired"]
if udid:
    d = os.path.expanduser(f"~/Library/Developer/CoreSimulator/Devices/{udid}/data")
    places += [d + "/Library/Logs/CrashReporter", d + "/Library/Logs/DiagnosticReports", d + "/var/mobile/Library/Logs/CrashReporter"]
pre = {"mac": "vbm", "sim": "vbs"}[plat]
letter = {"plain": "p", "handlers": "h", "altstack": "a", "exchandler": "e", "nocore": "c", "nostderr": "n"}

C = [(k, m) for k in ("segv", "bus", "ill", "trap", "fpe", "fpe2", "abrt", "stack", "exc") for m in ("plain", "handlers")]
C += [("stack", "altstack"), ("exc", "exchandler"), ("exc", "plain,nostderr"), ("segv", "plain,nocore"), ("none", "plain")]
SW = [(k, m) for k in ("fatal", "fatalmsg", "oob", "nil") for m in ("plain", "handlers")]

def mine(name):
    got = []
    for p in places:
        got += glob.glob(f"{p}/{name}-2*") + glob.glob(f"{p}/{name}_2*") + glob.glob(f"{p}/{name}.*")
    return got

rows = []; start = time.strftime("%Y-%m-%d %H:%M:%S")
for prog, cases in (("ct", C), ("cs", SW)):
    for kind, modes in cases:
        name = f"{pre}-{kind}-" + "".join(letter[m] for m in modes.split(","))
        exe = f"{S}/bin/{name}"; shutil.copy(f"{S}/bin/{prog}-{plat}", exe)
        cmd = [exe, kind, modes, marker_file]
        if udid: cmd = ["xcrun", "simctl", "spawn", udid] + cmd
        t = time.time()
        try:
            r = subprocess.run(cmd, capture_output=True, timeout=60); status = r.returncode; err = r.stderr + r.stdout
        except subprocess.TimeoutExpired as e:
            status = "timeout"; err = (e.stderr or b"") + (e.stdout or b"")
        rows.append({"platform": plat, "program": {"ct": "C/ObjC", "cs": "Swift"}[prog], "kind": kind, "modes": modes, "process": name,
                     "status": status, "output_bytes": len(err), "output_marker": "FOUND" if find.search(marker, err) else "NOT FOUND",
                     "_t": t, "_seen": None})
        open(f"{S}/out/{name}.stderr", "wb").write(err)
last = time.time()
while time.time() < last + 32:
    for r in rows:
        if r["_seen"] is None and mine(r["process"]): r["_seen"] = time.time()
    time.sleep(0.5)
end = time.strftime("%Y-%m-%d %H:%M:%S")
made = []
for r in rows:
    files = mine(r["process"]); made += files
    r["report_appeared"] = "yes" if files else "no"
    r["report_after_s"] = "" if r["_seen"] is None else f"{max(0.0, r['_seen'] - r['_t']):.1f}"
    r["report_where"] = ";".join(sorted({os.path.dirname(f).replace(os.path.expanduser("~"), "~").replace(udid or "\0", "<udid>") for f in files}))
    r["report_marker"] = ""; r["report_forms"] = ""; r["report_registers"] = ""; r["exception"] = ""; r["asi"] = ""
    for f in files:
        data = open(f, "rb").read(); got = find.search(marker, data)
        r["report_marker"] = "FOUND" if got else "NOT FOUND"
        r["report_forms"] = " ".join(sorted({g.split("-", 1)[1] if g.startswith("word") else g for g in got}))
        r["report_registers"] = " ".join(find.registers(marker, data))
        try:
            b = json.loads(data.split(b"\n", 1)[1]); e = b.get("exception", {})
            r["exception"] = f"{e.get('type')} {e.get('signal')}"
            r["asi"] = "yes" if b.get("asi") else "no"
        except Exception as x:
            r["exception"] = f"unparsed: {type(x).__name__}"
    del r["_t"], r["_seen"]
with open(f"{S}/out/{plat}.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0])); w.writeheader(); w.writerows(rows)
open(f"{S}/out/{plat}.files", "w").write("\n".join(made) + "\n")
open(f"{S}/out/{plat}.window", "w").write(f"{start}\n{end}\n")
for r in rows: print(",".join(str(v) for v in r.values()))
