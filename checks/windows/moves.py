"""moves.py APP JARS CORE NEW [PEER LINK]     a vault moves between the released version 26.9 and the Blood app on one Windows PC, by its backup (decision 73): checks/upgrade/move.py's two parts that need
no network, with its driver. APP: vulti.exe of the test build. JARS: run.jar, v26.9.jar, v26.9-driver.jar, shared, jna, zxing, i18n (runner-build.sh). CORE: the released vulti_ffi.dll, built
here from its source. NEW: a new folder; it is taken away at the end, for test vaults do not leave the machine.
  backup out    a released vault with everything in it, its backup, code and picture key, restored on the Blood app on a device with no vault: every login as the released version shows it
  again         the app ended and started anew opens it with its new picture key, with the login saved there
  backup back   the Blood app's own backup. Its vault has a picture alone and no code (decision 81), and the released version wants two keys: it says no, and changes nothing of its own
With PEER (checks/net/tailcat-peer, a relay on 127.0.0.1) and LINK (a folder with the released app's own library of tailcat): one vault on both, as move.py's `device out` and `device back`.
  device out    the Blood app is added to the released vault: every login is there, and what each side saves arrives at the other, over two unlocks
  device back   a released device is added to the Blood app's vault; the same
Whoever calls sees to it that none of the three programs reaches another machine (the workflow: Windows' firewall), and that both trust the relay's certificate (root.pem, by CERT's word).
On Linux, to try it: APP_BY=env and WINE_BY (what starts Wine, with the variables of WENV), PATHS=wine turns the paths into Windows'."""
import base64, json, os, pathlib, re, shutil, subprocess, sys, time
import segno

app, jars, core, at = pathlib.Path(sys.argv[1]).resolve(), pathlib.Path(sys.argv[2]).resolve(), pathlib.Path(sys.argv[3]).resolve(), pathlib.Path(sys.argv[4])
peer, link = [pathlib.Path(x).resolve() for x in sys.argv[5:7]] if len(sys.argv) > 6 else (None, None)
at.mkdir(parents=True); at = at.resolve(); by = os.environ.get("APP_BY", "").split()
theirs = (lambda p: "Z:" + str(p)) if os.environ.get("PATHS") == "wine" else str
PASS, NAME, good, bad = "copper lantern 42", "moved vault", 0, 0
def check(ok, what):
    global good, bad
    good, bad = good + bool(ok), bad + (not ok); print("ok  " if ok else "FAIL", what, flush=True)

# The driver finds a version's library by this name, on every system.
work = at / "work"; (work / "cores/v26.9").mkdir(parents=True); shutil.copy(core, work / "cores/v26.9/libv26.9.so"); (work / "jars").mkdir()
for n in ("v26.9.jar", "v26.9-driver.jar", "v26.9-desk.jar"): shutil.copy(jars / n, work / "jars")
(at / "clock").write_bytes(bytes(16)); env = {k: v for k, v in os.environ.items() if k not in ("JAVA_TOOL_OPTIONS", "_JAVA_OPTIONS")}
java = str(pathlib.Path(env["JAVA_HOME"]) / "bin/java") if env.get("JAVA_HOME") else "java"
relay, net = None, {}
if peer:
    relay = subprocess.Popen([str(peer), "serve", "-file", str(at / "real.json")], env=env, stdin=subprocess.PIPE, stdout=open(at / "relay.txt", "w"), stderr=subprocess.STDOUT)
    for _ in range(200):
        try: real = json.loads((at / "real.json").read_text()); break
        except (OSError, ValueError): time.sleep(0.1)
    else: sys.exit("FAIL no relay: " + (at / "relay.txt").read_text(errors="replace")[-800:])
    (at / "root.pem").write_text(real["derp_tls_cert"]); env["SSL_CERT_FILE"] = str(at / "root.pem")
    if os.environ.get("CERT"): subprocess.run([*os.environ["CERT"].split(), str(at / "root.pem")], check=True, stdout=subprocess.DEVNULL)
    (at / "region.json").write_text(json.dumps({"RegionID": 900, "RegionCode": "test", "RegionName": "Test", "Nodes": [{"Name": "900a", "RegionID": 900, "HostName": "127.0.0.1", "IPv4": "127.0.0.1", "IPv6": "none", "STUNPort": -1, "DERPPort": real["derp_tls_port"]}]}))
    net = dict(VULTI_NET="lt", VULTI_KIND="_vulti._tcp", VULTI_PORT="47823", VULTI_AREA=theirs(at / "region.json"), VULTI_ROOTS=theirs(at / "root.pem"), VULTI_NAME="Blood")
v = subprocess.Popen([java, *([f"-Djna.library.path={link}"] if link else []), "-Xmx1200m", "-Xss8m", f"-Dvulti.clock={at / 'clock'}", "-Dfile.encoding=UTF-8", "-cp", os.pathsep.join(str(jars / n) for n in ("run.jar", "zxing.jar", "shared", "jna.jar", "i18n")), "UpgradeKt", "serve", str(work), "v26.9", str(at)],
    env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=open(at / "released.err", "w"), text=True, encoding="utf-8")
