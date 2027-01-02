"""share.py <vulti-ui with got.patch> <work folder> <version> <new folder> [case ...]: a share with another person, by scanning its code, between the Blood app and a
released version, both ways. Runs as move.py does; the way is tailcat with a relay of this machine. The owner's vault is on two devices each time.
  out   two of our devices have the vault; a released device with no vault scans the share code of the first
  in    two released devices have it; the app with no vault scans
Each way: the owner is asked and says yes; the other person has exactly what is shared; a login they save comes to the owner; a password that the owner changes goes to
them; removed, they are refused and have nothing left. The codes after the first ask nobody. These two are what runs with no case given. By name, our app the owner's:
  same                             both have saved a login of one site and username, theirs first
  "held update|keep both|discard"  the owner's own login was first: theirs waits to be looked at; the owner's second device is a released one
  "pair update|keep both|discard"  the same with two devices of ours, settled on the one that did not take it
  "own update|keep both|discard"   no other person: a save of the owner's own locked device waits, and nothing else is left to tell the other device of
  late                             three devices of ours: one takes theirs before the owner's own login has come to it"""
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
    a = start(2, "in-4", ["wait\tlocked\t8", "press\tScan", "drop\tt4.png", "expect\tScan the code once more.\t60", "wait\tlocked\t5", "expect\tReleased A's device says that nothing is shared any more. It is asked again.\t5", "expectnot\tSite, App or File"])
    ends(a, "removed: our app says so, sets it aside and finds nothing of it")


TWIN, THEIR_WORD, OWN_WORD = "twin.example", "Theirs-1!word", "Mine-2!word"


REVIEW = "1 saved logins to review"


def after(choice):
    """What the owner's list says once the save is settled."""
    has = lambda w: f"waitentry\t{TWIN}\t{w}\t5"
    return [f"expectnot\t{REVIEW}"] + {"Update": [has(THEIR_WORD), f"expect\t{TWIN}, ada\t2", f"expectnot\t{TWIN}, ada, Shared", f"expectnot\t{TWIN}, 2 accounts"],
                                       "Keep both": [has(THEIR_WORD), has(OWN_WORD), f"expect\t{TWIN}, ada\t2"],
                                       "Discard": [has(OWN_WORD), f"expect\t{TWIN}, ada\t2", f"expectnot\t{TWIN}, ada, Shared", f"expectnot\t{TWIN}, 2 accounts"]}[choice]


def made(i, x):
    """A vault on two of our devices, i and i + 1."""
    a = start(i, f"{x}-a0", ["wait\tlocked\t8", "press\tAdd vault", "press\tThis computer, a phone", "press\tContinue", f"type\tVault name\t{OURS}", f"type\tVault name again\t{OURS}", "press\tCreate vault", "wait\tshowqr\t10",
              f"savekey\t{x}.png", "wait\temergencyformtrue,unlocked,finished\t90", "press\tSaved on my other device", "wait\tunlocked\t10", "sleep\t2"] + LOCK)
    b = start(i + 1, f"{x}-b0", joins(f"{x}.png"))
    ends(a, "a vault on two of our devices, the first")
    ends(b, "the second")


def joins(png):
    return ["wait\tlocked\t8", "press\tScan", f"waitfile\t{png}\t60", f"drop\t{png}", "wait\temergencyformtrue,unlocked,finished\t90", "press\tSaved on my other device", "wait\tunlocked\t10", "sleep\t2"] + LOCK


def coded(x, n, row, ask_=False):
    return ["nav\tsettings", f"press\tSharing, {row}", "press\tShow share code", "sleep\t3", f"savekey\t{x}c{n}.png"] + (["wait\tshareask\t60", "press\tShare"] if ask_ else []) + ["expect\tShared with Released M\t60", "press\tDone", "sleep\t3", "nav\tback"]


def comes(x, n):
    shown(f"{x}c{n}.png")
    ask("sharescan", "M", f"{x}c{n}.png")
    return check(ask("end", "M").startswith("SharedBy"), "the other person is together with the owner")


