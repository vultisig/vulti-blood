"""move.py <vulti-ui> <work folder> <version> <new folder>: a vault moves across between a released version and the Blood APP, as decision 73 has it, both ways.
Runs as reach.py does, under `checks/net/libtailcat/live.sh ... with`. A vault with everything in it (Driver.fill) is made by the released version.
  backup out   its backup, code and picture key restored on the Blood app, on a device with no vault
  backup back  the Blood app's own backup, code and picture key of that vault restored on a released device with no vault
  device out   the Blood app added to the released vault as a second device; each side's login arrives at the other
  device back  a released device added to the Blood app's vault; the same
Compared: every login by what the app shows of it, every entry and file by count; and back in the released version every value it shows."""
import base64, fcntl, json, os, pathlib, re, shutil, socket, struct, subprocess, sys, time
import segno

here = pathlib.Path(__file__).resolve().parent
app, work, version, at = pathlib.Path(sys.argv[1]).resolve(), pathlib.Path(sys.argv[2]).resolve(), sys.argv[3], pathlib.Path(sys.argv[4])
real = json.load(open("real.json"))
at.mkdir(parents=True)
at = at.resolve()
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
fcntl.ioctl(s, 0x8916, struct.pack("16sHH4s8x", b"lo:1", socket.AF_INET, 0, socket.inet_aton("100.64.0.7")))
s.close()
(at / "region.json").write_text(json.dumps({"RegionID": 900, "RegionCode": "test", "RegionName": "Test", "Nodes": [
    {"Name": "900a", "RegionID": 900, "HostName": "127.0.0.1", "IPv4": "127.0.0.1", "IPv6": "none", "STUNPort": -1, "DERPPort": real["derp_tls_port"]}]}))
PASS, NEW, NAME = "copper lantern 42", "another lantern 43", "moved vault"
good = wrong = 0


def check(ok, what):
    global good, wrong
    good, wrong = good + bool(ok), wrong + (not ok)
    print("ok   " if ok else "WRONG", what, flush=True)


v = subprocess.Popen([here / "run.sh", work, "serve", version, at], env=dict(os.environ, JNA_PATH=os.environ["GO_LIB"], HEAP="1200m"), stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=open(at / "released.err", "w"), text=True)


def ask(*a):
    v.stdin.write("\t".join(map(str, a)) + "\n")
    v.stdin.flush()
    for l in v.stdout:
        if l.startswith("= "):
            print("     released:", a[0], a[1] if len(a) > 1 else "", "->", l[2:].strip()[:300], flush=True)
            return l[2:].strip()
    raise SystemExit("the released version ended")


def picture(name):
    segno.make((at / f"{name}.txt").read_text(), error="m").save(str(at / f"{name}.part.png"), scale=8, border=4)
    (at / f"{name}.part.png").rename(at / f"{name}.png")


def blood(folder, script, name, wait=True):
    (at / f"{name}.script").write_text("\n".join(script + ["end"]) + "\n")
    env = dict(os.environ, VULTI_NET="lt", VULTI_KIND="_vulti._tcp", VULTI_PORT="47823", VULTI_AREA=str(at / "region.json"), VULTI_ROOTS=os.environ["SSL_CERT_FILE"], VULTI_XFER=str(at), VULTI_NAME=f"Blood {folder}")
    (at / folder).mkdir(exist_ok=True)
    p = subprocess.Popen([app, "walk", at / folder, at / f"{name}.script"], env=env, stdout=open(at / f"{name}.log", "wb"), stderr=subprocess.STDOUT)
    if not wait:
        return p
    return done(p, name)


def done(p, name):
    try:
        p.wait(240)
    except subprocess.TimeoutExpired:
        p.kill()
    text = (at / f"{name}.log").read_text(errors="replace")
    bad = [l[:200] for l in text.splitlines() if l.startswith("FAIL")]
    check(not bad and "ok   end" in text, f"{name}: {sum(l.startswith('ok ') for l in text.splitlines())} steps {bad[:3]}")
    return text


def tsv(name):
    return {k: base64.b64decode(x).decode() for k, x in (l.split("\t") for l in (at / name).read_text().splitlines())}


def fields(line):
    if "item=-" not in line or "file=-" not in line or "deleted=false" not in line:
        return None
    return [json.loads(re.search(rf'(?:,|\(){f}=("(?:[^"\\]|\\.)*")', line)[1]) for f in ("host", "username", "password", "notes")]


def compares(shown):
    """`compare` lines for the logins that a line can say, the first of its site and name."""
    logins = [f for k, x in shown.items() if k.startswith("entries/") and (f := fields(x))]
    plain = [f for f in logins if all(c >= " " and c not in "\u2028\u2029" for x in f for c in x) and f[0] and sum(g[:2] == f[:2] for g in logins) == 1]
    return ["\t".join(["compare", *f]) for f in plain]


