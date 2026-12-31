"""share.py <vulti-ui with got.patch> <work folder> <version> <new folder>: a share with another person, by scanning its code, between the Blood app and a released version, both ways.
Runs as move.py does; the way is tailcat with a relay of this machine. The owner's vault is on two devices each time.
  out   two of our devices have the vault; a released device with no vault scans the share code of the first
  in    two released devices have it; the app with no vault scans
Each way: the owner is asked and says yes; the other person has exactly what is shared; a login they save comes to the owner; a password that the owner changes goes to
them; removed, they are refused and have nothing left. The codes after the first ask nobody."""
import atexit, base64, json, os, pathlib, subprocess, sys, time
import segno

here = pathlib.Path(__file__).resolve().parent
app, work, version, at = pathlib.Path(sys.argv[1]).resolve(), pathlib.Path(sys.argv[2]).resolve(), sys.argv[3], pathlib.Path(sys.argv[4]).resolve()
real = json.load(open("real.json"))
at.mkdir(parents=True)
(at / "region.json").write_text(json.dumps({"RegionID": 900, "RegionCode": "test", "RegionName": "Test", "Nodes": [
    {"Name": "900a", "RegionID": 900, "HostName": "127.0.0.1", "IPv4": "127.0.0.1", "IPv6": "none", "STUNPort": -1, "DERPPort": real["derp_tls_port"]}]}))
OURS, THEIRS = "shared by ours", "shared by theirs"
good = wrong = 0
started = []
atexit.register(lambda: [p.kill() for p in started if p.poll() is None])


def check(ok, what):
    global good, wrong
    good, wrong = good + bool(ok), wrong + (not ok)
    print(("ok   " if ok else "WRONG"), what, flush=True)
    return ok


v = subprocess.Popen([here / "run.sh", work, "serve", version, at], env=dict(os.environ, JNA_PATH=os.environ["GO_LIB"], HEAP="1200m"), stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=open(at / "released.err", "w"), text=True)
started.append(v)


def ask(*a):
    v.stdin.write("\t".join(map(str, a)) + "\n")
    v.stdin.flush()
    for l in v.stdout:
        if l.startswith("= "):
            print("     released:", *a, "->", l[2:].strip()[:200], flush=True)
            return l[2:].strip()
    raise SystemExit("WRONG the released version ended")


def picture(name):
    segno.make((at / f"{name}.txt").read_text(), error="m").save(str(at / f"{name}.part.png"), scale=8, border=4)
    (at / f"{name}.part.png").rename(at / f"{name}.png")


def logins(name):
    return [base64.b64decode(l).decode() for l in (at / name).read_text().split("\n") if l]


def start(i, name, lines):
    """One of our devices, with a port and a kind of its own: they do not find each other on this machine's network."""
    (at / f"{name}.script").write_text("\n".join(lines + ["end"]) + "\n")
    (at / f"d{i}").mkdir(exist_ok=True)
    env = dict(os.environ, VULTI_NET="lt", VULTI_KIND=f"_vulti{i}._tcp", VULTI_PORT=str(47823 + i), VULTI_AREA=str(at / "region.json"), VULTI_ROOTS=os.environ["SSL_CERT_FILE"], VULTI_XFER=str(at), VULTI_NAME=f"Blood {i}")
    p = subprocess.Popen([app, "walk", at / f"d{i}", at / f"{name}.script"], env=env, stdout=open(at / f"{name}.log", "wb"), stderr=subprocess.STDOUT)
    p.name = name
    started.append(p)
    return p


def ends(p, what, secs=240):
    try:
        p.wait(secs)
    except subprocess.TimeoutExpired:
        p.kill()
    text = (at / f"{p.name}.log").read_text(errors="replace").splitlines()
    bad = [l[:200] for l in text if l.startswith("FAIL")]
    check(not bad and "ok   end" in "\n".join(text), f"{what}: {sum(l.startswith('ok ') for l in text)} steps {bad[:3]}")
    return "\n".join(text)


def shown(name, secs=120):
    end = time.time() + secs
    while not (at / name).exists():
        if time.time() > end:
            raise SystemExit(f"WRONG no {name}")
        time.sleep(0.05)
    time.sleep(0.3)


def add(host, user, word):
    return ["nav\tadd", f"type\t#0\t{host}", f"type\t#1\t{user}", f"type\t#2\t{word}", "press\tSave", "sleep\t1"]