def pair(choice):
    """Both of the owner's devices are ours. Theirs waits on both; the one that did not take it settles it, and it is settled on both, also after both were opened again."""
    print(f"== our vault on two of our devices; theirs waits to be looked at; {choice}, on the other one")
    made(12, "p")
    a = start(12, "p-a1", HOST(OURS, "po1.png") + add("cedar.example", "ada", "Cedar-1!word") + ["openentry\tcedar.example", "press\tShared", "sleep\t1", "nav\tback"] + coded("p", 1, "Off", True) + LOCK)
    b = start(13, "p-b1", JOIN("po1.png") + ["waitentry\tcedar.example\tCedar-1!word\t60", "sleep\t5"] + LOCK)
    comes("p", 1)
    ends(a, "the first device shares")
    ends(b, "the second")
    ask("savelocked", "M", TWIN, "ada", THEIR_WORD)
    waits = [f"expect\t{REVIEW}\t60", f"waitentry\t{TWIN}\t{OWN_WORD}\t2", f"expect\t{TWIN}, ada\t2", f"expectnot\t{TWIN}, ada, Shared", f"expectnot\t{TWIN}, 2 accounts"]
    a = start(12, "p-a2", HOST(OURS, "po2.png") + add(TWIN, "ada", OWN_WORD) + coded("p", 2, "1 people · 1 shared") + waits + ["sleep\t10"] + LOCK)
    b = start(13, "p-b2", JOIN("po2.png") + [f"expect\t{REVIEW}\t90"] + waits + LOCK)
    comes("p", 2)
    ends(a, "theirs waits on the device that took it; the own login is as it was")
    ends(b, "and on the other")
    a = start(12, "p-a3", HOST(OURS, "po3.png") + waits + ["sleep\t25"] + after(choice) + LOCK)
    b = start(13, "p-b3", JOIN("po3.png") + waits + ["sleep\t5", f"press\t{REVIEW}", "tree", f"press\t{choice}", "sleep\t3", "nav\tback"] + after(choice) + ["sleep\t10"] + LOCK)
    ends(b, f"the other one: {choice}")
    ends(a, "the first has it too")
    a = start(12, "p-a4", HOST(OURS, "po4.png") + coded("p", 3, "1 people · 1 shared") + ["sleep\t5"] + after(choice) + LOCK)
    b = start(13, "p-b4", JOIN("po4.png") + ["sleep\t25"] + after(choice) + LOCK)
    comes("p", 3)
    ends(a, "opened again, and together with the other person once more")
    ends(b, "the other one")
    ask("given", "M", "pm.tsv")
    check(not any(OWN_WORD in l for l in logins("pm.tsv")), "the other person has not been given the own login")


def own(choice, rounds=2):
    """No other person: the owner's second device saves a password for a login that is there while it is locked. It waits on both; settled on one, it is settled on the other."""
    print(f"== our vault on two of our devices; a save of the locked one waits to be looked at; {choice}")
    made(17, "w")
    a = start(17, "w-a1", HOST(OURS, "wo1.png") + add(TWIN, "ada", OWN_WORD) + ["sleep\t8"] + LOCK)
    b = start(18, "w-b1", JOIN("wo1.png") + [f"waitentry\t{TWIN}\t{OWN_WORD}\t60"] + LOCK)
    ends(a, "the login")
    ends(b, "is on both")
    b = start(18, "w-b2", ["wait\tlocked\t8", "press\tAdd", "press\tLogin", f"type\tSite\t{TWIN}", "type\tUsername\tada", f"type\tPassword\t{THEIR_WORD}", "press\tSave", "sleep\t3", "tree"])
    ends(b, "the second saves another password while it is locked")
    waits = [f"expect\t{REVIEW}\t60", f"waitentry\t{TWIN}\t{OWN_WORD}\t2"]
    for k in range(rounds):
        # Until nothing but the choice is left to tell the other device of.
        a = start(17, f"w-aq{k}", HOST(OURS, f"wq{k}.png") + waits + ["sleep\t30"] + LOCK)
        b = start(18, f"w-bq{k}", JOIN(f"wq{k}.png") + waits + ["sleep\t27"] + LOCK)
        ends(a, "both open, it waits on the first")
        ends(b, "and on the second")
    a = start(17, "w-a3", HOST(OURS, "wo3.png") + waits + ["sleep\t25"] + after(choice) + LOCK)
    b = start(18, "w-b3", JOIN("wo3.png") + waits + ["sleep\t5", f"press\t{REVIEW}", "tree", f"press\t{choice}", "sleep\t3", "nav\tback"] + after(choice) + ["sleep\t10"] + LOCK)
    ends(b, f"the second: {choice}")
    ends(a, "the first has it too")


