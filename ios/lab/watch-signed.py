#!/usr/bin/env python3
"""watch-signed.py profiles                 are the four profiles on this Mac that this build is signed with? Reads; makes, registers and downloads nothing.
watch-signed.py app APP [--old APP]      is the signed iPhone app, with its two extensions and its watch app, the one whose keys and folders are found again?

The names are release/names.py's for this build (VB_TRIAL=upgrade, or REPLACES_RELEASED=yes, the owner's alone). A keychain item is found only by an app with the same
team, id and groups as the one that stored it; the watch's share lies in the watch app's own group, which is its team and id. --old: the released app as it was built and
signed: the same there, and a lower number; of every other right that one has and the other has not it says so. A program with get-task-allow lets a debugger read its memory: it is
said of each of the four, and refused where the released one was without. No person's name, no certificate and no device's number is written."""
import datetime, plistlib, subprocess, sys
from pathlib import Path
sys.dont_write_bytecode = True; sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "release"))
import names
ID, TEAM, GROUP, SHARED = (names.names("ios", k)[k] for k in ("PHONE_ID", "TEAM", "PHONE_GROUP", "PHONE_SHARED"))
FILL, GROUPS, KEYS = "com.apple.developer.authentication-services.autofill-credential-provider", "com.apple.security.application-groups", "keychain-access-groups"
# The part, its id's end, where it lies, its keychain groups (the first is where it stores), its app groups, whether it fills in.
PARTS = (("the app", "", ".", [f"{TEAM}.{ID}", f"{TEAM}.{SHARED}"], [GROUP], True), ("AutoFill", ".autofill", "PlugIns/VultiAutoFill.appex", [f"{TEAM}.{SHARED}"], [GROUP], True),
         ("Share", ".share", "PlugIns/VultiShare.appex", [f"{TEAM}.{SHARED}"], [GROUP], False), ("the watch app", ".watch", "Watch/VultiWatch.app", None, None, False))
# The watch app may have one extension, for the watch's face: with no right of its own but its id, so no keychain group, no app group, nothing that it shares with the app.
FACE, WATCH, OWN = ".watch.face", "Watch/VultiWatch.app", ("application-identifier", "com.apple.developer.team-identifier", "get-task-allow")
FACED = ("the watch's face", FACE, None, None, None, False)
run = lambda *a: subprocess.run(a, capture_output=True)
bad = []


def profiles():
    places = [Path.home() / "Library/Developer/Xcode/UserData/Provisioning Profiles", Path.home() / "Library/MobileDevice/Provisioning Profiles"]
    now, found = datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None), {p[0]: [] for p in (*PARTS, FACED)}
    for f in sorted(f for p in places if p.is_dir() for f in p.glob("*.mobileprovision")):
        try: d = plistlib.loads(run("security", "cms", "-D", "-i", str(f)).stdout)
        except Exception: continue
        e, end = d.get("Entitlements", {}), d.get("ExpirationDate")
        for what, tail, _, keys, groups, fills in (*PARTS, FACED):
            whole, said = f"{TEAM}.{ID}{tail}", e.get("application-identifier", "")
            # A team's wildcard holds no app group and no AutoFill: it can serve the watch app and its face alone.
            if said != whole and not (what in ("the watch app", FACED[0]) and said.endswith("*") and whole.startswith(said[:-1])): continue
            why = []
            if not end or end <= now: why.append("it has run out")
            if groups and not set(groups) <= set(e.get(GROUPS, [])): why.append(f"without the app group {GROUP}")
            if fills and e.get(FILL) is not True: why.append("without AutoFill")
            if any(not any(g == k or g.endswith("*") and k.startswith(g[:-1]) for g in e.get(KEYS, [])) for k in keys or [whole]): why.append("not for its keychain groups")
            # A store's goes onto no phone directly; an ad hoc one does, as a development one, if the device is in it.
            kind = "development" if e.get("get-task-allow") is True else "every device's" if d.get("ProvisionsAllDevices") else "ad hoc" if d.get("ProvisionedDevices") else "a store's"
            if kind != "development": why.append(f"it is {kind}, and this build is signed for development" + (": such an app goes onto no phone directly" if kind == "a store's" else ""))
            if what in ("the watch app", FACED[0]) and kind == "development": general = said.endswith("*"); kind += ", the team's general one" if general else ", its own"
            found[what].append((kind, why))
    for what, tail, *_ in (*PARTS, FACED):
        good = sum(not w for _, w in found[what]); print(f"profiles: {what}, {ID}{tail}: {good} that fit" + "".join(f"; {k}" + (f", does not fit: {', '.join(w)}" if w else "") for k, w in found[what]))
        # Whether this build's watch app has the extension, the app itself says later (face): here it is told alone.
        if not good and what == FACED[0]: print(f"profiles: {what}: needed only if the watch app has it"); continue
        if not good: bad.append(f"no development profile of {TEAM} for {ID}{tail} on this Mac")


