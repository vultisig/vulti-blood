#!/usr/bin/env python3
"""in_place.py: the folders of "Vulti Upgrade Test" on a Mac, for the rehearsal of the update (reports/upgrade/in-place-on-devices.md). Never another app's: the names come
from release/names.py (VB_TRIAL=upgrade) and a name of an installed app ends it. Quit the app first. Keys are in the keychain and are not touched or read.

  in_place.py snap NAME          copies both folders to SNAPS/NAME, and says how many files
  in_place.py told A B           what is another in B than in A: by name, new, gone, other bytes, written again; the slots counted, and never more than names and counts
  in_place.py back NAME          puts the folders back as they were in NAME; those of now go to SNAPS/NAME.replaced-<n>
  in_place.py --phone DEVICE snap NAME | back NAME      the same for the scratch app on an iPhone: its two folders are fetched and sent by `xcrun devicectl device copy`, as
                                 a build signed for development allows; the phone unlocked, the app closed. Both look afterwards: snap fetches twice and compares, back fetches
                                 what it sent. Not tried on a phone yet. `told` is the same; fetched files have no times to go by
  in_place.py wipe               takes the scratch app's two folders and all of SNAPS away: a test vault's files, when the rehearsal is over

SNAPS is $SNAPS, or ~/vulti-upgrade-snaps. macOS asks once whether the terminal may read the group's folder."""
import hashlib, os, re, shutil, subprocess, sys
from pathlib import Path
sys.dont_write_bytecode = True
root = Path(__file__).resolve().parents[2]
say = lambda k: subprocess.run([sys.executable, str(root / "release/names.py"), "--say", k], capture_output=True, text=True, check=True, env={**{k: v for k, v in os.environ.items() if k not in ("VB_OVER_INSTALLED", "REPLACES_RELEASED")}, "VB_TRIAL": "upgrade", "VB_KIND": "test"}).stdout.strip()
NAME, TEAM, SHARED = say("NAME"), say("TEAM"), say("SHARED"); home = Path.home(); snaps = Path(os.environ.get("SNAPS") or home / "vulti-upgrade-snaps")
if NAME != "Vulti Upgrade Test" or not SHARED.startswith("org.vulti.blood.upgrade."): sys.exit(f"in_place: {NAME}, {SHARED} are not the scratch app's")
SIDES = {"own": home / "Library/Application Support" / NAME, "group": home / "Library/Group Containers" / f"{TEAM}.{SHARED}"}


PHONE = {"own": ("appDataContainer", say("PHONE_ID"), f"Library/Application Support/{NAME}"), "group": ("appGroupDataContainer", say("PHONE_GROUP"), "/")}
OF_IOS = (".com.apple", "Library/", "SystemData/")     # what iOS itself keeps in a group's folder


def files(at): return {str(p.relative_to(at)): p for p in at.rglob("*") if p.is_file() and not p.is_symlink()} if at.exists() else {}


def copy(a, b):
    """With times, so that what was written again with the same bytes shows."""
    if a.exists(): shutil.copytree(a, b, symlinks=True, ignore=lambda d, names: [n for n in names if (Path(d) / n).is_socket()])


def snap(name):
    to = snaps / name
    if not re.fullmatch(r"[A-Za-z0-9-]+", name) or to.exists(): sys.exit(f"in_place: {to} is there already, or is no name")
    to.mkdir(parents=True, mode=0o700)
    for s, at in SIDES.items(): copy(at, to / s)
    bad = [f"{s}/{k}" for s, at in SIDES.items() for k, p in files(at).items() if not (to / s / k).is_file() or hashlib.sha256(p.read_bytes()).digest() != hashlib.sha256((to / s / k).read_bytes()).digest()]
    if bad: sys.exit(f"in_place: not whole, is the app still running? {bad[:5]}")
    print(f"{name}: " + ", ".join(f"{s} {len(files(to / s))} files" for s in SIDES))


def devicectl(*a):
    r = subprocess.run(["xcrun", "devicectl", "device", "copy", *map(str, a)], capture_output=True, text=True)
    if r.returncode: sys.exit(f"in_place: devicectl copy {a[0]}: {(r.stderr or r.stdout).strip()[-400:]}")


def fetch(device, to):
    """Both folders of the phone's app into `to`. Whether devicectl makes the folder itself or lays it into the one named, either is taken."""
    for s, (kind, ident, path) in PHONE.items():
        raw = to / f"raw-{s}"; raw.mkdir(parents=True, mode=0o700)
        devicectl("from", "--device", device, "--domain-type", kind, "--domain-identifier", ident, "--source", path, "--destination", raw)
        inner = raw / Path(path).name if Path(path).name and (raw / Path(path).name).is_dir() else raw
        inner.rename(to / s)
        if raw.exists(): raw.rmdir()
        for p in list((to / s).iterdir()):
            if (p.name + "/").startswith(OF_IOS): shutil.rmtree(p) if p.is_dir() else p.unlink()


def held(at): return {f"{s}/{k}": hashlib.sha256(p.read_bytes()).digest() for s in PHONE for k, p in files(at / s).items()}