def entries(shown):
    return sum(k.startswith("entries/") for k in shown)


def same(want, got, what, new):
    """Every entry and file as it was, and one login more."""
    keep = [k for k in want if k.startswith(("entries/", "bytes/"))]
    bad = [k for k in keep if want[k] != got.get(k)]
    more = [k for k in got if k.startswith("entries/") and k not in want]
    check(not bad and len(more) == len(new) and all(any(n in got[k] for k in more) for n in new), f"{what}: {len(keep)} values the same, {len(bad)} not, {len(more)} new")
    for k in bad[:3]:
        print("       ", k, "\n         want", want[k][:300], "\n         got ", got.get(k, "(none)")[:300])


def alone(app):
    """Whether this build gives a vault on one device a picture key alone (decision 81), with no code and no passphrase."""
    return b"Save a second copy" in pathlib.Path(app).read_bytes()


def new_keys(app, code="newcode.png", picture="newpicture.png", restored=False):
    """From the form that a restore or a new vault on one device ends in, to the open vault: its new keys made, saved, and shown once."""
    choose = ["wait\temergencypicture,failed\t60", "sleep\t2", "press\tpicture 3", "waitpicture\t60", f"savekey\t{picture}"]
    if alone(app):
        return choose + ["press\tSave to Files", "sleep\t1", "press\tSave a second copy", "sleep\t1", "press\tNext", "wait\tcheckkey\t5", f"drop\t{picture}", "wait\tkeepbackup,failed\t60", "state",
                         "press\tSave a backup…", "wait\tseconddevice,unlocked,failed\t60", "state"] + ([] if restored else ["press\tNot now"]) + ["wait\tunlocked\t10"]
    return ["wait\temergencyformtrue,failed\t60", "state", f"type\tPassphrase\t{NEW}", f"type\tRepeat passphrase\t{NEW}", "press\tMake code", "wait\temergencykey\t20", f"savekey\t{code}", "press\tNext"] + choose + [
        "press\tCheck both", "wait\tcheckkey\t5", f"drop\t{code}", "sleep\t1", f"type\tPassphrase\t{NEW}", "press\tCheck", "sleep\t2", "state", f"drop\t{picture}", "wait\tkeepbackup,seconddevice,unlocked\t60", "state", "press\tNot now", "wait\tunlocked\t10"]


def add(host, word):
    return ["nav\tadd", f"type\t#0\t{host}", "type\t#1\tme", f"type\t#2\t{word}", "press\tSave"]


# ---- the released vault
ask("solo", "A", NAME, 5)
ask("shown", "A", "a.tsv")
ask("backup", "A", "a.vultibackup")
A = tsv("a.tsv")
picture("code")
for kind in ("any", "backup"):
    (at / "b1/open" / kind).mkdir(parents=True, exist_ok=True)
    shutil.copy(at / "a.vultibackup", at / "b1/open" / kind)

# ---- backup out: the code first, then the backup and the picture; new keys for the new device
text = blood("b1", ["wait\tlocked\t8", "press\tScan", "drop\tcode.png", "wait\temergencyopen\t5", f"type\tPassphrase\t{PASS}", f"type\tVault name\t{NAME}", "press\tOpen", "wait\trestoreoffer\t20",
                    "press\tChoose backup", "sleep\t1", "state", "drop\tpicture.png"] + new_keys(app, restored=True) + [f"waitentries\t{entries(A)}\t20", "state"] + compares(A) + add("blood1.example", "Blood-1!word") + [f"waitentries\t{entries(A) + 1}\t8", "lock", "wait\tlocked\t5"], "restore")
check(text.count("as typed") == len(compares(A)), f"backup out: {text.count('as typed')} of {len(compares(A))} logins as typed")

# ---- backup back
def opened():
    return ["wait\tlocked\t8", "press\tUnlock", "wait\tkeyopen\t3", "drop\tnewpicture.png", "wait\temergencyopen\t30", f"type\tVault name\t{NAME}", "press\tOpen", "wait\tunlocked\t20"]


blood("b1", opened() + ["nav\tsettings", "sleep\t1", "press\tBackup and export", "press\tSave encrypted backup…", "sleep\t2", "lock", "wait\tlocked\t5"], "backup")
saved = sorted((at / "b1/saved").glob("*.vultibackup"), key=lambda p: p.stat().st_mtime)[-1:]
check(len(saved) == 1, f"backup back: the app saved {[p.name for p in saved]}")
if saved:
    shutil.copy(saved[0], at / "b.vultibackup")
    if alone(app):
        # There is no code, and the released versions ask for one: such a vault moves back by Add device alone (decision 81, the owner was told).
        check(ask("restore", "R", "b.vultibackup", "newpicture.png", NEW, "newpicture.png", NAME).startswith("FAILED"), "backup back: a backup that opens with the picture alone is refused by the released version")
    elif ask("restore", "R", "b.vultibackup", "newcode.png", NEW, "newpicture.png", NAME) and ask("shown", "R", "r.tsv") == "shown":
        same(A, tsv("r.tsv"), "backup back", ["Blood-1!word"])