HOST = lambda n, png: ["wait\tlocked\t8", "press\tUnlock", "wait\tnamefalse\t3", f"type\tVault name\t{n}", "press\tUnlock", "wait\thosting\t10", f"savekey\t{png}", "wait\tunlocked\t120", "sleep\t2"]
JOIN = lambda png: ["wait\tlocked\t8", "press\tScan", f"waitfile\t{png}\t60", f"drop\t{png}", "wait\tunlocked\t120", "sleep\t2"]
LOCK = ["press\tLock", "wait\tlocked\t5"]


def out():
    print("== our vault, a released device is the other person's")
    a = start(0, "out-made-a", ["wait\tlocked\t8", "press\tAdd vault", "press\tThis computer, a phone", "press\tContinue", f"type\tVault name\t{OURS}", f"type\tVault name again\t{OURS}", "press\tCreate vault", "wait\tshowqr\t10",
              "savekey\tset.png", "wait\temergencyformtrue,unlocked,finished\t90", "press\tSaved on my other device", "wait\tunlocked\t10", "sleep\t2"] + LOCK)
    time.sleep(1)
    b = start(1, "out-made-b", ["wait\tlocked\t8", "press\tScan", "waitfile\tset.png\t60", "drop\tset.png", "wait\temergencyformtrue,unlocked,finished\t90", "press\tSaved on my other device", "wait\tunlocked\t10", "sleep\t2"] + LOCK)
    ends(a, "a vault on two of our devices, the first")
    ends(b, "the second")
    # The page says how many people and logins there are.
    code = lambda n, row: ["nav\tsettings", f"press\tSharing, {row}", "press\tShow share code", "sleep\t3", f"savekey\ts{n}.png"]
    a = start(0, "out-a", HOST(OURS, "o.png") + add("cedar.example", "ada", "Cedar-1!word") + add("birch.example", "bob", "Birch-2!word") + add("secret.example", "ada", "Secret-3!word")
              + [l for h in ("cedar.example", "birch.example") for l in (f"openentry\t{h}", "press\tShared", "sleep\t1", "nav\tback")]
              + code(1, "Off") + ["wait\tshareask\t60", "expect\tShare with Released R?\t2", "press\tShare", f"expect\tShared with Released R\t40", "press\tDone", "sleep\t1"]
              + code(2, "1 people · 2 shared") + ["expect\tShared with Released R\t60", "press\tDone", "sleep\t1", "waitentry\tguest.example\tGuest-4!word\t30"]
              + ["openentry\tcedar.example", "press\tEdit", "type\t#2\tCedar-5!newer", "press\tSave", "sleep\t2", "nav\tback", "nav\tsettings", "tree", "nav\tback"]
              + code(3, "1 people · 3 shared") + ["expect\tShared with Released R\t60", "press\tDone", "sleep\t1", "nav\tsettings", "press\tSharing, 1 people · 3 shared", "press\tReleased R, Device · Up to date · Last connected 1 second ago", "press\tRemove", "press\tRemove", "sleep\t1", "tree"]
              + ["press\tShow share code", "sleep\t3", "savekey\ts4.png", "sleep\t15", "tree"])
    b = start(1, "out-b", JOIN("o.png") + ["sleep\t5"] + LOCK)
    shown("s1.png")
    ask("sharescan", "R", "s1.png")
    said = ask("end", "R")
    check(said.startswith("SharedBy"), f"the released device has the share ({said})")
    check(ask("ismember", "R") == "true", "and says so")
    ask("given", "R", "g1.tsv")
    g = logins("g1.tsv")
    check(len(g) == 2 and any("cedar.example" in x and "Cedar-1!word" in x for x in g) and any("birch.example" in x and "Birch-2!word" in x for x in g) and not any("secret" in x for x in g), f"exactly the two that are shared: {len(g)}")
    ask("savelocked", "R", "guest.example", "guest", "Guest-4!word")
    shown("s2.png")
    ask("sharescan", "R", "s2.png")
    check(ask("end", "R").startswith("SharedBy"), "a second code, nobody is asked")
    shown("s3.png")
    ask("sharescan", "R", "s3.png")
    check(ask("end", "R").startswith("SharedBy"), "a third")
    ask("given", "R", "g3.tsv")
    g = logins("g3.tsv")
    check(any("cedar.example" in x and "Cedar-5!newer" in x for x in g) and not any("Cedar-1!word" in x and "Cedar-5!newer" not in x for x in g), f"the changed password is there: {len(g)} logins")
    shown("s4.png")
    ask("sharescan", "R", "s4.png")
    said = ask("end", "R")
    ask("given", "R", "g4.tsv")
    check(said.split()[0] in ("NoLongerShared", "NotShared") and logins("g4.tsv") == [] and ask("ismember", "R") == "false", f"removed: the released device is told so and has nothing left ({said})")
    ends(b, "our second device")
    print(ends(a, "the owner's app") if wrong else (ends(a, "the owner's app"), "")[1])


