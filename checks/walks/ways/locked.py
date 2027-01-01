"""locked.py VULTI_UI TOOLS NEW_FOLDER 2 LOGINS: files that one device saves while the other is locked, with the apps, the network and the judge of ways.py beside it: when the sealed file lies on the locked device's disk, and whether it opens there byte for byte after the unlock.
KB=20,1000,8000,16778 TIMES=4 ONLY=receiver,never,sender,both,cut (all) PLANT=1: both copies are spoiled, and every row has to fail."""
import os, pathlib, sys
exec(compile((pathlib.Path(sys.argv[0]).resolve().parent / "ways.py").read_text(), "ways.py", "exec"), g := {**globals(), "__name__": "ways"}); globals().update({k: v for k, v in g.items() if k != "__name__"})
g["ns"], g["env"] = g["net"](); cut = g["cut"]; keep = vault(); KB = [int(x) for x in os.environ.get("KB", "20,1000,8000,16778").split(",")]; TIMES = int(os.environ.get("TIMES", "4")); res = collections.OrderedDict()
blobs = lambda y: set(os.listdir(y.home / "blobs")) if (y.home / "blobs").is_dir() else set()
def sent(a, f):
    """Adds it; the name of its sealed file and the moment it was saved."""
    had = blobs(a); a.must("esc", f"give\t{f}", "expect\tAdd file\t20", "press\tSave\t20", f"isfile\t{f.name}\t30"); t = time.time(); new_ = blobs(a) - had; assert len(new_) == 1, new_; return new_.pop(), t
def arrives(y, b, t, most):
    while time.time() - t < most:
        p = y.home / "blobs" / b
        if p.exists() and p.stat().st_size: return round(time.time() - t, 2)
        time.sleep(.02)
def case(what, kb, go):
    for n in range(TIMES):
        cut[:] = bytes(64); k = Walk(len(res) * 100 + n, keep); a, b = k.d["a"], k.d["b"]; f = File(k.x / f"l{kb}.bin"); f.write_bytes(os.urandom(min(kb * 1000, 16777216))); key = (what, kb)
        try:
            got = go(k, a, b, f); cut[:] = bytes(64)
            if os.environ.get("PLANT") == "1": [x.write_bytes(b"\0" * 99) for y in (a, b) for x in (y.home / "blobs").iterdir()]   # both copies spoiled: the judge has to see it
            for w in "ab": k.unlock(w) or k.unlock(w)
            t = time.time(); good, _ = b.do(f"whole\t{f.name}\t{f.stat().st_size}\t60", 70); then = round(time.time() - t, 2); b.must(f"dump\t{new}/{k.tag}-b-l.tsv"); F = k.read("b", "l")["F"]; ok = good and [x[3] for x in F] == [f.sha]
            if not ok: fault(f"{what}, {kb} KB: after the unlock of b: {[(x[0], x[1], x[3][:8]) for x in F]}")
            res.setdefault(key, []).append((got, then, ok)); print(f"{what}\t{kb} KB\ton the locked disk after {got} s\tafter the unlock whole in {then} s\t{ok}", flush=True)
        except (No, Gone, Stuck, AssertionError) as e: fault(f"{what}, {kb} KB: {e!r}")
        for y in k.d.values(): y.kill()
        shutil.rmtree(k.home)
def both_open(k):
    for w in "ab": k.d[w].up()
    for w in "ab": k.unlock(w) or k.unlock(w)
    time.sleep(3)
def lock_(y): y.must("esc", "lock", "wait\tlocked\t20")
def receiver(k, a, b, f): both_open(k); lock_(b); time.sleep(4); x, t = sent(a, f); return arrives(b, x, t, 60)
def never(k, a, b, f): a.up(); b.up(); k.unlock("a"); time.sleep(5); x, t = sent(a, f); return arrives(b, x, t, 60)
def sender(k, a, b, f): both_open(k); x, t = sent(a, f); lock_(a); return arrives(b, x, t, 60)
def both_locked(k, a, b, f): both_open(k); lock_(b); time.sleep(3); x, t = sent(a, f); lock_(a); return arrives(b, x, t, 60)
def cut_mid(k, a, b, f):
    both_open(k); lock_(b); time.sleep(5); x, t = sent(a, f); time.sleep(.3 + random.random() * .5)
    for j in range(M): cut[16 * j + 2] = cut[16 * j + 3] = 1   # iroh's relay and UDP: tailcat's relay is left
    return arrives(b, x, t, 90)
only = os.environ.get("ONLY", "").split(",") if os.environ.get("ONLY") else None
for name, what, go in (("receiver", "b locked", receiver), ("never", "b not opened since its start", never), ("sender", "a locks as soon as it is saved, b open", sender), ("both", "both locked", both_locked), ("cut", "b locked, and ways cut while it goes", cut_mid)):
    for kb in KB:
        if not only or name in only: case(what, kb, go)
stop(); print()
for (w, kb), v in res.items():
    g = sorted(x[0] for x in v if x[0] is not None); print(f"{w}\t{kb} KB\t{len(g)} of {len(v)}\tmedian {g[len(g)//2] if g else '-'}\tworst {g[-1] if g else '-'}\twhole by its bytes after the unlock {sum(x[2] for x in v)} of {len(v)}, in at most {max(x[1] for x in v)} s")
print(len(faults), "faults"); sys.exit(bool(faults))
