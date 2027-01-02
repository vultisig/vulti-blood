"""code_asked.py VULTI_UI BASE GO_PEER|- NEW_FOLDER i|tr|tri [HOW] [HOLD] [MOST]: how long until the request stands on the open device after a code was asked for at the locked one's browser door. Two copies of ours,
one vault, by the relays alone from the first link on: neither Bonjour nor a local dial. Run it by pair.sh (iroh's four relays; `i`), with a DERP relay of its own (`tr`):
    DELAY=100 checks/net/iroh/app/pair.sh IROH_RELAY python3 -I checks/net/iroh/app/code_asked.py ...      DELAY: ms each way to the relays
BASE: a folder with a vault, `mkdir BASE; VULTI_UI walk BASE blood/ui_app/scripts/create.txt`. GO_PEER: checks/net/tailcat-peer; `-` with `i`, which needs none. MOST: how many seconds it may take, 10 unless said. The last line says ok or FAILED, and the exit code is 1 when a step before went wrong,
nothing was shown, or it took longer. HOLD: seconds from the lock, or the start, to the ask.
HOW, together in one word: same; fresh: the locked one is started anew; swap: the locked one is the device with the higher number; sleepN: the open one's process is stopped for N s; gone (with DELAY, 0 too): the relays are away from 7.5 s after the lock for 4 s, and in that
time the open one loses its sessions without a word, so that the locked one has one with nobody; HOLD from 12 on; long, with fresh: the locked one's log
is so long that its summary is more than a frame (the walk's `longlog`)."""
import json, os, pathlib, shutil, subprocess, sys, time
ui, base, go, new, mode = sys.argv[1:6]; how = sys.argv[6] if len(sys.argv) > 6 else "same"; swap = "swap" in how; sleepy = "sleep" in how; import signal; hold = float(sys.argv[7]) if len(sys.argv) > 7 else 12; most = float(sys.argv[8]) if len(sys.argv) > 8 else 10; bad = 0
assert go != "-" or mode == "i"
d = pathlib.Path(new).absolute(); shutil.rmtree(d, ignore_errors=True); d.mkdir(); x = d / "x"; x.mkdir()
relay = slow = None
if go != "-":
    relay = subprocess.Popen([go, "serve", "-file", str(d / "real.json")], stdin=subprocess.PIPE, stdout=open(d / "relay.txt", "wb"), stderr=subprocess.STDOUT)
    while not (d / "real.json").exists() or not (d / "real.json").read_bytes(): time.sleep(.1)
    real = json.load(open(d / "real.json")); (d / "root.pem").write_text(real["derp_tls_cert"])
    port = real["derp_tls_port"]
    if os.environ.get("DELAY"): slow = subprocess.Popen([sys.executable, "-I", str(pathlib.Path(__file__).with_name("slow.py")), os.environ["DELAY"], f"127.0.0.1:9443=127.0.0.1:{port}"]); port = 9443
    (d / "area.json").write_text(json.dumps({"RegionID": 900, "RegionCode": "test", "RegionName": "Test", "Nodes": [{"Name": "900a", "RegionID": 900, "HostName": "127.0.0.1", "IPv4": "127.0.0.1", "IPv6": "none", "STUNPort": -1, "DERPPort": port}]}))
env = {**os.environ, "VULTI_NET": mode, **({"VULTI_AREA": str(d / "area.json"), "VULTI_ROOTS": str(d / "root.pem")} if relay else {}), "VULTI_STAMPS": "1", "VULTI_XFER": str(x), "VULTI_LINK": str(d / "nobody")}
shutil.copytree(base, d / "a"); (d / "b").mkdir()
for p in (d / "a").glob("*.png"): shutil.copy(p, x)
V = "blood test one"; n = 0
def start(who, script, limit=420):
    global n; n += 1; f = d / f"{n}{who}.txt"; f.write_text(script.strip("\n") + "\n"); log = d / f"{n}{who}.log"
    p = subprocess.Popen(["timeout", str(limit), ui, "walk", str(d / who), str(f)], stdout=open(log, "wb"), stderr=subprocess.STDOUT, start_new_session=True, env={**env, "VULTI_NAME": {"a": "Mac A", "b": "Phone B"}[who]}); p.log = log; return p
def end(what, *ps):
    global bad
    for p in ps: p.wait()
    wrong = [l for p in ps for l in p.log.read_text(errors="replace").splitlines() if l.startswith("FAIL") or "trap" in l]
    print(("ok   " if not wrong else "BAD  ") + what, *wrong[:6], sep="\n     " if wrong else "", flush=True); bad += bool(wrong); return not wrong