def late():
    """Three of our devices. The first saves the own login where only the third hears of it; the second, which does not know it, takes theirs. Then the first two meet."""
    print("== our vault on three of our devices; one takes theirs before the own login has come to it")
    made(14, "l")
    a = start(14, "l-a1", HOST(OURS, "lo1.png") + ["nav\tsettings", "sleep\t1", f"press\t{OURS}", "sleep\t1", "press\tAdd device", "press\tDevice. ", "wait\tshowqr\t20", "savekey\tl3.png", "expect\tNow scan with the new device\t90", "savekey\tl3n.png", "wait\tunlocked,failed\t120", "sleep\t3"] + LOCK)
    b = start(15, "l-b1", JOIN("lo1.png") + ["wait\tscanning\t60", "waitfile\tl3.png\t60", "drop\tl3.png", "wait\tworking\t10", "wait\tunlocked,failed\t150", "sleep\t3"] + LOCK)
    c = start(16, "l-c1", ["wait\tlocked\t8", "press\tScan", "waitfile\tl3n.png\t150", "drop\tl3n.png", "wait\tunlocked,failed\t120", "sleep\t3"] + LOCK)
    for p, w in ((a, "the first adds a device"), (b, "the second"), (c, "the third")):
        ends(p, w)
    a = start(14, "l-a2", HOST(OURS, "lo2.png") + add("cedar.example", "ada", "Cedar-1!word") + ["openentry\tcedar.example", "press\tShared", "sleep\t1", "nav\tback"] + coded("l", 1, "Off", True) + LOCK)
    b = start(15, "l-b2", JOIN("lo2.png") + ["waitentry\tcedar.example\tCedar-1!word\t60", "sleep\t8"] + LOCK)
    comes("l", 1)
    ends(a, "the first shares")
    ends(b, "the second knows it")
    ask("savelocked", "M", TWIN, "ada", THEIR_WORD)
    a = start(14, "l-a3", HOST(OURS, "lo3.png") + ["sleep\t10"] + add(TWIN, "ada", OWN_WORD) + ["sleep\t3"] + LOCK)
    c = start(16, "l-c3", JOIN("lo3.png") + ["sleep\t2"] + LOCK)
    ends(c, "the third opens the first, and is gone before the own login")
    ends(a, "the first: the own login")
    b = start(15, "l-b4", HOST(OURS, "lo4.png") + ["expectnot\t" + TWIN + ", ada"] + coded("l", 2, "1 people · 1 shared") + [f"waitentry\t{TWIN}\t{THEIR_WORD}\t5", f"expect\t{TWIN}, ada, Shared\t2", f"expectnot\t{REVIEW}", "sleep\t2"] + LOCK)
    c = start(16, "l-c4", JOIN("lo4.png") + ["sleep\t2"] + LOCK)
    comes("l", 2)
    ends(b, "the second, which knows no own one, takes theirs, shared")
    ends(c, "the third")
    both_ = [f"waitentry\t{TWIN}\t{OWN_WORD}\t60", f"waitentry\t{TWIN}\t{THEIR_WORD}\t60", "sleep\t3", f"expect\t{TWIN}, ada, Shared\t2", "tree"]
    a = start(14, "l-a5", HOST(OURS, "lo5.png") + both_ + coded("l", 3, "1 people · 2 shared") + LOCK)
    b = start(15, "l-b5", JOIN("lo5.png") + both_ + ["sleep\t20"] + LOCK)
    comes("l", 3)
    ends(a, "the two meet: the first has both logins")
    ends(b, "and the second")
    ask("given", "M", "lm.tsv")
    g = logins("lm.tsv")
    check(any(THEIR_WORD in l for l in g) and not any(OWN_WORD in l for l in g), "the other person keeps theirs and has not been given the own one")


