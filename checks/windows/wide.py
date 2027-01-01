"""wide.py PROBE PEER NEW [TIMES=10]     two processes on one Windows PC, over tailcat's direct way: how long 10 MB take, TIMES connections with the sockets' room as Windows gives
it (plain) and TIMES with what the app asks for (wide), in turns of five; and how much of a burst a socket keeps.
PROBE: checks/windows/keys/build.sh's. PEER: checks/net/tailcat-peer, for a relay on 127.0.0.1. Whoever calls sees to it that the two reach no other machine."""
import json, os, pathlib, re, shutil, statistics, subprocess, sys, time
probe, peer = (str(pathlib.Path(x).resolve()) for x in sys.argv[1:3]); d = pathlib.Path(sys.argv[3]); d.mkdir(parents=True); d = d.resolve(); times = int((sys.argv[4:] or ["10"])[0])
by = os.environ.get("APP_BY", "").split(); theirs = (lambda p: "Z:" + str(p)) if by else str; bad = 0
def lost():
    if by: return 0
    t = subprocess.run(["netstat", "-s", "-p", "udp"], capture_output=True, text=True).stdout; m = re.search(r"Receive Errors\s*=\s*(\d+)", t); return int(m[1]) if m else sys.exit("FAIL netstat says: " + t)
print(subprocess.run([*by, probe, "room"], capture_output=True, text=True).stdout.strip(), flush=True)
for how in ("plain", "wide"):
    was = lost(); said = subprocess.run([*by, probe, "burst", how], capture_output=True, text=True).stdout.strip(); gone = lost() - was; kept = int((re.search(r"(\d+) of 3000", said) or [0, 0])[1]); print(f"{said}; Windows counts {gone} thrown away", flush=True)
    # Windows does not count what it throws away for want of room: seen here, so nothing is said of it below.
    bad += not said.startswith("ok") or (how == "wide" and kept < 3000) or (how == "plain" and kept == 3000)
relay = subprocess.Popen([peer, "serve", "-file", str(d / "real.json")], stdin=subprocess.PIPE, stdout=open(d / "relay.txt", "w"), stderr=subprocess.STDOUT)
try:
    for _ in range(200):
        try: real = json.loads((d / "real.json").read_text()); break
        except (OSError, ValueError): time.sleep(0.1)
    else: sys.exit("FAIL no relay: " + (d / "relay.txt").read_text(errors="replace")[-800:])
    (d / "root.pem").write_text(real["derp_tls_cert"])
    (d / "area.json").write_text(json.dumps({"RegionID": 900, "RegionCode": "test", "RegionName": "Test", "Nodes": [{"Name": "900a", "RegionID": 900, "HostName": "127.0.0.1", "IPv4": "127.0.0.1", "IPv6": "none", "STUNPort": -1, "DERPPort": real["derp_tls_port"]}]}))
    hows = dict(plain=probe, wide=probe); older = pathlib.Path(probe).with_name('keys-port-old.exe')
    if older.exists(): hows['old'] = str(older)
    took, gone, trip = {h: [] for h in hows}, {h: 0 for h in hows}, []
    for turn in range((times + 4) // 5):
        for how, exe in hows.items():
            word = "plain" if how == "old" else how; a = d / f"{how}{turn}"; log = open(d / f"{how}{turn}.txt", "w"); s = subprocess.Popen([*by, exe, "serve", theirs(d / "area.json"), theirs(d / "root.pem"), theirs(a), word], stdout=log, stderr=subprocess.STDOUT)
            end = time.time() + 30
            while not a.exists() and time.time() < end and s.poll() is None: time.sleep(0.05)
            was = lost()
            try: r = subprocess.run([*by, exe, "call", theirs(a), theirs(d / "root.pem"), "5", word], capture_output=True, text=True, timeout=400); said = r.stdout
            except subprocess.TimeoutExpired as e: said = (e.stdout or b"").decode(errors="replace") + "\nFAIL it did not end"
            gone[how] += lost() - was; s.kill(); s.wait(); a.unlink(missing_ok=True)
            for l in said.splitlines(): print(f"{how:6}{l}", flush=True)
            took[how] += [int(x) for x in re.findall(r"^ok   (\d+) ms", said, re.M)]; trip += [int(x) for x in re.findall(r"back in (\d+) us", said)]; bad += len(re.findall(r"^ok  ", said, re.M)) != 5
            if "ok  " not in said: print((d / f"{how}{turn}.txt").read_text(errors="replace")[-800:])
    for how, t in took.items(): print(f"{how}: {len(t)} of 10 MB, {statistics.median(t) if t else '-':.0f} ms in the middle, {min(t, default=0)} to {max(t, default=0)}" if t else f"{how}: none")
    print(f"the round trip was {min(trip, default=0)} to {max(trip, default=0)} us")
finally:
    relay.stdin.close()
    try: relay.wait(10)
    except subprocess.TimeoutExpired: relay.kill(); relay.wait()
    shutil.rmtree(d, ignore_errors=True)
print("good" if not bad else f"{bad} turns bad"); sys.exit(bad > 0)