key = f"wait\tlocked\t8\npress\tUnlock\nwait\tkeyopen,namefalse\t3\n"
A1 = f"""wait\tlocked\t8
drop\t/x/picture.png
wait\temergencyopen\t20
type\tVault name\t{V}
press\tOpen
wait\tunlocked\t10
"""
try:
    end("first login", start("a", A1 + "nav\tadd\nsleep\t0.8\ntype\t#0\twww.amber.example\ntype\t#1\tada@mail.example\ntype\t#2\tTest-1!amber\npress\tSave\nwaitentries\t1\t8\nsleep\t1\npress\tLock\nwait\tlocked\t5\nend"))
    a = start("a", A1 + "waitquick\t10\nsleep\t0.6\npress\tAdd device\npress\tDevice. \nwait\tshowqr\t10\nsavekey\t/x/add.png\nwait\temergencyformtrue\t40\nsleep\t1\nstate\nend")
    b = start("b", "wait\tlocked\t8\nwaitfile\t/x/add.png\t30\ndrop\t/x/add.png\nwait\temergencyformtrue,unlocked,finished,failed\t60\nsleep\t1\nstate\nend")
    if not end("second device by the relay", a, b): print("code_asked: FAILED, no second device"); sys.exit(1)
    (x / "code.json").write_text(json.dumps({"type": "add-code", "host": "www.amber.example", "username": "ada@mail.example", "text": "otpauth://totp/amber.example:ada?secret=JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP&issuer=amber.example"}))
    (x / "query.json").write_text(json.dumps({"type": "query", "host": "www.amber.example"}))
    (x / "used.json").write_text(json.dumps({"type": "used", "host": "www.amber.example", "username": "ada@mail.example"}))
    host = f"wait\tlocked\t8\npress\tUnlock\nwait\tnamefalse\t3\ntype\tVault name\t{V}\npress\tUnlock\nwait\thosting\t10\nsavekey\t/x/u.png\nwait\tunlocked\t30\nsleep\t1\nbrowser\t/x/code.json\nsleep\t4\nlock\nwait\tlocked\t5\n"
    L, O = ("b", "a") if swap else ("a", "b")
    ask = "sleep\t{}\nstate\nbrowser\t/x/query.json\nbrowser\t/x/used.json\nsleep\t{}\nstate\nend"
    b = start(O, "wait\tlocked\t8\nwaitfile\t/x/u.png\t30\ndrop\t/x/u.png\nwait\tunlocked\t30\nstate\n" + ("sleep\t14\nforget\n" if "gone" in how else "") + "sleep\t0.5\nexpectnot\tada@mail.example · 2FA\n" * 700 + "tree\nend")
    if "fresh" in how:
        end("unlock and lock", start(L, host + "end")); a = start(L, "wait\tlocked\t8\n" + ("longlog\t14000\n" if "long" in how else "") + ask.format(hold, 70))
    else: a = start(L, host + ask.format(hold, 70))
    if sleepy:
        while not any("wait locked" in l and "[locked]" in l and "@" in l for l in a.log.read_text(errors="replace").splitlines()[8:]): time.sleep(.05)
        z = float(how.split("sleep")[1]); time.sleep(1); os.killpg(b.pid, signal.SIGSTOP); print(f"     the open one frozen for {z:g} s"); time.sleep(z); os.killpg(b.pid, signal.SIGCONT); print("     thawed, now", int(time.time() * 1000))
    if "gone" in how:
        while not any("wait locked" in l and "[locked]" in l for l in a.log.read_text(errors="replace").splitlines()[8:]): time.sleep(.02)
        time.sleep(8 - .5); pathlib.Path(os.environ["CUT"]).write_text("4"); print("     the relays away for 4 s; the open one forgets its sessions", flush=True)
    t = None; t0 = time.time()
    while t is None and time.time() < t0 + 330 and a.poll() is None:
        for l in a.log.read_text(errors="replace").splitlines():
            if "used.json" in l and "@" in l: t = int(l.rsplit("@", 1)[1]) / 1000; print("     asked:", l)
        time.sleep(.05)
    (x / "asked").write_text("1")
    seen = None
    while seen is None and time.time() < (t or time.time()) + 72 and b.poll() is None:
        for l in b.log.read_text(errors="replace").splitlines():
            if l.startswith("FAIL") and "expectnot" in l: seen = int(l.rsplit("@", 1)[1]) / 1000; break
        time.sleep(.1)
    print(f"RESULT {mode} {how} hold {hold:g}: " + (f"the open one shows it after {seen - t:.1f} s" if seen and t else "NOTHING on the open one"), flush=True)
    if not (seen and t and -.05 <= seen - t <= most): bad += 1      # Before the ask: it was something else.
    for p in (a, b): p.terminate(); p.wait()
    # Of the devices' own word: each connection that they opened. Two on one machine find each other on it, if the app lets them.
    dials = [l for f in d.glob("*.log") for l in f.read_text(errors="replace").splitlines() if "road: dial" in l and ": open" in l]
    near = sum("this network" in l for l in dials)
    if near or not dials: bad += 1; print(f"BAD  {near} of {len(dials)} connections went by the local network: this says nothing of the relay")
finally:
    if slow: slow.kill()
    if relay: relay.stdin.close(); relay.terminate()
print(f"code_asked: {'FAILED' if bad else 'ok'}, {mode} {how}, " + (f"{seen - t:.1f} s of {most:g}" if seen and t else "nothing was shown"))
sys.exit(bad > 0)