def same():
    """The owner and the other person each save a login of one site and username, theirs first: it comes with a scanned code, is taken in and shared; then the owner
    saves an own one. The owner has both, and the own one is not shared."""
    print("== our vault; both save a login of one site and username")
    made(3, "t")
    a = start(3, "t-a1", HOST(OURS, "to1.png") + add("cedar.example", "ada", "Cedar-1!word") + ["openentry\tcedar.example", "press\tShared", "sleep\t1", "nav\tback"] + coded("t", 1, "Off", True) + LOCK)
    b = start(4, "t-b1", JOIN("to1.png") + ["sleep\t5"] + LOCK)
    comes("t", 1)
    ends(a, "the owner's app")
    ends(b, "our second device")
    ask("savelocked", "M", TWIN, "ada", THEIR_WORD)
    a = start(3, "t-a2", HOST(OURS, "to2.png") + coded("t", 2, "1 people · 1 shared") + [f"waitentry\t{TWIN}\t{THEIR_WORD}\t5", f"expect\t{TWIN}, ada, Shared\t2"] + add(TWIN, "ada", OWN_WORD) + coded("t", 3, "1 people · 2 shared")
              + [f"waitentry\t{TWIN}\t{OWN_WORD}\t2", f"waitentry\t{TWIN}\t{THEIR_WORD}\t2", f"expect\t{TWIN}, ada, Shared\t2"])
    b = start(4, "t-b2", JOIN("to2.png") + ["sleep\t5"] + LOCK)
    comes("t", 2)
    comes("t", 3)
    ask("given", "M", "t.tsv")
    g = logins("t.tsv")
    check(any(THEIR_WORD in l for l in g) and not any(OWN_WORD in l for l in g), "the other person has theirs, and is not given the owner's own")
    ends(a, "the owner's app has both")
    ends(b, "our second device")


