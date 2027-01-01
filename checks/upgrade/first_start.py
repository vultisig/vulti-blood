"""first_start.py <vulti-ui> <folders of `run.sh folders`> <new folder> <work folder> apple | <vulti-ui> <folders of `run.sh desk`> <new folder> <work folder> desk [saves]

What the Blood app writes into a released version's store, and when, and the way back from each step (decision 102). The programs are those of app.py: APPLE_UI, DESK_UI.
For each released version, a store at the root (`flat`), one in homes/0 (`homes`) and two vaults with the second in front (`two`), one after the other on one folder:
  started   the app is started, a wrong passphrase is tried, and it ends     no slot is written, and the released version opens the store
  opened    the vault is opened and locked                                   the released version opens the store
  saved     one login is saved                                               one slot has other bytes, of this vault's; every other slot, the other vault's too, is byte for byte as it was
  saves     99 logins more, each a save of its own                           the same, and the released version shows all of them
After each step a copy of the folder goes to the released version, which has to show every value as before and as many new logins as were made. What was written is listed
by name: a file counts as written when its bytes, its time or its number on the disk (inode) is another."""
import pathlib, re, shutil, subprocess, sys
HERE = pathlib.Path(__file__).resolve().parent
kind = sys.argv[5]; saves = int(sys.argv[6]) if len(sys.argv) > 6 else 100
assert kind in ("apple", "desk")
src = (HERE / "app.py").read_text(); src = src[:src.index("\nfor version in sorted(")].replace("pathlib.Path(__file__)", "pathlib.Path(HERE / 'app.py')")
exec(compile(src, "app.py", "exec"))


def seen(folder):
    return {str(p.relative_to(folder)): (p.read_bytes(), p.stat().st_ino, p.stat().st_mtime_ns) for p in folder.rglob("*") if p.is_file() and p.name not in ("code.png", "test-key")}


def told(before, after):
    """What was written, by name, slots and waiting saves counted alone; and the slots whose bytes are others."""
    names, slots = {}, []
    for k in sorted(set(before) | set(after)):
        if before.get(k) == after.get(k): continue
        b, a = before.get(k), after.get(k); how = "new" if b is None else "gone" if a is None else "other bytes" if a[0] != b[0] else "written again, the same bytes"
        short = re.sub(r"slots/[0-9a-f]{20,}$", "slots/*", re.sub(r"blobs/[0-9a-f]{20,}$", "blobs/*", k)); names.setdefault((short, how), 0); names[(short, how)] += 1
        if re.search(r"(^|/)slots/[0-9a-f]+$", k): slots.append((k, how))
    return [f"{k}{'' if n == 1 else f' x{n}'}: {how}" for (k, how), n in names.items()], slots


def back(version, vault, folder, home, name, more):
    """A copy, for the released version may write too."""
    if kind == "desk":
        to = out / f"{name}-back-{'waiting' if name.endswith('waiting') else 'homes' if '-homes' in name else 'x'}"; shutil.copytree(folder, to)
        r = [HERE / "run.sh", work, "deskback", version, vault, to, home[6:] or "flat", str(more)]
    else: r = [HERE / "run.sh", work, "back", version, vault, together(folder, home, out / (name + "-back")), str(more)]
    r = subprocess.run(r, capture_output=True, text=True, errors="replace", timeout=300); said = [l for l in r.stdout.splitlines() if "[vulti]" not in l][-3:]
    return r.returncode == 0, said


for version in sorted(p for p in made.iterdir() if p.is_dir()):
    for layout in ("flat", "homes", "two"):
        if layout != "flat" and not (version / "homes").exists(): continue
        vault, home = version / ("vault1" if layout == "two" else "vault0"), {"flat": "", "homes": "homes/0", "two": "homes/1"}[layout]
        folder = out / f"{version.name}-{layout}"; shutil.copytree(version / layout, folder)
        if kind == "apple": apart(folder)
        segno.make((vault / "code.txt").read_text(), error="m").save(str(folder / "code.png"), scale=8, border=4)
        name = (vault / "name.txt").read_text()
        unlock = lambda word: ["wait\tlocked\t5", "press\tUnlock", "drop\tcode.png", f"type\tPassphrase\t{word}", f"type\tVault name\t{name}", "press\tOpen"]
        opened = unlock(PASS) + ["wait\tunlocked\t20", "sleep\t2"]; LOCK = ["sleep\t1", "lock", "wait\tlocked\t5", "sleep\t1"]
        make = lambda h, w: ["nav\tadd", f"type\t#0\t{h}", "type\t#1\tme", f"type\t#2\t{w}", "press\tSave", "sleep\t0.1"]
        steps = [("started", ["wait\tlocked\t5", "sleep\t2"] + unlock("not the passphrase")[1:] + ["sleep\t3", "state"], 0), ("opened", opened + LOCK, 0), ("saved", opened + make("back.example", "Back-1!word") + LOCK, 1),
                 ("saves", opened + [l for i in range(saves - 1) for l in make(f"b{i}.example", f"B-{i}!word")] + LOCK, saves)]
        print(f"== {version.name}, {layout}{': the vault in ' + home if home else ''}", flush=True)
        for step, script, more in steps:
            before = seen(folder); text = walk(folder, script, f"{version.name}-{layout}-{step}"); after = seen(folder); what, slots = told(before, after)
            here = f"{version.name} {layout} {step}"
            bad = [l for l in text.splitlines() if l.startswith("FAIL")]
            check("ok   end" in text and not bad, f"{here}: the app's steps: {bad[:2]}")
            if step == "started": check("unlocked" not in text and not slots, f"{here}: slots written before any vault was opened: {slots[:3]}")
            others = [s for s in slots if s[1] != "written again, the same bytes"]; mine = tuple(x + (home + "/" if home else "") + "slots/" for x in ("own/", ""))
            check(all(how == "other bytes" and k.startswith(mine) for k, how in others) and len({k for k, _ in others}) <= 1, f"{here}: slots with other bytes: {others[:4]}")
            if step in ("saved", "saves"): check(len(others) == 1, f"{here}: {len(others)} slots have other bytes, not one")
            ok, said = back(version.name, vault, folder, home, f"{version.name}-{layout}-{step}", more); check(ok, f"{here}: the released version does not show what was there: {said}")
            n = sum(bool(re.search(r"(^|/)slots/[0-9a-f]+$", k)) for k in after)
            print(f"   {step}: {'the released version shows all of it, ' + str(more) + ' new' if ok else 'NOT as it was'}; of {n} slots {len(others)} with other bytes\n      " + ("\n      ".join(what) if step in ("started", "opened", "saved") else f"{len(what)} kinds of file written"), flush=True)
print(f"{good} good, {wrong} wrong"); sys.exit(wrong > 0)
