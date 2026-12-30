"""installed.py <older vulti-ui> <newer vulti-ui> <a released vault's folder: a.vultibackup code.png picture.png a.tsv, as move.py leaves them> <new folder> [apple]:
an older build of OURS is on a device with a vault, and a newer one is installed over it. The older one makes the vault (from the released backup, with keys of its
own), the newer opens it in the same folder and adds a login, the older opens it again; and the device's key file is the same all along.
With `apple` both programs have apple.patch, and the older one makes a second vault beside the first; the same is done with that one each time."""
import base64, json, os, pathlib, re, shutil, subprocess, sys

old, new, made, at = [pathlib.Path(a).resolve() for a in sys.argv[1:5]]
at.mkdir(parents=True)
PASS, NEW, NAME = "copper lantern 42", "another lantern 43", "moved vault"
good = wrong = 0
src = (pathlib.Path(__file__).resolve().parent / "move.py").read_text()
exec(compile(src[src.index("def check("):src.index("v = subprocess.Popen")], "move.py", "exec"))
exec(compile(src[src.index("def tsv("):src.index("def same(")] + src[src.index("def add("):src.index("# ---- the released vault")], "move.py", "exec"))


def run(app, script, name):
    (at / f"{name}.script").write_text("\n".join(script + ["end"]) + "\n")
    r = subprocess.run([app, "walk", home, at / f"{name}.script"], env=dict(os.environ, VULTI_XFER=str(at)), capture_output=True, timeout=300)
    text = (r.stdout + r.stderr).decode("utf-8", "replace")
    (at / f"{name}.log").write_text(text)
    bad = [l[:200] for l in text.splitlines() if l.startswith("FAIL")]
    check(not bad and "ok   end" in text, f"{name}: {sum(l.startswith('ok ') for l in text.splitlines())} steps {bad[:3]}")
    return text


def opened():
    return ["wait\tlocked\t8", "press\tUnlock", "wait\tkeyopen\t3", "drop\tnewpicture.png", "wait\temergencyopen\t30", f"type\tVault name\t{NAME}", "press\tOpen", "wait\tunlocked\t20"]


home = at / "device"
for kind in ("any", "backup"):
    (home / "open" / kind).mkdir(parents=True)
    shutil.copy(made / "a.vultibackup", home / "open" / kind)
if "apple" in sys.argv[5:]:
    (home / "own").mkdir()
    (home / "group").mkdir()
shutil.copy(made / "code.png", at)
shutil.copy(made / "picture.png", at)
at_ = at
A = (lambda f: {k: base64.b64decode(x).decode() for k, x in (l.split("\t") for l in f.read_text().splitlines())})(made / "a.tsv")
n = entries(A)
look = [f"waitentries\t{n}\t20", "state"] + compares(A)
text = run(old, ["wait\tlocked\t8", "press\tScan", "drop\tcode.png", "wait\temergencyopen\t5", f"type\tPassphrase\t{PASS}", f"type\tVault name\t{NAME}", "press\tOpen", "wait\trestoreoffer\t20",
                 "press\tChoose backup", "sleep\t1", "drop\tpicture.png", "wait\temergencyformtrue,emergencykey,failed\t60",
                 f"type\tPassphrase\t{NEW}", f"type\tRepeat passphrase\t{NEW}", "press\tMake code", "wait\temergencykey\t20", "savekey\tnewcode.png", "press\tNext", "wait\temergencypicture\t10", "sleep\t2", "press\tpicture 3", "waitpicture\t60", "savekey\tnewpicture.png",
                 "press\tCheck both", "wait\tcheckkey\t5", "drop\tnewcode.png", "sleep\t1", f"type\tPassphrase\t{NEW}", "press\tCheck", "sleep\t2", "drop\tnewpicture.png", "wait\tkeepbackup,seconddevice,unlocked\t60",
                 "press\tNot now", "wait\tunlocked\t10"] + look + ["lock", "wait\tlocked\t5"], "older makes it")
