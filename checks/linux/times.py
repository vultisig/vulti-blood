"""The times of the packaged app's files: after an unlock, a save, a lock and an end, the files have one time, the same whichever name was open. Modified and read, of all the slots, their
folder and the files beside them (BESIDE of blood/ui_app/core/places.blood). After a lock or an end the time of reading may differ on LOCKED alone, after a new
start, before any unlock, on BEGUN.
  /usr/bin/python3.12 times.py INSTALLED VAULT PLACES [TIMES]     VAULT: the folder of vault.py, of which a copy is used. PLACES: that places.blood. Test words alone, no network"""
import os, re, sys
PLACES = sys.argv.pop(3); ROUNDS = int(sys.argv.pop(3)) if len(sys.argv) > 3 else 1; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from daily import *
NAMES = re.findall(r'"([^"]+)"', re.search(r"pub const BESIDE: \[str; \d+\] = (\[.*\])", open(PLACES).read()).group(1))
ROOT = next(r for r, ds, _ in os.walk(W) if "slots" in ds)
def look():
    """Which of them has another time than most, and by how much. The folder first: reading its list is an access."""
    t = {"slots": os.stat(ROOT + "/slots")}; t |= {f"slot {n[:4]}": os.stat(f"{ROOT}/slots/{n}") for n in sorted(os.listdir(ROOT + "/slots")) if not n.endswith(".lock")}
    t |= {n: os.stat(f"{ROOT}/{n}") for n in NAMES if os.path.exists(f"{ROOT}/{n}")}
    all_ = [(f"{n} {k}", x) for n, s in t.items() for k, x in (("modified", s.st_mtime_ns), ("read", s.st_atime_ns))]; most = max({x for _, x in all_}, key=[x for _, x in all_].count)
    return len(t), {n: f"{(x - most) / 1e6:+.0f} ms" for n, x in all_ if x != most}
LOCKED = {"main/roster.json read"}; BEGUN = LOCKED | {"slots read", "main/alone.bin read", "main/help-done.json read"}; seen = {}; sets = {}
def one(what):
    time.sleep(2); n, far = look(); who, step = what.split(": "); sets.setdefault(who, set()).add(tuple(files())); seen.setdefault(who, {}).setdefault(step, set()).add(tuple(sorted(far)))
    if step not in ("opened", "saved", "opened once more"): ok("-", f"{what}: one time on {n}, but for what that step reads", set(far) <= (BEGUN if step == "begun again" else LOCKED), far); return
    ok("-", f"{what}: one time on {n}", not far, far)
def files(): return sorted(n for n in NAMES if os.path.exists(f"{ROOT}/{n}")) + [str(len([n for n in os.listdir(ROOT + "/slots") if not n.endswith(".lock")]))]
def open_(name): unlock(name); time.sleep(1)
a = start(); print("     ", ROOT, sorted(os.listdir(ROOT)))
for i in range(ROUNDS):
    for who, name in (("one name", NAME), ("another", "another name")):
        open_(name); one(f"{who}: opened"); d.tap("Lock"); d.there("Unlock"); one(f"{who}: locked")
        open_(name); login("larch.example", f"bob{i}{who[-1]}", "Test-6!larch lamp"); one(f"{who}: saved"); home(); d.tap("Lock"); d.there("Unlock"); one(f"{who}: saved and locked")
        open_(name); one(f"{who}: opened once more"); a.terminate(); a.wait(20); one(f"{who}: ended while open"); a = start(); one(f"{who}: begun again")
ok("-", "the same files for both names", sets["one name"] == sets["another"], sets); ok("-", "and the same that a start reads", seen["one name"]["begun again"] == seen["another"]["begun again"], seen)
n = sorted(os.listdir(ROOT + "/slots"))[0]; open_(NAME); time.sleep(2); os.utime(f"{ROOT}/slots/{n}"); ok("-", "the control: one slot with a time of its own is seen", any(n[:4] in k for k in look()[1]), look())
a.terminate(); d.close(); shutil.rmtree(W, True); print(f"{sum(g for _, g in done)} of {len(done)}"); sys.exit(bad > 0)
