"""older.py <vulti-ui with desk.patch, of a build that gives a picture key alone> <folders of `run.sh desk`> <work folder> <new folder> [versions]: a new vault on one
device whose only key is its picture (decision 81), in the released desktop store; a RELEASED version opens it with that picture, adds a login and writes it. Then
ours again: what is still there, and what the released version dropped, which the app has to say."""
import json, os, pathlib, re, shutil, subprocess, sys

app, made, work, at = [pathlib.Path(a).resolve() for a in sys.argv[1:5]]
versions = sys.argv[5].split(",") if len(sys.argv) > 5 else ["v26.6", "v26.7", "v26.8", "v26.9"]
here = pathlib.Path(__file__).resolve().parent
at.mkdir(parents=True)
NEW, NAME, PASS = "another lantern 43", "picture alone", ""
good = wrong = 0
src = (here / "move.py").read_text()
exec(compile(src[src.index("def check("):src.index("v = subprocess.Popen")], "move.py", "exec"))
exec(compile(src[src.index("def alone("):src.index("# ---- the released vault")], "move.py", "exec"))


def run(folder, script, name, device="store"):
    (folder / f"{name}.script").write_text("\n".join(script + ["end"]) + "\n")
    r = subprocess.run([app, "walk", folder / device, folder / f"{name}.script"], env=dict(os.environ, VULTI_XFER=str(folder)), capture_output=True, timeout=300)
    text = (r.stdout + r.stderr).decode("utf-8", "replace")
    (folder / f"{name}.log").write_text(text)
    return text


for v, decoy in [(v, d) for v in versions for d in (False, True)]:
    f = at / (v + "-decoy" * decoy)
    made_by, v = v, v + ", its decoy's slot too" * decoy
    (f / "store").mkdir(parents=True)
    shutil.copy(made / made_by / "flat/test-key", f / "store/test-key")
    t = run(f, ["wait\tlocked\t8", "press\tAdd vault", "press\tThis computer and a picture key", "press\tContinue", f"type\tVault name\t{NAME}", f"type\tVault name again\t{NAME}", "press\tCreate vault"] + new_keys(app)
            + add("first.example", "First-1!word") + ["waitentries\t1\t8", "lock", "wait\tlocked\t5"], "made")
    bad = [l[:160] for l in t.splitlines() if l.startswith("FAIL")]
    check(not bad and (f / "store/alone.bin").exists(), f"{v}: made with the picture alone {bad[:2]}")
    note = (f / "store/alone.bin").read_bytes() if (f / "store/alone.bin").exists() else b""
    r = subprocess.run([here / "run.sh", work, "older", made_by, made / made_by / "vault0", f / "store", f / "newpicture.png", NAME, *["decoy"] * decoy], capture_output=True, text=True, errors="replace", timeout=200)
    said = [l for l in r.stdout.splitlines() if l.startswith(("opened", "the decoy"))]
    check(r.returncode == 0 and said == ["opened, 1 entries"] + ["the decoy's slot written: true"] * decoy, f"{v}: the released version opens it with the picture: {said or r.stderr[-200:]}")
    check((f / "store/alone.bin").read_bytes() == note, f"{v}: the note that it has no code is as it was")
    t = run(f, ["wait\tlocked\t8", "press\tUnlock", "wait\tkeyopen\t3", "drop\tnewpicture.png", "wait\temergencyopen\t30", f"type\tVault name\t{NAME}", "press\tOpen", "wait\tunlocked,keepbackup\t20", "state", "tree", *(["press\tLater"] if decoy else []), "sleep\t1", "waitentries\t2\t10",
                "compare\tolder.example\tyou\tOlder-1!word\t", "compare\tfirst.example\tme\tFirst-1!word\t", "nav\tsettings", "sleep\t1", "press\tBackup and export", "press\tSave encrypted backup…", "sleep\t2", "tree", "lock", "wait\tlocked\t5"], "again")
    check(t.count("as typed") == 2, f"{v}: back in ours, both logins are there")
    # The released version drops the vault's part of the backup key. The app has it again from the decoy's slot, or it says so and saves no backup.
    # Whichever it is, a backup that it saves must open with the picture on a device that has nothing.
    lost = "backups no longer open with your picture" in t
    saved = sorted((f / "store/saved").glob("*.vultibackup"), key=lambda p: p.stat().st_mtime)[-1:]
    print(f"      {v}: the app says that the backups' part is gone: {lost}; a backup after it: {bool(saved)}")
    check(lost == decoy, f"{v}: said exactly where both slots lost it")
    if lost:
        check("Backup saved as" not in t, f"{v}: no backup is saved that nobody can open")
        # The first key's picture has its name in both places where the walk saves one: the new key's two copies would be one file, which the app refuses.
        for p in (f / "store").glob("saved*/Picture*.png"):
            p.unlink()
        t = run(f, ["wait\tlocked\t8", "press\tUnlock", "wait\tkeyopen\t3", "drop\tnewpicture.png", "wait\temergencyopen\t30", f"type\tVault name\t{NAME}", "press\tOpen", "wait\tkeepbackup\t20", "press\tMake a new key"]
                # After a new key the page says so, and what of the old picture; then Done.
                + [x for l in new_keys(app, picture="mended.png", restored=True) for x in (["wait\tfinished\t60", "expect\tNew key checked\t2", "press\tDone"] if l.startswith("wait\tseconddevice") else [l])] + ["waitentries\t2\t8", "lock", "wait\tlocked\t5"], "mended")
        check("FAIL" not in t, f"{v}: a new key is made, and a backup {[l[:160] for l in t.splitlines() if l.startswith('FAIL')][:2]}")
        saved = sorted((f / "store/saved").glob("*.vultibackup"), key=lambda p: p.stat().st_mtime)[-1:]
        (f / "newpicture.png").rename(f / "first.png")
        shutil.copy(f / "mended.png", f / "newpicture.png")
    if not saved:
        check(False, f"{v}: there is no backup")
        continue
    for kind in ("any", "backup"):
        (f / "fresh/open" / kind).mkdir(parents=True)
        shutil.copy(saved[0], f / "fresh/open" / kind)
    t = run(f, ["wait\tlocked\t8", "press\tScan", "drop\tnewpicture.png", "wait\temergencyopen,failed\t20", f"type\tVault name\t{NAME}", "press\tOpen", "wait\trestoreoffer\t20", "press\tChoose backup"]
            + new_keys(app, picture="third.png", restored=True) + ["waitentries\t2\t10", "compare\tolder.example\tyou\tOlder-1!word\t", "compare\tfirst.example\tme\tFirst-1!word\t", "lock", "wait\tlocked\t5"], "fresh", "fresh")
    check(t.count("as typed") == 2 and "FAIL" not in t, f"{v}: that backup opens with the picture on a new device {[l[:160] for l in t.splitlines() if l.startswith('FAIL')][:2]}")
print(f"{good} good, {wrong} wrong")
sys.exit(wrong > 0)
