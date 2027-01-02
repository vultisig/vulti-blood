"""codeless.py <vulti-ui> <work folder> <version> <new folder>: a vault with the picture as its only key (decision 81), made in the Blood app, beside a released version.
Runs as move.py does. The backup on a released device with no vault: with the picture twice, and with the picture and a code that is another vault's; nothing may be
left there. In a released device's own vault. On the app again, with the picture alone. Then a released device added to that vault: a login each way, the backup from
before put into the open vault there, and that device's own backup in the app's."""
import atexit, json, os, pathlib, shutil, subprocess, sys, time

here = pathlib.Path(__file__).resolve().parent
src = (here / "move.py").read_text()
app, work, version, at = pathlib.Path(sys.argv[1]).resolve(), pathlib.Path(sys.argv[2]).resolve(), sys.argv[3], pathlib.Path(sys.argv[4])
exec(compile(src[src.index("import base64"):src.index("here = ")] + src[src.index("real = json"):src.index("# ---- the released vault")], "move.py", "exec"))
atexit.register(lambda: v.poll() is None and v.kill())
if not alone(app):
    raise SystemExit("this build's vaults have a code")
FIRST = [("one.example", "Codeless-1!word"), ("two.example", "Codeless-2!word")]
OPEN = ["wait\tlocked\t8", "press\tUnlock", "wait\tkeyopen\t3", "drop\tnewpicture.png", "wait\temergencyopen\t30", f"type\tVault name\t{NAME}", "press\tOpen", "wait\tunlocked\t20"]
SAVE = ["nav\tsettings", "sleep\t1", "press\tBackup and export", "press\tSave encrypted backup…", "sleep\t2"]
LOCK = ["sleep\t1", "lock", "wait\tlocked\t5"]


def newest(folder):
    return max((at / folder / "saved").glob("*.vultibackup"), key=lambda p: p.stat().st_mtime)


def seen(logins):
    return [f"waitentries\t{len(logins)}\t30"] + ["\t".join(["compare", h, "me" if h.split(".")[0] in ("one", "two", "app") else "you", w, ""]) for h, w in logins]


# ---- the vault, in the app
blood("b1", ["wait\tlocked\t8", "press\tAdd vault", "press\tThis computer and a picture key", "press\tContinue", f"type\tVault name\t{NAME}", f"type\tVault name again\t{NAME}", "press\tCreate vault"]
      + new_keys(app) + [l for f in FIRST for l in add(*f)] + ["waitentries\t2\t8"] + SAVE + LOCK, "made")
shutil.copy(newest("b1"), at / "b.vultibackup")

# ---- its backup on a released device
ask("solo", "X", "their own vault", 7)
said = ask("restoreWith", "N", "b.vultibackup", NAME, "newpicture.png", "newpicture.png")
check(said != "restored", f"no vault there, the picture for both keys: refused ({said})")
said = ask("restoreWith", "N", "b.vultibackup", NAME, "newpicture.png", f"code.txt.png:{PASS}") if (picture("code") or (at / "code.png").rename(at / "code.txt.png")) else ""
check(said != "restored", f"no vault there, the picture and another vault's code: refused ({said})")
check(ask("solo", "N", "a new vault", 8) == "made" and ask("shown", "N", "n.tsv") == "shown", "the refusals left nothing there: a new vault is made on that device")
ask("shown", "X", "x0.tsv")
said = ask("into", "X", "b.vultibackup")
ask("shown", "X", "x1.tsv")
check(said != "restored" and tsv("x0.tsv") == tsv("x1.tsv"), f"into another vault that is open: refused, and that one is as it was ({said})")

# ---- the same backup in the app, with the picture alone
for kind in ("any", "backup"):
    (at / "b2/open" / kind).mkdir(parents=True)
    shutil.copy(at / "b.vultibackup", at / "b2/open" / kind)
text = blood("b2", ["wait\tlocked\t8", "press\tScan", "drop\tnewpicture.png", "wait\temergencyopen\t30", f"type\tVault name\t{NAME}", "press\tOpen", "wait\trestoreoffer\t20", "press\tChoose backup", "sleep\t1", "state"]
             + new_keys(app, picture="itspicture.png", restored=True) + ["state"] + seen(FIRST) + LOCK, "restored in the app")
check(text.count("as typed") == len(FIRST), f"in the app, with the picture alone: {text.count('as typed')} of {len(FIRST)} logins as typed")

# ---- a released device added to the vault
p = blood("b1", OPEN + ["nav\tsettings", "sleep\t1", f"press\t{NAME}", "sleep\t1", "press\tAdd device", "press\tDevice. ", "wait\tshowqr\t20", "savekey\tpair.png", "wait\temergencyformtrue,emergencypicture,failed\t90", "state", "press\tSaved on my other device", "wait\tunlocked\t10"] + LOCK, "adds", wait=False)
ask("scan", "C", "pair.png")
check(ask("end", "C").startswith("Added"), "Add device: the released device joins")
done(p, "adds")
all_ = list(FIRST)
for k in range(2):
    ask("host", "C", NAME, f"both{k}.txt")
    picture(f"both{k}")
    mine, theirs = (f"app.{k}.example", f"App-{k}!word"), (f"rel{k}.example", f"Rel-{k}!word")
    p = blood("b1", ["wait\tlocked\t8", "press\tScan", f"drop\tboth{k}.png", "wait\tunlocked\t60"] + seen(all_) + add(*mine) + [f"waitentry\t{theirs[0]}\t{theirs[1]}\t30", "sleep\t2"] + (SAVE if k else []) + LOCK, f"both{k}", wait=False)
    check(ask("end", "C").startswith("Unlocked"), f"unlock {k}: both open")
    check(ask("has", "C", mine[1], 30).startswith("yes"), f"unlock {k}: the app's login arrives")
    ask("login", "C", theirs[0], "you", theirs[1])
    all_ += [mine, theirs]
    done(p, f"both{k}")
    if k:
        ask("shown", "C", "c0.tsv")
        check(ask("into", "C", "b.vultibackup") == "restored", "the backup from before, with no code, into the same vault, open on the released device")
        ask("shown", "C", "c1.tsv")
        a, b = tsv("c0.tsv"), tsv("c1.tsv")
        check(entries(a) == entries(b) == len(all_) and all(a[x] == b[x] for x in a if x.startswith("entries/")), f"  every login there as before: {entries(b)} of {len(all_)}")
        ask("backup", "C", "c.vultibackup")
    ask("lock", "C")
print(f"{good} good, {wrong} wrong")
v.stdin.close()
v.wait(20)
sys.exit(wrong > 0)