def together(folder, letter, n, tag):
    """The released device shows a code, the app scans it: each side's new login must arrive at the other."""
    for k in range(2):
        code = f"{tag}{k}"
        ask("host", letter, NAME, f"{code}.txt")
        picture(code)
        word, back = f"App-{tag}{k}!word", f"Rel-{tag}{k}!word"
        p = blood(folder, ["wait\tlocked\t8", "press\tScan", f"drop\t{code}.png", "wait\tunlocked\t60"] + add(f"app-{tag}{k}.example", word) + [f"waitentry\trel-{tag}{k}.example\t{back}\t30", "sleep\t2", "lock", "wait\tlocked\t5"], code, wait=False)
        check(ask("end", letter).startswith("Unlocked"), f"{tag}: unlock {k} shown by the released version")
        ask("login", letter, f"rel-{tag}{k}.example", "you", back)
        check(ask("has", letter, word, 30).startswith("yes"), f"{tag}: the app's login arrives, {k}")
        done(p, code)
        ask("lock", letter)


# ---- device out: the Blood app is the released vault's second device
ask("addkey", "A", NAME, "add.txt")
picture("add")
p = blood("b2", ["wait\tlocked\t8", "press\tScan", "drop\tadd.png", "wait\temergencyformtrue,unlocked,failed\t60", "state", "press\tSaved on my other device", "wait\tunlocked\t10", f"waitentries\t{entries(A)}\t30", "state"] + compares(A) + ["sleep\t2", "lock", "wait\tlocked\t5"], "added", wait=False)
print("     ", ask("end", "A"))
text = done(p, "added")
check(text.count("as typed") == len(compares(A)), f"device out: {text.count('as typed')} of {len(compares(A))} logins as typed")
together("b2", "A", entries(A), "out")

def idle(folder, letter, name, secs=45):
    """One more unlock, left open for a while: the files come after the logins."""
    ask("host", letter, NAME, f"{name}.txt")
    picture(name)
    p = blood(folder, ["wait\tlocked\t8", "press\tScan", f"drop\t{name}.png", "wait\tunlocked\t60", f"sleep\t{secs}", "lock", "wait\tlocked\t5", "sleep\t1"], name, wait=False)
    ok = ask("end", letter).startswith("Unlocked")
    check(ok, f"{name}: unlocked")
    return p


def there():
    names = {p.name for p in (at / "b2/blobs").glob("*") if re.fullmatch("[0-9a-f]{64}", p.name)}
    first = {p.name for p in (at / "b1/blobs").glob("*") if re.fullmatch("[0-9a-f]{64}", p.name)}
    return len(first & names)


# Both open: they come over the link of the unlock ("Blobs over the link").
p = idle("b2", "A", "filesout", 25)
t0 = time.time()
while time.time() < t0 + 20 and there() < 11:
    time.sleep(0.2)
print(f"      files on the added device with both open, {time.time() - t0:.1f} s after the unlock: {there()}")
done(p, "filesout")
ask("lock", "A")
names = {p.name for p in (at / "b2/blobs").glob("*") if re.fullmatch("[0-9a-f]{64}", p.name)}
first = {p.name for p in (at / "b1/blobs").glob("*") if re.fullmatch("[0-9a-f]{64}", p.name)}
check(len(first) > 0 and first <= names and all((at / "b1/blobs" / n).read_bytes() == (at / "b2/blobs" / n).read_bytes() for n in first),
      f"device out: {len(first & names)} of the backup's {len(first)} files are on the added device, the same bytes")

# ---- device back: a released device is the Blood app's vault's second device
p = blood("b1", opened() + ["nav\tsettings", "sleep\t1", f"press\t{NAME}", "sleep\t1", "press\tAdd device", "press\tDevice. ", "wait\tshowqr\t20", "savekey\tpair.png", "wait\temergencyformtrue,failed\t90", "state", "press\tSaved on my other device", "wait\tunlocked\t10", "sleep\t2", "lock", "wait\tlocked\t5"], "adds", wait=False)
ask("scan", "C", "pair.png")
print("     ", ask("end", "C"))
done(p, "adds")
together("b1", "C", 0, "back")
p = idle("b1", "C", "last", 30)
if True:
    check(ask("whole", "C", 20).startswith("whole"), "device back: the vault's files arrive")
    ask("shown", "C", "c.tsv")
    same(A, tsv("c.tsv"), "device back", ["Blood-1!word", "App-back0!word", "App-back1!word", "Rel-back0!word", "Rel-back1!word"])
done(p, "last")
print(f"{good} good, {wrong} wrong")
v.stdin.close()
v.wait(20)
sys.exit(wrong > 0)
