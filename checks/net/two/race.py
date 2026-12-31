"""race.py: with both ways on, which one do two devices of a TEST vault take, and does a session stay on the relay while tailcat could go direct? Two homes behind routers on this machine
(../libtailcat/netlab.py), the relays of both kinds in the middle, MS (50) away each way; no public relay. Root.
  race.py NAT VULTI_UI IROH_RELAY TAILCAT_PEER NEW_FOLDER MODE STARTS [SECONDS]     NAT: nat, hard, cone, open ... as in netlab.py; MODE: ti both, t tailcat, i iroh
For each start and side: the ways that were dialled and won, from the road's own lines, and what the Inbox says each second."""
import collections, json, os, pathlib, re, shutil, signal, subprocess, sys, time
here = pathlib.Path(__file__).resolve().parent; IP = "198.51.100.1"; MS = os.environ.get("MS", "50")
def until(f, most=60):
    t = time.time()
    while not (f.exists() and f.stat().st_size):
        if time.time() > t + most: sys.exit(f"race: no {f.name}")
        time.sleep(.02)
def app(ui, d, w, script, mode, folder, log, x):
    env = {**os.environ, "VULTI_NET": mode, "VULTI_THREADS": "1", "VULTI_STAMPS": "1", "VULTI_NAME": f"Mac {w.upper()}", "VULTI_XFER": str(x), "VULTI_LINK": str(d / "nobody"), "VULTI_AREA": str(d / "area.json"), "VULTI_ROOTS": str(d / "root.pem")}
    return subprocess.Popen(["timeout", "120", ui, "walk", str(folder), str(script)], stdout=open(log, "wb"), stderr=subprocess.STDOUT, env=env)
if sys.argv[1] == "middle":
    d, relay, peer = pathlib.Path(sys.argv[2]), sys.argv[3], sys.argv[4]
    ps = [subprocess.Popen([str(here / "rig.sh"), "relays", relay, str(d / "ca")], stdout=open(d / "iroh.txt", "wb"), stderr=subprocess.STDOUT),
          subprocess.Popen([peer, "serve", "-file", str(d / "real.json")], stdin=subprocess.PIPE, stdout=open(d / "tailcat.txt", "wb"), stderr=subprocess.STDOUT, env={**os.environ, "VN_RELAY_IP": IP})]
    until(d / "real.json"); time.sleep(.3); r = json.load(open(d / "real.json")); (d / "root.pem").write_text(r["derp_tls_cert"])
    ps.append(subprocess.Popen([sys.executable, "-I", str(here / "../iroh/app/slow.py"), MS, f"{IP}:4430={IP}:{r['derp_tls_port']}", *(f"{IP}:346{i}={IP}:344{i}" for i in range(1, 5))]))
    (d / "area.json").write_text(json.dumps({"RegionID": 900, "RegionCode": "test", "RegionName": "Test", "Nodes": [{"Name": "900a", "RegionID": 900, "HostName": IP, "IPv4": IP, "IPv6": "none", "STUNPort": r["stun_port"], "DERPPort": 4430}]}))
    while not (d / "stop").exists(): time.sleep(.2)
    for p in ps: p.kill()
elif sys.argv[1] == "home":
    w, d, ui, mode, starts, seconds = sys.argv[2], pathlib.Path(sys.argv[3]), sys.argv[4], sys.argv[5], int(sys.argv[6]), int(sys.argv[7]); until(d / "area.json"); time.sleep(1); o = "BA"["ab".index(w)]
    if w == "a":
        r = subprocess.run([sys.executable, "-I", str(here / "make.py"), ui, str(d / "v")], env={**os.environ, "VULTI_NET": "ti", "VULTI_AREA": str(d / "area.json"), "VULTI_ROOTS": str(d / "root.pem")}, capture_output=True, text=True); (d / "made").write_text(r.stdout + r.stderr + "\n")
    until(d / "made", 200)
    if "make: ok" not in (d / "made").read_text(): sys.exit((d / "made").read_text())
    s = d / f"{w}.txt"; s.write_text("wait\tlocked\t8\ndrop\t/x/picture.png\nwait\temergencyopen\t20\ntype\tVault name\tblood test one\npress\tOpen\nwait\tunlocked\t10\npress\tInbox\n" + "sleep\t1\ntree\n" * seconds + "end\n")
    for k in range(starts):
        f = d / f"{k:02d}{w}"; shutil.copytree(d / "v" / w, f); (d / f"ready{k}{w}").write_text("1"); until(d / f"ready{k}{'ba'['ab'.index(w)]}", 150); time.sleep(.3)
        app(ui, d, w, s, mode, f, d / f"{k:02d}{w}.log", f / "kit").wait()
    (d / f"over{w}").write_text("1"); until(d / f"over{'ba'['ab'.index(w)]}", 150)
    if w == "b": (d / "stop").write_text("1"); time.sleep(.6)
else:
    nat, ui, relay, peer, new, mode, starts = sys.argv[1:8]; seconds = sys.argv[8] if len(sys.argv) > 8 else "30"; d = pathlib.Path(new).absolute(); d.mkdir(); ui, relay, peer = map(os.path.abspath, (ui, relay, peer))
    subprocess.run([str(here / "rig.sh"), "ca", str(d / "ca")], check=True)
    env = {k: v for k, v in os.environ.items() if k.lower() not in ("https_proxy", "http_proxy", "all_proxy", "ssl_cert_file", "ssl_cert_dir")}; env["BASE"] = "346"; me = [sys.executable, "-I", str(here / "race.py")]
    home = lambda w: [str(here / "rig.sh"), "with", str(d / "ca"), IP, *me, "home", w, str(d), ui, mode, starts, seconds]
    r = subprocess.run([sys.executable, "-I", str(here / "../libtailcat/netlab.py"), nat, *me, "middle", str(d), relay, peer, "--", *home("a"), "--", *home("b")], env=env)
    won, ways, first = collections.Counter(), collections.Counter(), []
    for k in range(int(starts)):
        said = []
        for w in "ab":
            f = d / f"{k:02d}{w}.log"
            if not f.exists(): said.append(f"{w}: no log"); continue
            L = f.read_text(errors="replace").splitlines(); dials = [m[1] for l in L if (m := re.search(r"road: dial, (\w+): open", l))]; won.update(dials); seen = []; way = None; t0 = None
            for l in L:
                if m := re.search(r"Connected \((\w+)\)", l): way = m[1]
                if "  @" in l and l.rsplit("@", 1)[1].isdigit():
                    ms = int(l.rsplit("@", 1)[1])
                    if "press Inbox" in l: t0 = ms
                    if l.startswith("    ") and t0: seen.append(((ms - t0) / 1000, way or "-")); way = None
            turns = [(t, x) for i, (t, x) in enumerate(seen) if i == 0 or seen[i - 1][1] != x]; ways[seen[-1][1] if seen else "none"] += 1
            counts = {n.name: n.read_text() for n in (d / f"{k:02d}{w}").rglob("net.trial*")}
            said.append(f"{w}: dialled and won {'+'.join(dials) or 'nothing'}; " + ", ".join(f"{x} from {t:.0f} s" for t, x in turns) + (f"; {counts}" if counts else ""))
        print(f"{k:2d}  " + "  |  ".join(said))
    print(f"race: {nat}, {mode}, {starts} starts: won: {dict(won)}; the way after {seconds} s, both sides: {dict(ways)}; the lab ended with {r.returncode}")