def ask(*a):
    v.stdin.write("\t".join(map(str, a)) + "\n"); v.stdin.flush()
    for l in v.stdout:
        if l.startswith("= "): print("     26.9:", a[0], "->", l[2:].strip()[:300], flush=True); return l[2:].strip()
    sys.exit("FAIL the released version ended: " + (at / "released.err").read_text(errors="replace")[-1500:])
def shown(name): return {k: base64.b64decode(x).decode() for k, x in (l.split("\t") for l in (at / name).read_text(encoding="utf-8").splitlines())}
def begin(name, script, folder="b1", net={}):
    (at / f"{name}.script").write_text("\n".join(script + ["end"]) + "\n", encoding="utf-8", newline="\n"); (at / folder).mkdir(exist_ok=True); more = dict(net, VULTI_XFER=theirs(at))
    return subprocess.Popen([*by, *([f"WENV={' '.join(f'{k}={x}' for k, x in more.items())}", os.environ["WINE_BY"]] if by else []), str(app), "walk", theirs(at / folder), theirs(at / f"{name}.script")], env=dict(env, **more), stdout=open(at / f"{name}.log", "wb"), stderr=subprocess.STDOUT)
def done(p, name):
    try: p.wait(400)
    except subprocess.TimeoutExpired: p.kill()
    text = (at / f"{name}.log").read_text(encoding="utf-8", errors="replace"); wrong = [l[:240] for l in text.splitlines() if l.startswith("FAIL")]
    check(not wrong and "ok   end" in text, f"{name}: {sum(l.startswith('ok ') for l in text.splitlines())} steps {wrong[:3]}")
    if wrong or "ok   end" not in text: print(text[-1500:])
    return text
def blood(name, script): return done(begin(name, script), name)
def picture(name): segno.make((at / f"{name}.txt").read_text(), error="m").save(str(at / f"{name}.part.png"), scale=8, border=4); (at / f"{name}.part.png").replace(at / f"{name}.png")
def fields(line):
    if "item=-" not in line or "file=-" not in line or "deleted=false" not in line: return None
    return [json.loads(re.search(rf'(?:,|\(){f}=("(?:[^"\\]|\\.)*")', line)[1]) for f in ("host", "username", "password", "notes")]
def compares(have):
    logins = [f for k, x in have.items() if k.startswith("entries/") and (f := fields(x))]
    return ["\t".join(["compare", *f]) for f in logins if all(c >= " " and c not in "\u2028\u2029" for x in f for c in x) and f[0] and sum(g[:2] == f[:2] for g in logins) == 1]