def held(choice):
    """The owner's second device is a released one. The own login first, then theirs: it waits to be looked at on both devices, once, also after the released device
    wrote the vault and both were opened again; the owner's own stays as it is, not shared, until the owner says Update. With "Keep both": both are there, and the own one is not shared by that."""
    print(f"== our vault with a released second device; theirs waits to be looked at; {choice}")
    review = "1 saved logins to review"
    a = start(10, "h-0", ["wait\tlocked\t8", "press\tAdd vault", "press\tThis computer, a phone", "press\tContinue", f"type\tVault name\t{OURS}", f"type\tVault name again\t{OURS}", "press\tCreate vault", "wait\tshowqr\t10",
              "savekey\th0.png", "wait\temergencyformtrue,unlocked,finished\t90", "press\tSaved on my other device", "wait\tunlocked\t10", "sleep\t2"] + LOCK)
    shown("h0.png")
    ask("scan", "B", "h0.png")
    print("     ", ask("end", "B"))
    ends(a, "a vault on our device and a released one")
    ask("lock", "B")

    def opened(name, n, lines):
        a = start(10, name, HOST(OURS, f"ho{n}.png") + lines)
        shown(f"ho{n}.png")
        ask("scan", "B", f"ho{n}.png")
        check(ask("end", "B").startswith("Unlocked"), "both of the owner's devices are open")
        return a
    code = lambda n, row: ["nav\tsettings", f"press\tSharing, {row}", "press\tShow share code", "sleep\t3", f"savekey\thc{n}.png"]
    done = ["expect\tShared with Released M\t60", "press\tDone", "sleep\t3", "nav\tback"]
    a = opened("h-1", 1, add("cedar.example", "ada", "Cedar-1!word") + ["openentry\tcedar.example", "press\tShared", "sleep\t1", "nav\tback"] + code(1, "Off") + ["wait\tshareask\t60", "press\tShare"] + done + LOCK)
    shown("hc1.png")
    ask("sharescan", "M", "hc1.png")
    check(ask("end", "M").startswith("SharedBy"), "the other person has the share")
    ends(a, "our device")
    ask("lock", "B")
    ask("savelocked", "M", TWIN, "ada", THEIR_WORD)
    a = opened("h-2", 2, add(TWIN, "ada", OWN_WORD) + code(2, "1 people · 1 shared") + done + ["sleep\t3", f"expect\t{review}\t5", f"expect\t{TWIN}, ada\t2", f"expectnot\t{TWIN}, ada, Shared", f"waitentry\t{TWIN}\t{OWN_WORD}\t2", f"waitentry\tthird.example\tThird-3!word\t40", "sleep\t3", f"expect\t{review}\t5"] + LOCK)
    shown("hc2.png")
    ask("sharescan", "M", "hc2.png")
    check(ask("end", "M").startswith("SharedBy"), "together again")
    time.sleep(6)

    def there(what):
        # Right after an unlock it has not read its vault yet.
        got = next((g for g in (time.sleep(0.4 * (k > 0)) or ask("ofsite", "B", TWIN) for k in range(8)) if g), "")
        check(got.count("|ada|") + got.count("; ada|") == 1 and f"ada|{OWN_WORD}|false" in got and got.count(f"to review: ada|{THEIR_WORD}") == 1, f"the released device, {what}: the own login as it is, not shared, and theirs to look at, once")
    there("by sync")
    ask("login", "B", "third.example", "you", "Third-3!word")
    there("after it wrote the vault")
    ends(a, "our device: the same, before and after the released one wrote")
    ask("lock", "B")
    ask("given", "M", "hm.tsv")
    check(not any(OWN_WORD in l for l in logins("hm.tsv")), "the other person has not been given the own login")
    a = opened("h-3", 3, ["sleep\t3", f"expect\t{review}\t5", f"press\t{review}", "expect\tFrom Released M\t3", f"press\t{choice}", "sleep\t3", "nav\tback"] + after(choice) + ["sleep\t12", "tree"] + (code(3, "1 people · 1 shared") + done + ["sleep\t3"] + after(choice) if choice == "Discard" else []))
    there("opened again")
    if choice == "Discard":
        shown("hc3.png")
        ask("sharescan", "M", "hc3.png")
        check(ask("end", "M").startswith("SharedBy"), "after Discard they come together once more")
    time.sleep(14)
    got = ask("ofsite", "B", TWIN)
    if choice == "Update":
        check(f"ada|{THEIR_WORD}|false" in got and OWN_WORD not in got and "review" not in got, "Update on ours: the released device has the new password, still not shared, and nothing waits")
    elif choice == "Discard":
        check(f"ada|{OWN_WORD}|false" in got and THEIR_WORD not in got and "review" not in got, "Discard on ours: the released device has the own login alone, and nothing waits")
    else:
        check(f"ada|{OWN_WORD}|false" in got and f"ada|{THEIR_WORD}|" in got and "review" not in got, "Keep both on ours: the released device has both, the own one not shared, and nothing waits")
    t = ends(a, f"our device: {choice}")
    if wrong:
        print(t[-5000:])


CASES = {"out": out, "in": in_, "same": same, "late": late} | {f"{k} {c.lower()}": lambda f=f, c=c: f(c) for k, f in (("held", held), ("pair", pair), ("own", own)) for c in ("Update", "Keep both", "Discard")}
for c in sys.argv[5:] or ["out", "in"]:
    CASES[c]()
print(f"{good} good, {wrong} wrong")
v.stdin.close()
v.wait(20)
sys.exit(wrong > 0)