def signed(at):
    """What codesign says of a bundle: its team, and what it may."""
    team = [l.split("=", 1)[1] for l in run("codesign", "-d", "--verbose=4", str(at)).stderr.decode(errors="replace").splitlines() if l.startswith("TeamIdentifier=")]
    try: may = plistlib.loads(run("codesign", "-d", "--entitlements", "-", "--xml", str(at)).stdout)
    except Exception: may = {}
    return (team or ["none"])[0], may


def order(number):
    """A build's number as the system compares it: up to three whole numbers, one after the other (5406 < 5406.1 < 5407). None: it is none."""
    p = str(number).split("."); return [int(x) for x in p + ["0"] * (3 - len(p))] if len(p) < 4 and all(x.isascii() and x.isdigit() for x in p) else None


info = lambda p: plistlib.loads((p / "Info.plist").read_bytes()) if (p / "Info.plist").is_file() else {}


def face(app, number):
    """What is inside the watch app: nothing, or its extension for the watch's face. True: it has one."""
    inside = sorted((app / WATCH / "PlugIns").glob("*")); whole = f"{TEAM}.{ID}{FACE}"
    if [info(p).get("CFBundleIdentifier") for p in inside if p.is_dir()] != [ID + FACE] * len(inside) or len(inside) > 1:
        bad.append(f"inside the watch app are {' and '.join(p.name + ' (' + str(info(p).get('CFBundleIdentifier', 'no id') if p.is_dir() else 'no extension') + ')' for p in inside)}: nothing may be there but {ID}{FACE}, once"); return False
    for p in inside:
        say = lambda s: bad.append(f"the watch's face: {s}"); team, may = signed(p)
        if p.suffix != ".appex": say(f"is {p.name}, and no extension")
        if team != TEAM or may.get("com.apple.developer.team-identifier") != TEAM: say(f"is signed for the team {team} ({may.get('com.apple.developer.team-identifier')}), not {TEAM}")
        if may.get("application-identifier") != whole: say(f"is signed as {may.get('application-identifier')}, not {whole}")
        # A group that is its own id and nothing else is what it has without asking.
        for k in sorted(set(may) - set(OWN)):
            if not (k == KEYS and may[k] == [whole]): say(f"may {k} ({may[k]}): it has no right but its own id")
        if info(p).get("CFBundleVersion") != number: say(f"has the number {info(p).get('CFBundleVersion')}, and the app {number}")
        print("signed: the watch's face: " + ("A DEBUGGER MAY ATTACH (get-task-allow, as every development signature)" if may.get("get-task-allow") is True else "no debugger may attach"))
    return bool(inside)


