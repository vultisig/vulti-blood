"""app.py <vulti-ui> <folders made by `run.sh folders`> <new folder> <work folder of setup.sh>: the Blood APP, as it is, over what a released version left on the disk.
For each version and layout: is the vault there, does it open with the released code, are its logins the same; the app adds a login; the released version opens
that. What is not this vault's stays as it was, byte for byte.
  flat     everything at the root, with `roster.count`, as the Blood app itself leaves it     root   the same without: as 26.6 leaves it
  homes    26.7 and later: homes/0                                                            two    a second vault in homes/1, and that one in front
  cut      the move into homes was cut short: the app must say so, and offer no new vault
With `apple` behind it, for a program that reads <folder>/own and <folder>/group as the Mac's does, and besides:
  one1     home 0 was deleted, homes/1 alone       late     a save that an old extension left at the root after the move
  aside    slots.aside beside the homes            unopened homes/1 has a vault that was joined and never opened; homes/0 is in front
  going    homes/1 is half removed                 new      homes/1 was begun and never saved
With `desk` behind it, over folders made by `run.sh desk`, which the released desktop app's own store wrote, for a program over app.released.Store: flat,
waiting (a save made while locked), homes, two, cut."""
import base64, json, pathlib, re, shutil, subprocess, sys
import segno

app, made, out, work = [pathlib.Path(a) for a in sys.argv[1:5]]
app, made, work, here = app.resolve(), made.resolve(), work.resolve(), pathlib.Path(__file__).resolve().parent
PASS = "copper lantern 42"
# The device's own, at the root whatever the home is.
OWN = {"had-vault", "main/device-name", "device-name", "test-key", "ssh-keys.json", "ssh-device", "help.json", "link", "held"}
out.mkdir(parents=True)
out = out.resolve()
good = wrong = 0
APPLE = "apple" in sys.argv[5:]
DESK = "desk" in sys.argv[5:]


def check(ok, what):
    global good, wrong
    if ok:
        good += 1
    else:
        wrong += 1
        print("WRONG", what)


def fields(line):
    """host, username, password, notes of a dump's login; None for an item or a file."""
    if "item=-" not in line or "file=-" not in line or "deleted=false" not in line:
        return None
    return [json.loads(re.search(rf'(?:,|\(){f}=("(?:[^"\\]|\\.)*")', line)[1]) for f in ("host", "username", "password", "notes")]


def walk(folder, lines, log):
    script = out / (log + ".script")
    script.write_text("\n".join(lines) + "\nend\n")
    r = subprocess.run([app, "walk", folder, script], capture_output=True, timeout=120)
    text = r.stdout.decode("utf-8", "replace")
    (out / (log + ".log")).write_text(text)
    return text


def apart(folder):
    """One folder's files as Apple has them: the slots, the files and the note that there is no vault in the app's own, all else in the group's."""
    for p in [q for q in folder.rglob("*") if q.is_file() and q.name not in OWN]:
        r = str(p.relative_to(folder))
        head = re.match(r"homes/[01]/", r)
        inner = r[head.end():] if head else r
        mine = re.match(r"(slots|blobs|no-vault|new|unopened|removing|slots\.aside)(/|$)", inner)
        to = folder / ("own" if mine or r in ("homes/removing",) else "group") / (head[0] if head else "") / re.sub(r"^main/", "", inner)
        to.parent.mkdir(parents=True, exist_ok=True)
        p.rename(to)
        if r == "homes/moved" or inner == "removing":
            other = folder / ("own" if to.is_relative_to(folder / "group") else "group") / to.relative_to(to.parents[len(to.relative_to(folder).parts) - 2])
            other.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(to, other)
    for d in sorted((q for q in folder.rglob("*") if q.is_dir()), reverse=True):
        if not any(d.iterdir()) and not d.is_relative_to(folder / "own") and not d.is_relative_to(folder / "group"):
            d.rmdir()


def together(folder, home, to):
    """This vault's files again as `back` wants them: one folder, the group's under main/ but for Get's stores."""
    for side in ("own", "group"):
        base = folder / side / home
        for p in base.rglob("*") if base.is_dir() else ():
            r = str(p.relative_to(base))
            if p.is_file() and not (not home and r.startswith("homes/")):
                q = to / (r if side == "own" or r in ("quick.bin", "quick-memo.bin", "quick-decoy.bin", "ssh-root.bin") else "main/" + r)
                q.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy(p, q)
    shutil.copy(folder / "test-key", to / "test-key")
    return to


def files(folder):
    return {str(p.relative_to(folder)): p.read_bytes() for p in folder.rglob("*") if p.is_file()}