def look(rows):
    """The app, with no vault of its own: Get finds each of these, with its password."""
    return ["wait\tlocked\t8"] + [l for _, host, user, word, *_ in rows for l in (f"type\t#0\t{host}", "press\tGet", "expect\tCopy password\t5", f"gotpassword\t{user}\t{word}", "press\tClear")]


def in_():
    print("== a released vault, our app is the other person's")
    ask("solo", "A", THEIRS, 5)
    ask("addkey", "A", THEIRS, "a.txt")
    picture("a")
    ask("scan", "C", "a.png")
    check(ask("end", "A").startswith("Added") and ask("end", "C").startswith("Added"), "a vault on two released devices")
    ask("lock", "C")
    ask("host", "A", THEIRS, "u.txt")
    picture("u")
    ask("scan", "C", "u.png")
    check(ask("end", "A").startswith("Unlocked") and ask("end", "C").startswith("Unlocked"), "both open")
    for h, w in (("elm.example", "Elm-1!word"), ("maple.example", "Maple-2!word")):
        ask("login", "A", h, "ada", w)
    ask("sharelogins", "A")
    ask("shares", "A", "w1.tsv")
    all_ = [json.loads(x) for x in logins("w1.tsv")]
    # Get answers with one login where a site has one; a text with a line's end or a tab has no place in a walk's script.
    plain = [r for r in all_ if [x[1] for x in all_].count(r[1]) == 1 and r[2] and r[3] and not any(c in "".join(r[1:4]) for c in "\n\r\t")]
    scan = lambda n, says="Updated": ["wait\tlocked\t8", "press\tScan", f"drop\tt{n}.png", f"expect\t{says}\t60", "press\tDone", "wait\tlocked\t5", "sleep\t1"]
    ask("share", "A", "t1.txt")
    picture("t1")
    a = start(2, "in-1", scan(1, "Shared by Released A") + look(plain) + ["press\tAdd", "press\tLogin", "type\tSite\tours.example", "type\tUsername\tguest", "type\tPassword\tOurs-3!word", "press\tSave", "sleep\t2"])
    check(ask("answer", "A", "yes").startswith("asked: Blood 2"), "the owner is asked, by our device's name")
    said = ask("end", "A")
    check(said.startswith("SharedWith"), f"the released owner says so ({said})")
    ends(a, f"our app has the share: {len(plain)} of {len(all_)} logins looked up by Get, each with its password; it saves one")
    ask("share", "A", "t2.txt")
    picture("t2")
    a = start(2, "in-2", scan(2))
    check(ask("end", "A").startswith("SharedWith"), "a second code, nobody is asked")
    ends(a, "our app, the second code")
    check(ask("has", "A", "Ours-3!word", 20).startswith("yes"), "the login saved in our app is in the released vault")
    elm = next(r for r in all_ if r[1] == "elm.example")
    ask("repassword", "A", elm[0], "Elm-4!newer")
    ask("share", "A", "t3.txt")
    picture("t3")
    a = start(2, "in-3", scan(3) + look([[0, "elm.example", "ada", "Elm-4!newer"], [0, "maple.example", "ada", "Maple-2!word"], [0, "ours.example", "guest", "Ours-3!word"]]))
    check(ask("end", "A").startswith("SharedWith"), "a third")
    ends(a, "our app has the changed password")
    ask("removemembers", "A")
    ask("share", "A", "t4.txt")
    picture("t4")
    a = start(2, "in-4", ["wait\tlocked\t8", "press\tScan", "drop\tt4.png", "expect\tNo longer shared\t60", "wait\tlocked\t5", "expectnot\tSite, App or File"])
    ends(a, "removed: our app says so and has nothing left of it")


for f in {"out": [out], "in": [in_]}.get("".join(sys.argv[5:]), [out, in_]):
    f()
print(f"{good} good, {wrong} wrong")
v.stdin.close()
v.wait(20)
sys.exit(wrong > 0)
