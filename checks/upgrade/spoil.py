"""spoil.py <vulti-ui> <folders> <new folder> <work folder> apple|desk [kills]: the update broken on purpose, over a released version's store; programs and folders as first_start.py's.

  killed    the app is killed (SIGKILL) at a moment by lot, from its start to past its first save, again and again on one folder     the released version opens the store each time
  full      the disk is full from the first start on                 the same; the app may refuse to save, and says so
  slot      one byte of this vault's slot is another                 the app does not open the vault and writes no slot; with the copy of the folder put back both open it
What the released version must show is every value as before; a login whose save was cut may be there or not."""
import os, pathlib, random, re, shutil, signal, subprocess, sys, time
HERE = pathlib.Path(__file__).resolve().parent; kills = int(sys.argv[6]) if len(sys.argv) > 6 else 20; arg = sys.argv[:6]; sys.argv = arg
src = (HERE / "first_start.py").read_text(); src = src[:src.index("\nfor version in sorted(")].replace("pathlib.Path(__file__)", "pathlib.Path(HERE / 'first_start.py')").replace("int(sys.argv[6]) if len(sys.argv) > 6 else 100", "1")
exec(compile(src, "first_start.py", "exec"))
random.seed(7)
last = {}


def shows(version, vault, folder, home, name):
    """With no new login, or with one."""
    for more in last.get(folder, (0,)) + (1, 0):
        ok, said = back(version, vault, folder, home, f"{name}-{more}", more)
        shutil.rmtree(out / f"{name}-{more}-back", ignore_errors=True); [shutil.rmtree(p, ignore_errors=True) for p in out.glob(f"{name}-{more}-back-*")]
        if ok: last[folder] = (more,); return True, more
    return False, said


for version in sorted(p for p in made.iterdir() if p.is_dir()):
    layout = "homes" if (version / "homes").exists() else "flat"; home = {"flat": "", "homes": "homes/0"}[layout]; vault = version / "vault0"; name = (vault / "name.txt").read_text()
    print(f"== {version.name}, {layout}", flush=True)
    def fresh(what):
        f = out / f"{version.name}-{what}"; shutil.copytree(version / layout, f)
        if kind == "apple": apart(f)
        segno.make((vault / "code.txt").read_text(), error="m").save(str(f / "code.png"), scale=8, border=4); return f
    OPEN = ["wait\tlocked\t5", "press\tUnlock", "drop\tcode.png", f"type\tPassphrase\t{PASS}", f"type\tVault name\t{name}", "press\tOpen", "wait\tunlocked\t20"]
    SAVE = ["nav\tadd", "type\t#0\tback.example", "type\t#1\tme", "type\t#2\tBack-1!word", "press\tSave", "sleep\t1"]; LOCK = ["lock", "wait\tlocked\t5"]
    # killed: the same start each time; the save in it makes one login at most, for a round that gets so far is the last with it
    f = fresh("killed"); (out / "k.script").write_text("\n".join(OPEN + ["sleep\t0.2"] + LOCK + ["end"]) + "\n"); (out / "ks.script").write_text("\n".join(OPEN + SAVE + LOCK + ["end"]) + "\n")
    t = time.time(); walk(f.parent / f.name, OPEN + LOCK, "k-once"); whole = time.time() - t; bad = 0; saved = False; cut = 0
    for i in range(kills):
        script = "k.script" if saved or i < kills // 2 else "ks.script"; before = seen(f)
        p = subprocess.Popen([app, "walk", f, out / script], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(random.uniform(0.02, whole * (1.0 if script == "k.script" else 1.3)))
        if p.poll() is None: p.send_signal(signal.SIGKILL); cut += 1
        p.wait(); ok, more = shows(version.name, vault, f, home, f"{version.name}-k{i}"); bad += not ok; saved = saved or more == 1
        if not ok: print("     ", more)
    check(not bad, f"{version.name} killed: the released version does not open it after {bad} of {kills}"); print(f"   killed {cut} times in {kills} starts (a start takes {whole:.1f} s): the released version shows all of it after {kills - bad}", flush=True)
    t = walk(f, OPEN + ["state"] + LOCK, f"{version.name}-after"); check("ok   end" in t and "FAIL" not in t, f"{version.name}: the app itself after the kills")
    # full: a disk of its own, filled to the last byte
    f = fresh("full"); disk = out / f"{version.name}-disk"; disk.mkdir(); subprocess.run(["mount", "-t", "tmpfs", "-o", "size=8m", "none", disk], check=True)
    try:
        d = disk / f.name; shutil.copytree(f, d)
        with open(disk / "filler", "wb") as x:
            try:
                while True: x.write(b"\0" * 4096); x.flush()
            except OSError: pass
        left = os.statvfs(disk).f_bavail; before = seen(d)
        r = subprocess.run([app, "walk", d, out / "ks.script"], capture_output=True, timeout=120); said = [l for l in r.stdout.decode(errors="replace").splitlines() if l.startswith("FAIL") or "not saved" in l.lower() or "full" in l.lower()][:2]
        off = out / f"{version.name}-fullback"; shutil.copytree(d, off)
    finally: subprocess.run(["umount", disk], check=True)
    ok, more = shows(version.name, vault, off, home, f"{version.name}-full"); check(ok, f"{version.name} full: the released version does not open it: {more}")
    print(f"   full ({left} blocks left): the released version shows all of it: {ok}, the login made on the full disk {'is there' if more == 1 else 'is not'}; the app: {said}", flush=True)
    # slot: which one is this vault's, by what an unlock writes
    f = fresh("which"); before = seen(f); walk(f, OPEN + LOCK, "which"); mine = [k for k, how in told(before, seen(f))[1] if how == "other bytes"]
    f = fresh("slot"); copy = out / f"{version.name}-copy"; shutil.copytree(f, copy); p = f / mine[0]; b = bytearray(p.read_bytes()); b[len(b) // 2] ^= 1; p.write_bytes(b); before = seen(f)
    t = walk(f, OPEN[:-1] + ["sleep\t6", "tree"], f"{version.name}-slot"); what, slots = told(before, seen(f))
    ok, _ = shows(version.name, vault, f, home, f"{version.name}-s"); check("[unlocked]" not in t and not slots, f"{version.name} slot: it opened, or wrote slots: {slots[:3]}"); check(not ok, f"{version.name} slot: the released version opens a slot with another byte")
    says = [l.strip() for l in t.splitlines() if "Text" in l or "Alert" in l][:6]; print(f"   slot: this vault's slot has one other byte: it stays shut, {len(slots)} slots written; the page: {' / '.join(says)[:200]}")
    shutil.rmtree(f); shutil.copytree(copy, f); t = walk(f, OPEN + SAVE + LOCK, f"{version.name}-again"); ok, more = shows(version.name, vault, f, home, f"{version.name}-c"); check("FAIL" not in t and ok and more == 1, f"{version.name}: the copy put back does not open in both")
    print(f"   slot: the copy of the folder put back: the app opens it and saves, and the released version shows all of it: {ok}", flush=True)
print(f"{good} good, {wrong} wrong"); sys.exit(wrong > 0)