try:
    ask("solo", "A", NAME, 5); ask("shown", "A", "a.tsv"); ask("backup", "A", "a.vultibackup"); A = shown("a.tsv"); n = sum(k.startswith("entries/") for k in A); same = compares(A)
    picture("code")
    for kind in ("any", "backup"): (at / "b1/open" / kind).mkdir(parents=True); shutil.copy(at / "a.vultibackup", at / "b1/open" / kind)
    text = blood("restore", ["wait\tlocked\t20", "press\tScan", "drop\tcode.png", "wait\temergencyopen\t15", f"type\tPassphrase\t{PASS}", f"type\tVault name\t{NAME}", "press\tOpen", "wait\trestoreoffer\t60",
        "press\tChoose backup", "sleep\t1", "state", "drop\tpicture.png", "wait\temergencypicture,failed\t120", "sleep\t2", "press\tpicture 3", "waitpicture\t180", "savekey\tnewpicture.png", "press\tSave to Files", "sleep\t1",
        "press\tSave a second copy", "sleep\t1", "press\tNext", "wait\tcheckkey\t15", "drop\tnewpicture.png", "wait\tkeepbackup,failed\t120", "state", "press\tSave a backup…", "wait\tseconddevice,unlocked,failed\t120", "state",
        "wait\tunlocked\t20", f"waitentries\t{n}\t60", "state"] + same + ["nav\tadd", "type\t#0\tblood1.example", "type\t#1\tme", "type\t#2\tBlood-1!word", "press\tSave", f"waitentries\t{n + 1}\t20", "lock", "wait\tlocked\t10"])
    check(len(same) > 9 and text.count("as typed") == len(same), f"backup out: {text.count('as typed')} of {len(same)} logins as the released version shows them; {n} entries in all")
    text = blood("again", ["wait\tlocked\t20", "press\tUnlock", "wait\tkeyopen\t10", "drop\tnewpicture.png", "wait\temergencyopen\t60", f"type\tVault name\t{NAME}", "press\tOpen", "wait\tunlocked\t60", f"waitentries\t{n + 1}\t30"]
        + same + ["compare\tblood1.example\tme\tBlood-1!word\t", "nav\tsettings", "sleep\t1", "press\tBackup and export", "press\tSave encrypted backup…", "sleep\t4", "lock", "wait\tlocked\t10"])
    check(text.count("as typed") == len(same) + 1, f"again: {text.count('as typed')} of {len(same) + 1} as they were")
    saved = sorted((at / "b1/saved").glob("*.vultibackup"), key=lambda p: p.stat().st_mtime)[-1:]; check(len(saved) == 1 and saved[0].stat().st_size > 1000, "the app saved a backup of its own")
    if saved:
        shutil.copy(saved[0], at / "b.vultibackup"); said = ask("restoreWith", "R", "b.vultibackup", NAME, "newpicture.png", "newpicture.png")
        check(said.startswith("it says: "), "backup back: the released version, given the one key there is, does not open it and says so")
        ask("shown", "A", "a2.tsv"); check(shown("a2.tsv") == A, "the released version's own vault is as it was")
    if peer:
        def add(host, word): return ["nav\tadd", f"type\t#0\t{host}", "type\t#1\tme", f"type\t#2\t{word}", "press\tSave"]
        def together(folder, letter, tag):
            for k in range(2):
                code, word, back = f"{tag}{k}", f"App-{tag}{k}!word", f"Rel-{tag}{k}!word"; ask("host", letter, NAME, f"{code}.txt"); picture(code)
                p = begin(code, ["wait\tlocked\t20", "press\tScan", f"drop\t{code}.png", "wait\tunlocked\t90"] + add(f"app-{code}.example", word) + [f"waitentry\trel-{code}.example\t{back}\t60", "sleep\t2", "lock", "wait\tlocked\t10"], folder, net)
                check(ask("end", letter).startswith("Unlocked"), f"{tag}: unlock {k}, by the code that the released version shows")
                ask("login", letter, f"rel-{code}.example", "you", back); check(ask("has", letter, word, 60).startswith("yes"), f"{tag}: what the app saves arrives at the released version, {k}")
                done(p, code); ask("lock", letter)
        ask("addkey", "A", NAME, "add.txt"); picture("add")
        p = begin("added", ["wait\tlocked\t20", "press\tScan", "drop\tadd.png", "wait\temergencyformtrue,unlocked,failed\t120", "state", "press\tSaved on my other device", "wait\tunlocked\t20", f"waitentries\t{n}\t60", "state"] + same + ["sleep\t2", "lock", "wait\tlocked\t10"], "b2", net)
        ask("end", "A"); text = done(p, "added"); check(text.count("as typed") == len(same), f"device out: {text.count('as typed')} of {len(same)} logins as the released version shows them"); together("b2", "A", "out")
        p = begin("adds", ["wait\tlocked\t20", "press\tUnlock", "wait\tkeyopen\t10", "drop\tnewpicture.png", "wait\temergencyopen\t60", f"type\tVault name\t{NAME}", "press\tOpen", "wait\tunlocked\t60", "nav\tsettings", "sleep\t1", f"press\t{NAME}", "sleep\t1", "press\tAdd device", "press\tDevice. ",
            "wait\tshowqr\t30", "savekey\tpair.png", "wait\temergencyformtrue,failed\t120", "state", "press\tSaved on my other device", "wait\tunlocked\t20", "sleep\t2", "lock", "wait\tlocked\t10"], "b1", net)
        for _ in range(1200):
            if (at / "pair.png").exists() or p.poll() is not None: break
            time.sleep(0.1)
        time.sleep(0.5); ask("scan", "C", "pair.png"); ask("end", "C"); done(p, "adds"); together("b1", "C", "back"); ask("host", "C", NAME, "last.txt"); picture("last")
        p = begin("last", ["wait\tlocked\t20", "press\tScan", "drop\tlast.png", "wait\tunlocked\t90", "sleep\t30", "lock", "wait\tlocked\t10"], "b1", net); check(ask("end", "C").startswith("Unlocked"), "last: unlocked"); check(ask("whole", "C", 25).startswith("whole"), "device back: the vault's files arrive")
        ask("shown", "C", "c.tsv"); C = shown("c.tsv"); keep = [k for k in A if k.startswith(("entries/", "bytes/"))]; lost = [k for k in keep if A[k] != C.get(k)]
        check(len(keep) > 60 and not lost, f"device back: {len(keep) - len(lost)} of {len(keep)} values of the first vault are on the released device as they were"); done(p, "last")
finally:
    v.stdin.close()
    if relay: relay.stdin.close()
    try: v.wait(30)
    except subprocess.TimeoutExpired: v.kill()
    if relay: relay.kill(); relay.wait()
    if "KEEP" not in os.environ: shutil.rmtree(at, ignore_errors=True)
print(f"{good} good, {bad} bad"); sys.exit(bad > 0)