check(text.count("as typed") == len(compares(A)), f"older: {text.count('as typed')} of {len(compares(A))} logins as typed")
two = "apple" in sys.argv[5:]
SECOND = "second vault"
if two:
    # The one page of the older build that makes a second vault beside the first, on one device with keys of its own.
    text = run(old, ["wait\tlocked\t8", "press\tAdd another vault", "sleep\t1", "press\tAdd vault", "sleep\t1", "press\tDone", "sleep\t1", "press\tThis computer, a picture key", "press\tContinue", f"type\tVault name\t{SECOND}", f"type\tVault name again\t{SECOND}", "press\tCreate vault",
                     "wait\temergencyformtrue\t30", f"type\tPassphrase\t{NEW}", f"type\tRepeat passphrase\t{NEW}", "press\tMake code", "wait\temergencykey\t20", "savekey\tcode2.png", "press\tNext", "wait\temergencypicture\t10", "sleep\t2", "press\tpicture 3", "waitpicture\t60", "savekey\tpicture2.png",
                     "press\tCheck both", "wait\tcheckkey\t5", "drop\tcode2.png", "sleep\t1", f"type\tPassphrase\t{NEW}", "press\tCheck", "sleep\t2", "drop\tpicture2.png", "wait\tkeepbackup,seconddevice,unlocked\t60", "press\tNot now", "wait\tunlocked\t10"]
               + add("second.example", "Second-1!word") + ["waitentries\t1\t8", "lock", "wait\tlocked\t5"], "older makes a second one")
    run(old, ["wait\tlocked\t8", "press\tSwitch to", "sleep\t2"], "older, back to the first")
    check((home / "group/second-vault/vault.bin").exists() and (home / "group/active-vault").read_text() == "0", "two vaults lie there, the first in front")
key = (home / "test-key").read_bytes()
files = {str(p.relative_to(home)) for p in home.rglob("*") if p.is_file()}
for i, (app, who) in enumerate([(new, "newer opens it"), (old, "older opens it again"), (new, "newer once more")]):
    text = run(app, opened() + [f"waitentries\t{n + i}\t20", "state"] + compares(A) + add(f"step{i}.example", f"Step-{i}!word") + [f"waitentries\t{n + i + 1}\t8"] + ["\t".join(["compare", f"step{j}.example", "me", f"Step-{j}!word", ""]) for j in range(i + 1)] + ["lock", "wait\tlocked\t5"], who)
    if two:
        # The other one, which only what it had, and one more each time.
        t2 = run(app, ["wait\tlocked\t8", "press\tSwitch to", "sleep\t2", "press\tUnlock", "wait\tkeyopen\t3", "drop\tpicture2.png", "wait\temergencyopen\t30", f"type\tVault name\t{SECOND}", "press\tOpen", "wait\tunlocked\t20", f"waitentries\t{1 + i}\t10",
                       "compare\tsecond.example\tme\tSecond-1!word\t"] + add(f"other{i}.example", f"Other-{i}!word") + [f"waitentries\t{2 + i}\t8", "lock", "wait\tlocked\t5"], who + ", the second")
        # A process of its own: the driver draws no frames, and a second change of vaults waits for the end of the first one's movement.
        run(app, ["wait\tlocked\t8", "press\tSwitch to", "sleep\t2"], who + ", and back")
        front = (home / "group/active-vault").read_text()
        check(front == "0", f"{who}: the first is in front again ({front})")
        check(t2.count("as typed") == 1, f"{who}: the second vault has its login")
    want = len(compares(A)) + i + 1
    check(text.count("as typed") == want, f"{who}: {text.count('as typed')} of {want} logins as typed")
check((home / "test-key").read_bytes() == key, "the device's keys are the ones it had")
more = sorted({str(p.relative_to(home)) for p in home.rglob("*") if p.is_file() and "/slots/" not in str(p) and "/blobs/" not in str(p)} - files)
print("      new files since the older build made it:", more)
print(f"{good} good, {wrong} wrong")
sys.exit(wrong > 0)
