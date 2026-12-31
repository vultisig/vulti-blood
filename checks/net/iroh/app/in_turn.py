"""in_turn.py VULTI_UI BASE GO_PEER|- NEW_FOLDER i|tr|tri [ROUNDS] [both]: two copies of ours by the relays alone (run as code_asked.py) open and lock in turn, and ask each other for a code. Each round the one shows
a code and the other scans it, both are open; the first locks and asks; the other locks too, and the first asks again. The next round it is the other way round. Every ask has to come up once on the other one,
by the relay and not by the local network (each connection that was opened is looked at), no more (`both`: when both are locked the other one asks at the same
moment), and the sessions between the two may not throw each other out: how many connections each opened is counted, and more than MOST a round is a loop. The last line says ok or FAILED."""
import json, os, pathlib, shutil, subprocess, sys, time
ui, base, go, new, mode = sys.argv[1:6]; rounds = int(sys.argv[6]) if len(sys.argv) > 6 else 6; both = "both" in sys.argv[7:]; bad = 0; MOST = 12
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
    a = start("a", A1 + "waitquick\t10\nsleep\t0.6\npress\tAdd device\nwait\tshowqr\t10\nsavekey\t/x/add.png\nwait\temergencyformtrue\t40\nsleep\t1\nstate\nend")
    b = start("b", "wait\tlocked\t8\nwaitfile\t/x/add.png\t30\ndrop\t/x/add.png\nwait\temergencyformtrue,unlocked,finished,failed\t60\nsleep\t1\nstate\nend")
    if not end("second device by the relay", a, b): print("in_turn: FAILED, no second device"); sys.exit(1)
    (x / "code.json").write_text(json.dumps({"type": "add-code", "host": "www.amber.example", "username": "ada@mail.example", "text": "otpauth://totp/amber.example:ada?secret=JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP&issuer=amber.example"}))
    (x / "query.json").write_text(json.dumps({"type": "query", "host": "www.amber.example"}))
    (x / "used.json").write_text(json.dumps({"type": "used", "host": "www.amber.example", "username": "ada@mail.example"}))
    asked = []; MARK = "ada@mail.example · 2FA"
    # A look every quarter of a second; what is up is set aside, so that a second time is seen as one.
    def looks(seconds): return "".join(f"sleep\t0.25\nexpectnot\t{MARK}\npress\tShare\npress\tDone\n" for _ in range(int(seconds * 4)))
    def shows(k): return f"press\tUnlock\nwait\tnamefalse\t5\ntype\tVault name\t{V}\npress\tUnlock\nwait\thosting\t10\nsavekey\t/x/r{k}.png\nwait\tunlocked\t40\n"
    ask = "browser\t/x/query.json\nbrowser\t/x/used.json\n"
    one, two = ["wait\tlocked\t8\n"], ["wait\tlocked\t8\n"]
    for k in range(rounds):
        h, o = (one, two) if k % 2 == 0 else (two, one)
        h.append(f"state\n" + shows(k) + ("sleep\t1\nbrowser\t/x/code.json\n" if k == 0 else "") + "sleep\t3\nlock\nwait\tlocked\t5\n" + (f"sleep\t{[0, 1, 4][k % 3]}\n" if k % 3 else "") + ask + "sleep\t14\nbrowser\t/x/used.json\n" + (looks(12) if both else "sleep\t12\n"))
        o.append(f"state\nwaitfile\t/x/r{k}.png\t60\ndrop\t/x/r{k}.png\nwait\tunlocked\t40\n" + looks(13) + "lock\nwait\tlocked\t5\n" + (looks(1) + ask + looks(11) if both else looks(13)) + "sleep\t1\n")
    a, b = start("a", "".join(one) + "end", 390), start("b", "".join(two) + "end", 390)
    for p in (a, b): p.wait()
    A, B = (p.log.read_text(errors="replace").splitlines() for p in (a, b))
    seen, dials, steps, near = [], [], [], 0
    for who, L in (("a", A), ("b", B)):
        was = False
        for l in L:
            at = int(l.rsplit("@", 1)[1]) / 1000 if "  @" in l else 0
            if "browser used.json" in l and l.startswith("ok"): asked.append((at, who))
            if "expectnot" in l:
                up = l.startswith("FAIL")
                if up and not was: seen.append((at, who))
                was = up
            if "road: dial" in l and ": open" in l: dials.append(who); near += "this network" in l
            if "trap" in l or l.startswith("FAIL") and not any(x in l for x in ("expectnot", "press Share", "press Done")): steps.append(who + ": " + l[:150])
        if not any(l.startswith("ok   end") for l in L): steps.append(who + " did not come to its end")
    asked.sort(); seen.sort()
    for i, (t, who) in enumerate(asked):
        to = min([x for x, w in asked[i + 1:] if w == who], default=1e18)
        came = [x - t for x, w in seen if w != who and t - .05 <= x < to]
        good = len(came) == 1 and came[0] < 10; bad += not good
        print(("ok   " if good else "BAD  ") + f"ask {i + 1} of {who}: " + (", ".join(f"{x:.1f} s" for x in came) or "NOT SHOWN") + ("" if len(came) < 2 else f"   SHOWN {len(came)} TIMES"), flush=True)
    for x in steps[:8]: print("BAD   " + x)
    if near: print(f"BAD  {near} of {len(dials)} connections went by the local network: this says nothing of the relay"); bad += 1
    bad += len(steps); loop = len(dials) > MOST * rounds; bad += loop
    print(("BAD  " if loop else "ok   ") + f"{len(dials)} connections opened in {rounds} rounds")
finally:
    if slow: slow.kill()
    if relay: relay.stdin.close(); relay.terminate()
print(f"in_turn: {'FAILED' if bad or not asked else 'ok'}, {mode}, {len(asked)} asks in {rounds} rounds")
sys.exit(bad > 0 or not asked)
