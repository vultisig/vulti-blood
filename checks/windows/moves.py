"""moves.py APP JARS CORE NEW     a vault moves between the released version 26.9 and the Blood app on one Windows PC, by its backup (decision 73): checks/upgrade/move.py's two parts that need
no network, with its driver. APP: vulti.exe of the test build. JARS: run.jar, v26.9.jar, v26.9-driver.jar, shared, jna, zxing, i18n (runner-build.sh). CORE: the released vulti_ffi.dll, built
here from its source. NEW: a new folder; it is taken away at the end, for test vaults do not leave the machine.
  backup out    a released vault with everything in it, its backup, code and picture key, restored on the Blood app on a device with no vault: every login as the released version shows it
  again         the app ended and started anew opens it with its new picture key, with the login saved there
  backup back   the Blood app's own backup. Its vault has a picture alone and no code (decision 81), and the released version wants two keys: it says no, and changes nothing of its own
On Linux, to try it: APP_BY is what stands before APP and its arguments, PATHS=wine turns the paths into Windows'."""
import base64, json, os, pathlib, re, shutil, subprocess, sys
import segno

app, jars, core, at = pathlib.Path(sys.argv[1]).resolve(), pathlib.Path(sys.argv[2]).resolve(), pathlib.Path(sys.argv[3]).resolve(), pathlib.Path(sys.argv[4])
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
v = subprocess.Popen([java, "-Xmx1200m", "-Xss8m", f"-Dvulti.clock={at / 'clock'}", "-Dfile.encoding=UTF-8", "-cp", os.pathsep.join(str(jars / n) for n in ("run.jar", "zxing.jar", "shared", "jna.jar", "i18n")), "UpgradeKt", "serve", str(work), "v26.9", str(at)],
    env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=open(at / "released.err", "w"), text=True, encoding="utf-8")
def ask(*a):
    v.stdin.write("\t".join(map(str, a)) + "\n"); v.stdin.flush()
    for l in v.stdout:
        if l.startswith("= "): print("     26.9:", a[0], "->", l[2:].strip()[:300], flush=True); return l[2:].strip()
    sys.exit("FAIL the released version ended: " + (at / "released.err").read_text(errors="replace")[-1500:])
def shown(name): return {k: base64.b64decode(x).decode() for k, x in (l.split("\t") for l in (at / name).read_text(encoding="utf-8").splitlines())}
def blood(name, script):
    (at / f"{name}.script").write_text("\n".join(script + ["end"]) + "\n", encoding="utf-8", newline="\n"); (at / "b1").mkdir(exist_ok=True)
    with open(at / f"{name}.log", "wb") as log:
        p = subprocess.Popen([*by, str(app), "walk", theirs(at / "b1"), theirs(at / f"{name}.script")], env=dict(env, VULTI_XFER=theirs(at)), stdout=log, stderr=subprocess.STDOUT)
        try: p.wait(400)
        except subprocess.TimeoutExpired: p.kill()
    text = (at / f"{name}.log").read_text(encoding="utf-8", errors="replace"); wrong = [l[:240] for l in text.splitlines() if l.startswith("FAIL")]
    check(not wrong and "ok   end" in text, f"{name}: {sum(l.startswith('ok ') for l in text.splitlines())} steps {wrong[:3]}")
    if wrong or "ok   end" not in text: print(text[-1500:])
    return text
def fields(line):
    if "item=-" not in line or "file=-" not in line or "deleted=false" not in line: return None
    return [json.loads(re.search(rf'(?:,|\(){f}=("(?:[^"\\]|\\.)*")', line)[1]) for f in ("host", "username", "password", "notes")]
def compares(have):
    logins = [f for k, x in have.items() if k.startswith("entries/") and (f := fields(x))]
    return ["\t".join(["compare", *f]) for f in logins if all(c >= " " and c not in "\u2028\u2029" for x in f for c in x) and f[0] and sum(g[:2] == f[:2] for g in logins) == 1]

try:
    ask("solo", "A", NAME, 5); ask("shown", "A", "a.tsv"); ask("backup", "A", "a.vultibackup"); A = shown("a.tsv"); n = sum(k.startswith("entries/") for k in A); same = compares(A)
    segno.make((at / "code.txt").read_text(), error="m").save(str(at / "code.png"), scale=8, border=4)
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
finally:
    v.stdin.close()
    try: v.wait(30)
    except subprocess.TimeoutExpired: v.kill()
    if "KEEP" not in os.environ: shutil.rmtree(at, ignore_errors=True)
print(f"{good} good, {bad} bad"); sys.exit(bad > 0)