def look(app, old=None):
    inside = sorted(str(p.relative_to(app)) for d in ("PlugIns", "Watch") for p in (app / d).glob("*"))
    if inside != sorted(p[2] for p in PARTS[1:]): bad.append(f"inside are {' and '.join(inside) or 'no others'}")
    number = None
    for what, tail, path, keys, groups, fills in PARTS:
        p = app / path; i = info(p); say = lambda s: bad.append(f"{what}: {s}")
        if not i: say("is not there"); continue
        team, may = signed(p); whole = f"{TEAM}.{ID}{tail}"; mine = may.get(KEYS, [])
        if i.get("CFBundleIdentifier") != ID + tail: say(f"is {i.get('CFBundleIdentifier')}, not {ID}{tail}")
        if team != TEAM or may.get("com.apple.developer.team-identifier") != TEAM: say(f"is signed for the team {team} ({may.get('com.apple.developer.team-identifier')}), not {TEAM}")
        if may.get("application-identifier") != whole: say(f"is signed as {may.get('application-identifier')}, not {whole}")
        # The watch app asks for no group, as 26.9's: it stores in its own, which is its team and id. If one is named before that, it would look there.
        if keys is None:
            if mine and mine[0] != whole: say(f"stores its keys in {mine[0]}, not {whole}")
        elif mine != keys: say(f"has the keychain groups {mine}, not {keys}")
        if (groups or []) != may.get(GROUPS, []): say(f"has the app groups {may.get(GROUPS, [])}, not {groups or []}")
        if fills and may.get(FILL) is not True: say("may not fill in")
        if number is None: number = i.get("CFBundleVersion")
        debug = may.get("get-task-allow") is True
        print(f"signed: {what}: " + ("A DEBUGGER MAY ATTACH (get-task-allow, as every development signature)" if debug else "no debugger may attach"))
        if i.get("CFBundleVersion") != number: say(f"has the number {i.get('CFBundleVersion')}, and the app {number}")
        if not old: continue
        ids = {info(x).get("CFBundleIdentifier"): x for x in [old, *(old / "PlugIns").glob("*.appex"), *(old / "Watch").glob("*.app")]}
        was = ids.get(ID + tail)
        if not was: say(f"the released one has no {ID}{tail} (it has {sorted(k for k in ids if k)})"); continue
        wteam, wmay = signed(was)
        if debug and wmay.get("get-task-allow") is not True: say("a debugger may attach to it, and not to the released one")
        elif debug: print(f"signed: {what}: and so it is with the released one")
        for k in sorted(set(wmay) | set(may)):
            if k not in (KEYS, GROUPS, "application-identifier", "com.apple.developer.team-identifier", "get-task-allow") and wmay.get(k) != may.get(k):
                print(f"signed: {what}: {k} is {may.get(k, 'not there')}, and in the released one {wmay.get(k, 'not there')}")
        for k, a, b in (("team", wteam, team), ("id", wmay.get("application-identifier"), may.get("application-identifier")), ("keychain groups", wmay.get(KEYS, [])[:1] or [wmay.get("application-identifier")], mine[:1] or [may.get("application-identifier")]),
                        ("app groups", wmay.get(GROUPS, []), may.get(GROUPS, []))):
            if a != b: say(f"its {k}: {b}, and of the released one {a}")
        gone = sorted(set(wmay.get(KEYS, [])) - set(mine) - {whole})
        if gone: say(f"can no longer read {gone}")
        if not (order(info(was).get("CFBundleVersion")) and order(number) and order(info(was)["CFBundleVersion"]) < order(number)): say(f"its number {number} is not above the released one's {info(was).get('CFBundleVersion')}")
    faced = face(app, number)
    if not bad and faced: print(f"signed: inside the watch app {ID}{FACE}, with no right but its id")
    if not bad: print(f"signed: the app, AutoFill, Share and the watch app are {ID}{{,.autofill,.share,.watch}} of {TEAM}, number {number}, with their groups" + ("; as the released one" if old else "; NOT compared with the released one (--old)"))


a = sys.argv[1:]
if a == ["profiles"]: profiles()
elif a[:1] == ["app"] and (len(a) == 2 or len(a) == 4 and a[2] == "--old"):
    for p in a[1::2]:
        if not Path(p).is_dir(): sys.exit(f"watch-signed: no app at {p}")
    look(Path(a[1]), Path(a[3]) if len(a) == 4 else None)
else: sys.exit(__doc__)
for b in bad: print(f"watch-signed: NO: {b}")
sys.exit(bool(bad))