for version in sorted(p for p in made.iterdir() if p.is_dir()):
    for layout in (("flat", "waiting") + (("homes", "two", "cut") if (version / "homes").exists() else ()) if DESK else ("flat", "root", "homes", "two", "cut")) + (("one1", "late", "aside", "unopened", "going", "new") if APPLE else ()):
        vault, home = version / ("vault1" if layout in ("two", "one1") else "vault0"), {"flat": "", "root": "", "waiting": "", "two": "homes/1", "one1": "homes/1"}.get(layout, "homes/0")
        shown = {k: base64.b64decode(v).decode() for k, v in (l.split("\t") for l in (vault / "shown.tsv").read_text().splitlines())}
        logins = [f for k, v in shown.items() if k.startswith("entries/") and (f := fields(v))]
        # `compare` reads a line and looks at the first login of a site and user name.
        plain = [f for f in logins if all(c >= " " and c not in "\u2028\u2029" for x in f for c in x) and f[0] and sum(g[:2] == f[:2] for g in logins) == 1]
        # In the vaults of `desk` all but flat has a save that waits: it is shown for review, not among the logins; `deskback` looks for it.
        count = sum(k.startswith("entries/") for k in shown)
        name, folder = f"{version.name}-{layout}", out / f"{version.name}-{layout}"
        shutil.copytree(version / {"root": "flat", "flat": "flat", "waiting": "waiting", "two": "two", "one1": "two", "unopened": "two", "going": "two"}.get(layout, "homes"), folder)
        if layout in ("unopened", "going"):
            (folder / "front").write_text("0")
        if layout == "one1":
            shutil.rmtree(folder / "homes/0")
        if layout == "unopened":
            (folder / "homes/1/unopened").write_bytes(b"")
        if layout == "going":
            (folder / "homes/removing").write_text("1 ab12cd")
            (folder / "homes/1/removing").write_text("ab12cd")
        if layout == "new":
            (folder / "homes/1/slots").mkdir(parents=True)
            (folder / "homes/1/slots" / ("0" * 63 + "1")).write_bytes(b"f" * 4096)
            (folder / "homes/1/new").write_text("0" * 63 + "1\n")
            (folder / "homes/1/home.json").write_text('{"v":1,"colour":"teal"}')
        if layout == "late":
            (folder / "main/inbox").mkdir(parents=True)
            (folder / "main/inbox/late").write_bytes(b"sealed for the vault that moved in")
        if layout == "aside":
            (folder / "slots.aside").mkdir()
            (folder / "slots.aside/old").write_bytes(b"kept")
        if layout == "root":
            (folder / "main/roster.count").unlink()
        if layout == "cut":
            (folder / "homes/moved").unlink()
            shutil.copytree(folder / "homes/0/slots", folder / "slots")
        if APPLE:
            apart(folder)
        segno.make((vault / "code.txt").read_text(), error="m").save(str(out / "code.png"), scale=8, border=4)
        shutil.copy(out / "code.png", folder / "code.png")
        before = files(folder)
        name += "-apple" * APPLE
        if layout == "cut" and (APPLE or DESK):
            # These programs have a page of their own for it, before the app: it does not open.
            t = subprocess.run([app, "walk", folder, out / "none"], capture_output=True, text=True, timeout=60)
            print(f"{name}: {(t.stdout + t.stderr).strip()[:80]}")
            check(t.returncode == 7 and files(folder) == before, f"{name}: not refused, or something was written")
            continue
        if layout == "cut":
            t = walk(folder, ["wait\tlocked\t5", "state", "expect\tVulti could not read its storage. Unlock this device and open Vulti again.", "expectnot\tAdd vault", "expectnot\tScan"], name)
            print(f"{name}: {t.count('ok   expect')} of 3 as wanted")
            check(t.count("ok   expect") == 3, f"{name}: the app does not say that it could not read its storage")
            check({k: v for k, v in files(folder).items() if k in before} == before and not (set(files(folder)) - set(before) - OWN), f"{name}: something was written")
            continue
        text = walk(folder, ["wait\tlocked\t5", "press\tUnlock", "press\tLost your key", "drop\tcode.png", f"type\tPassphrase\t{PASS}", f"type\tVault name\t{(vault / 'name.txt').read_text()}",
                             "press\tOpen", "wait\tunlocked\t20", "state"] + ["\t".join(["compare", *f]) for f in plain]
                    + ["nav\tadd", "type\t#0\tback.example", "type\t#1\tme", "type\t#2\tBack-1!word", "press\tSave", f"waitentries\t{count + 1}\t8", "lock", "wait\tlocked\t5"], name)
        opened, same = re.search(r"screen unlocked, hasMain true, entries (\d+)", text), len(re.findall(r"^ok  .*as typed", text, re.M))
        print(f"{name}: {'opened, ' + opened[1] + ' of ' + str(count) + ' entries' if opened else 'NOT opened'}; {same} of {len(plain)} logins the same")
        check(opened and int(opened[1]) == count and same == len(plain), f"{name}: not as the released version shows it")
        after = files(folder)
        # Outside of its home nothing changed, and nothing came but the device's own.
        if home:
            mine = tuple(s + home + "/" for s in (("own/", "group/") if APPLE else ("",)))
            else_ = {k: v for k, v in before.items() if not k.startswith(mine)}
            check(all(after.get(k) == v for k, v in else_.items()), f"{name}: changed outside {home}: {[k for k, v in else_.items() if after.get(k) != v]}")
            new = {k for k in after if k not in before and not k.startswith(mine) and k.split("/", 1)[-1 if APPLE else 0] not in OWN and k not in OWN and not k.endswith(".lock")}
            check(not new, f"{name}: new outside {home}: {sorted(new)}")
            # The mark that a vault was here: one for the device, and nothing in it.
            check([p.stat().st_size for p in folder.rglob("had-vault")] == [0], f"{name}: the mark is not one empty file")
        if opened:
            r = subprocess.run([here / "run.sh", work, "deskback", version.name, vault, folder, home[6:] or "flat"] if DESK else [here / "run.sh", work, "back", version.name, vault, together(folder, home, out / (name + "-back")) if APPLE else folder / home], capture_output=True, text=True, errors="replace", timeout=100)
            print("   back in", version.name + ":", *[l for l in r.stdout.splitlines() if "[vulti]" not in l][-8:])
            check(r.returncode == 0, f"{name}: the released version does not show what the app wrote")
print(f"{good} good, {wrong} wrong")
sys.exit(wrong > 0)