def phone_snap(device, name):
    to = snaps / name
    if not re.fullmatch(r"[A-Za-z0-9-]+", name) or to.exists(): sys.exit(f"in_place: {to} is there already, or is no name")
    fetch(device, to); again = snaps / f"{name}.again"; fetch(device, again); a, b = held(to), held(again); shutil.rmtree(again)
    if not a or a != b: sys.exit(f"in_place: fetched twice and not the same ({len(a)} and {len(b)} files), is the app still running? {sorted(k for k in set(a) | set(b) if a.get(k) != b.get(k))[:5]}")
    print(f"{name}: " + ", ".join(f"{s} {len(files(to / s))} files" for s in PHONE))


def phone_back(device, name):
    at = snaps / name
    if not at.is_dir(): sys.exit(f"in_place: no {at}")
    n = 1
    while (snaps / f"{name}.replaced-{n}").exists(): n += 1
    fetch(device, snaps / f"{name}.replaced-{n}")
    # Each thing at the top by itself: of the group's folder only what the app put there, never the folder.
    for s, (kind, ident, path) in PHONE.items():
        for p in sorted((at / s).iterdir()):
            devicectl("to", "--device", device, "--domain-type", kind, "--domain-identifier", ident, "--source", p, "--destination", f"{path.rstrip('/')}/{p.name}", "--remove-existing-content", "true")
    look = snaps / f"{name}.look"; fetch(device, look); want, got = held(at), held(look); shutil.rmtree(look)
    bad = sorted(k for k in want if got.get(k) != want[k])
    if bad: sys.exit(f"in_place: not as it was: {bad[:5]}")
    more = sorted(set(got) - set(want))
    print(f"back as in {name}; what was there is in {name}.replaced-{n}; files that {name} had not, still on the phone: {more if len(more) < 9 else len(more)}")


def told(a, b):
    for x in (a, b):
        if not (snaps / x).is_dir(): sys.exit(f"in_place: no {snaps / x}")
    kinds = {}; slots = 0
    for s in SIDES:
        old, new = files(snaps / a / s), files(snaps / b / s)
        for k in sorted(set(old) | set(new)):
            how = "new" if k not in old else "gone" if k not in new else "other bytes" if old[k].read_bytes() != new[k].read_bytes() else "written again, the same bytes" if old[k].stat().st_mtime_ns != new[k].stat().st_mtime_ns else ""
            if re.search(r"(^|/)slots/[0-9a-f]+$", k): slots += how in ("other bytes", "new", "gone")
            if how: n = f"{s}/" + re.sub(r"(slots|blobs|inbox)/[^/]+$", r"\1/*", k); kinds[n, how] = kinds.get((n, how), 0) + 1
    for (k, how), n in kinds.items(): print(f"  {k}{'' if n == 1 else f' x{n}'}: {how}")
    print(f"{a} to {b}: {len(kinds)} kinds of file written; slots new, gone or with other bytes: {slots}")


def back(name):
    at = snaps / name
    if not at.is_dir(): sys.exit(f"in_place: no {at}")
    n = 1
    while (snaps / f"{name}.replaced-{n}").exists(): n += 1
    aside = snaps / f"{name}.replaced-{n}"; aside.mkdir(mode=0o700)
    for s, now in SIDES.items():
        # The group's folder is the system's: what is in it goes, and it stays.
        if s == "own":
            if now.exists(): shutil.move(now, aside / s)
            copy(at / s, now)
        else:
            (aside / s).mkdir()
            for p in list(now.iterdir()) if now.exists() else []:
                if p.name != ".com.apple.containermanagerd.metadata.plist": shutil.move(p, aside / s / p.name)
            for p in (at / s).iterdir() if (at / s).exists() else []:
                if p.name != ".com.apple.containermanagerd.metadata.plist": (shutil.copytree(p, now / p.name, symlinks=True) if p.is_dir() else shutil.copy2(p, now / p.name))
    bad = [f"{s}/{k}" for s in SIDES for k, p in files(at / s).items() if not k.startswith(".com.apple") and ((q := SIDES[s] / k).is_file() is False or q.read_bytes() != p.read_bytes())]
    if bad: sys.exit(f"in_place: not as it was: {bad[:5]}")
    print(f"back as in {name}; what was there is in {aside}")


def wipe():
    for s, at in SIDES.items():
        for p in ([at] if s == "own" else list(at.iterdir()) if at.exists() else []):
            if p.exists() and p.name != ".com.apple.containermanagerd.metadata.plist": shutil.rmtree(p) if p.is_dir() and not p.is_symlink() else p.unlink()
    if snaps.exists(): shutil.rmtree(snaps)
    print("gone: both folders and the snaps. The app, its keychain items (by its own Delete vault) and its profiles are the agent's to take away")


a = sys.argv[1:]
if len(a) == 2 and a[0] == "snap": snap(a[1])
elif len(a) == 3 and a[0] == "told": told(a[1], a[2])
elif len(a) == 2 and a[0] == "back": back(a[1])
elif len(a) == 4 and a[0] == "--phone" and a[2] in ("snap", "back"): (phone_snap if a[2] == "snap" else phone_back)(a[1], a[3])
elif a == ["wipe"]: wipe()
else: sys.exit(__doc__)
