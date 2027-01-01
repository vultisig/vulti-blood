#!/usr/bin/env python3
"""release/names.py    every name an installed app is found by, for the kind of build this is. THE one function for it.

  names.py APP-FOLDER     writes them into a workspace's app/core/own_name.blood, and app/core/build_version.blood from release/version
  names.py --say KEY      prints one (NAME ID SHARED KEYS SERVICE SAFARI ACCOUNTS HOST TEAM PHONE_ID PHONE_GROUP PHONE_SHARED PHONE_KEYS STORE_IDS PICTURED CAPTURE LOOK
                          WINDOWS_DEVICE_KEY WINDOWS_IDENTITY_KEY)
  names.py --all          prints all of them, KEY=value
  names.py --installed    holds the tree's names against release/installed, the record of the installed app's: exit 1 when one differs
  names.py --check WS     holds a workspace's names against its kind: exit 1 when a test build has a real name or a release build a trial one

The release names are the constants of blood/ui_app/core/own_name.blood, and nowhere else. Which a build gets:
  release   VB_KIND=release. Also a TEST build made with VB_OVER_INSTALLED=yes: one that is meant to be put over the installed app, on the
            owner's word alone (an iPhone test build under the app's own id is such a one); it says so in capitals wherever it is checked.
            the tree's names. TEAM from VULTI_TEAM, STORE_IDS from VULTI_CHROME_ID and VULTI_EDGE_ID (or "-"): no default.
            With REPLACES_RELEASED=yes (decision 74, the owner's alone): NAME, ID, HOST from VULTI_APP_NAME, VULTI_BUNDLE_ID, VULTI_HOST_NAME, and what the
            released app's vault and keys are found by from release/released-names: on a Mac they are not made of its id.
  dry run   VB_KIND=release VB_TRIAL=upgrade VB_DRY_RUN=yes: a release build with the names of the rehearsal of the update, to try what would take the released app's
            place where it can touch nothing of it. VULTI_TEAM, without it the lab's; no store; release/capture as it stands. For a Mac (release/mac.sh).
  trial     every other build, on every platform, the iPhone included. Derived from the release names, so that a test can never touch an
            installed app's folder or keys: "<NAME> Screens", "<ID>.screens" and what is made of the id (the phone's id, groups and key
            service too), "….screens.host". TEAM and PICTURED stay.
            VB_TRIAL=try: the second trial set, for a build a person installs BESIDE the installed app on a real device (the Pixel, a Mac's
            browsers): "<NAME> Try", "<ID>.try", "….try.host", derived the same way. No other word is taken; a workspace records its word
            (the file `trial`) and --check holds it to that one.
            VB_TRIAL=upgrade: the third, for the rehearsal of the update from the released app (decision 102): "Vulti Upgrade Test", every name of the
            released app's with another in its place and as uneven as they are, by release/released.py's one rule, which renames a released app too."""
import os, re, subprocess, sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import released

root = Path(__file__).resolve().parents[1]
TREE = root / "blood/ui_app/core/own_name.blood"
LINE = r'(?m)^pub const (\w+): str = "(.*)"$'


def env(name, what):
    r = subprocess.run(["sh", "-c", f'vb_root="$1"; . "$1/release/lib.sh"; vb_id {name} "" "$2"', "sh", str(root), what], capture_output=True, text=True)
    if r.returncode: sys.exit(r.stderr.strip() or f"release: {name}")
    return r.stdout.strip()


def capture():
    """release/capture: whether the app's screens can be captured. The one switch, for a build in the released app's place too."""
    said = re.findall(r"(?m)^CAPTURE=(.*)$", (root / "release/capture").read_text())
    if len(said) != 1 or said[0] not in ("allowed", "blocked"): sys.exit(f"names: release/capture says {said}, not allowed or blocked, once")
    return said[0]


def look():
    """What the app looks like: the released app's gold where the build takes its place under its name, and in the dry run of that build; Vulti Blood's red in every other."""
    return "gold" if os.environ.get("VB_KIND", "test") == "release" and "yes" in (os.environ.get("REPLACES_RELEASED"), os.environ.get("VB_DRY_RUN")) else "red"


def names(platform=None, only=None):
    """`only`: the one name asked for; what it does not need of the environment is then not asked."""
    n = dict(re.findall(LINE, TREE.read_text()))
    for k in SIX:
        if k not in n: sys.exit(f"names: own_name.blood does not say {k}")
    n["CAPTURE"] = capture(); n["LOOK"] = look()
    release = os.environ.get("VB_KIND", "test") == "release"
    if os.environ.get("VB_DRY_RUN", "no") != "no":
        # The dry run of the build that takes the released app's place (queue 198): a release build in all but the names, the team and release/capture, for the rehearsal alone.
        if os.environ["VB_DRY_RUN"] != "yes" or not release or os.environ.get("VB_TRIAL") != "upgrade" or os.environ.get("REPLACES_RELEASED"):
            sys.exit("names: VB_DRY_RUN=yes goes with VB_KIND=release and VB_TRIAL=upgrade, and never with REPLACES_RELEASED")
        if os.environ.get("VB_FOR", "macos") != "macos": sys.exit(f"names: VB_DRY_RUN=yes: the dry run is the Mac's alone, not {os.environ['VB_FOR']}'s")
        n.update({k: v for k, v in released.rehearsed().items() if k in n}, PICTURED="", STORE_IDS="")
        if os.environ.get("VULTI_TEAM"): n["TEAM"] = env("VULTI_TEAM", "the Apple team")
        return n
    if not release and os.environ.get("VB_OVER_INSTALLED") != "yes":
        word = os.environ.get("VB_TRIAL") or "screens"
        if word not in TRIALS: sys.exit(f"names: VB_TRIAL={word} is no trial set ({' or '.join(TRIALS)})")
        if word == "upgrade": n.update({k: v for k, v in released.rehearsed().items() if k in n}); return n
        ident = n["ID"] + "." + word; name = n["NAME"] + " " + word.capitalize()
        # The phone's too: a trial on a phone is another app, with its own id, folder, key service and groups (and needs its own profile).
        if "PHONE_ID" in n: n.update(PHONE_ID=ident, PHONE_GROUP=f"group.{ident}.shared", PHONE_SHARED=ident + ".shared", PHONE_KEYS=ident)
        if not n["HOST"].endswith(".host"): sys.exit("names: HOST does not end in .host")
        n.update(NAME=name, ID=ident, SHARED=ident + ".shared", KEYS=ident, SAFARI=ident + ".safari", ACCOUNTS="/Users/Shared/" + name, HOST=n["HOST"][:-5] + "." + word + ".host")
        return n
    n["PICTURED"] = ""
    if not release: return n     # VB_OVER_INSTALLED=yes in a test build: the installed app's names, the lab's team, no store
    if os.environ.get("REPLACES_RELEASED") == "yes":
        # Nothing there reads the released app's store, keys or settings yet; under its names a Windows app would write a new identity over the old one.
        if os.environ.get("VB_FOR") in ("linux", "windows"): sys.exit(f"release: REPLACES_RELEASED=yes: no {os.environ['VB_FOR']} app for that yet: the released app's store and keys are not read there")
        name, ident, host = env("VULTI_APP_NAME", "the name people see"), env("VULTI_BUNDLE_ID", "the app's identifier"), env("VULTI_HOST_NAME", "the browsers' native messaging host")
        for v in (name, ident, host):
            if re.search(r'["\\$\n]', v): sys.exit(f"release: {v!r} cannot be a name")
        theirs = released.names()
        # Another id or folder than the released app's would find nothing of it, and begin as a new device.
        if (name, ident, host) != (theirs["NAME"], theirs["ID"], theirs["HOST"]): sys.exit(f"release: REPLACES_RELEASED=yes, and {name}, {ident}, {host} are not the released app's {theirs['NAME']}, {theirs['ID']}, {theirs['HOST']}")
        n.update({k: v for k, v in theirs.items() if k in n}, HOST=host)
    # A store gives an extension its id at the first upload (reports/production/release-steps.md, B): 32 letters a to p; "-" says: not in that store.
    stores = []
    for var, what in () if only not in (None, "STORE_IDS") else (("VULTI_CHROME_ID", "the extension's id in the Chrome Web Store, or -"), ("VULTI_EDGE_ID", "the extension's id in Edge Add-ons, or -")):
        v = os.environ.get(var, "")
        if v != "-":
            v = env(var, what)
            if not re.fullmatch(r"[a-p]{32}", v): sys.exit(f"release: {var}={v} is no extension id (32 letters a to p), nor -")
            stores.append(v)
    n["STORE_IDS"] = " ".join(stores)
    if "TEAM" in n and only in (None, "TEAM"): n["TEAM"] = env("VULTI_TEAM", "the Apple team") if (platform or os.environ.get("VB_FOR") or os.uname().sysname) in ("ios", "macos", "Darwin") else ""
    return n


TRIALS = ("screens", "try", "upgrade")
# The names of the app's two keys in Windows' own key store, which is one for all apps of an account: made of the id by windows/ui_shell/keys_win.blood
# (Names.of). The released app's are others: WindowsKeys.kt, DEVICE_KEY_NAME and IDENTITY_KEY_NAME.
RELEASED_WINDOWS = ("Vulti device key v1", "Vulti identity key v1")
def windows_keys(n): return {"WINDOWS_DEVICE_KEY": n["ID"] + " device key v1", "WINDOWS_IDENTITY_KEY": n["ID"] + " identity key v1"}


SIX = ("NAME", "ID", "SHARED", "KEYS", "SAFARI", "ACCOUNTS", "HOST")
# The same in every build but the rehearsal's: what the devices of one vault find each other by.
SAME = ("SERVICE",)
PHONE = ("PHONE_ID", "PHONE_GROUP", "PHONE_SHARED", "PHONE_KEYS")


def installed():
    """--installed: the tree's names against release/installed, the record of the installed app's. The lines that differ; none when they agree."""
    rec = dict(l.split("=", 1) for l in (root / "release/installed").read_text().splitlines() if re.match(r"[A-Z_]+=", l))
    real = dict(re.findall(LINE, TREE.read_text())); real.update(windows_keys(real))
    was = rec.pop("INSTALLED_BUILD", ""); rec.pop("INSTALLED_VERSION", None)
    ver = dict(l.split("=", 1) for l in (root / "release/version").read_text().splitlines() if re.match(r"[A-Z]+=", l)); now = ver.get("BUILD", "")
    yy = re.fullmatch(r"([1-9][0-9])\.([1-9][0-9]{0,2})", ver.get("VERSION", ""))
    if not yy or now != str(1000 * int(yy[1]) - 21600 + int(yy[2])):
        return [f"release/version: VERSION {ver.get('VERSION')!r} is not YY.BUILD with BUILD {now!r} = 1000 * YY - 21600 + its second part: every build raises both"]
    if not (was.isdigit() and now.isdigit() and int(now) > int(was)):
        return [f"release/version's BUILD {now!r} is not above the installed app's {was!r} (release/installed): no device would take the package as an update"]
    bad = [f"{k} is {real.get(k)!r} in own_name.blood and {v!r} in the installed app (release/installed)" for k, v in rec.items() if real.get(k) != v]
    return bad + [f"release/installed has no {k}" for k in SIX + PHONE if k not in rec]


def check(ws):
    """--check WORKSPACE: the names in the workspace's own app/core/own_name.blood against its kind (the file `kind`). 1: a test workspace has a
    real name, or a release one a trial name, or a line is missing or there twice. 2: it cannot be read. A test workspace with the installed app's
    names passes only if it was made with VB_OVER_INSTALLED=yes (the file `over-installed`) AND the check is run with it: then it says so in capitals."""
    try:
        kind = (ws / "kind").read_text().strip(); over = (ws / "over-installed").read_text().strip() == "yes"; t = (ws / "app/core/own_name.blood").read_text()
    except OSError as e:
        print(f"names: {ws} cannot be read: {e}"); return 2
    if kind not in ("test", "release"): print(f"names: {ws}/kind says {kind!r}"); return 2
    real = dict(re.findall(LINE, TREE.read_text()))
    saved = {k: os.environ.pop(k, None) for k in ("VB_KIND", "VB_OVER_INSTALLED", "VB_FOR", "REPLACES_RELEASED", "VB_TRIAL", "VB_DRY_RUN")}
    # The trial set the workspace was made as (the file `trial`; one made before there were two has none and is "screens"), whatever is set now.
    word = (ws / "trial").read_text().strip() if (ws / "trial").is_file() else "screens"
    if word not in TRIALS: print(f"names: {ws}/trial says {word!r}"); return 2
    every = {}          # with nothing else in the environment: the derived ones, of each trial set
    for w in TRIALS:
        os.environ["VB_TRIAL"] = w; every[w] = names()
    del os.environ["VB_TRIAL"]
    trial = every[word]
    for k, v in saved.items():
        if v is not None: os.environ[k] = v
    keys = [k for k in SIX + PHONE + SAME if k in real]
    got, bad = {}, installed()
    for k in keys:
        lines = re.findall(rf'(?m)^pub const {k}: str = "(.*)"$', t)
        if len(lines) != 1: bad.append(f"{k} is there {len(lines)} times")
        else: got[k] = lines[0]
        if k in SAME: continue
        if real[k] == trial[k]: bad.append(f"the trial {k} is the real one: the rule derives nothing for it")
    win = ws / "app/core/keys_win.blood"
    if win.exists() and "ID" in got:
        w = win.read_text(); mine = windows_keys(got)
        for k, v in mine.items():
            if v in RELEASED_WINDOWS: bad.append(f"{k} = {v} is the released app's")
        sets = [v for n in [real, *every.values()] for v in windows_keys(n).values()]
        if len(set(sets)) != len(sets): bad.append("two of the name sets (release, trials) share a key in Windows' store")
        if w.count('Names { device: "$id device key v1", identity: "$id identity key v1"') != 1 or "{ Names.of(app.own_name.ID, folder) }" not in w: bad.append("keys_win.blood does not make its keys' names of the app's id")
    # A dry run is one only where it was made as one and is asked about as one; anywhere else its names are a trial's in a release build, and red.
    dry = kind == "release" and word == "upgrade" and (ws / "dry-run").is_file() and (ws / "dry-run").read_text().strip() == "yes" and saved["VB_DRY_RUN"] == "yes"
    over_it = kind == "test" and over and saved["VB_OVER_INSTALLED"] == "yes"
    for k, v in got.items():
        if k in SAME:
            if v != (trial if dry or kind == "test" and not over_it else real)[k]: bad.append(f"{k} is {v}")
            continue
        if dry or kind == "test" and not over_it:
            if v == real[k]: bad.append(f"a {'dry run' if dry else 'test build'} has the real {k} = {v}" + (" (made with VB_OVER_INSTALLED=yes; the check was not)" if over else ""))
            elif v != trial[k]: bad.append(f"a test build's {k} = {v} is not the derived {trial[k]}")
        elif any(v == e[k] for e in every.values()): bad.append(f"a build over the installed app has the trial {k} = {v}" if over_it else f"a release build has the trial {k} = {v}")
        elif over_it and v != real[k]: bad.append(f"a build over the installed app has {k} = {v}, not its {real[k]}")
    said = re.findall(r'(?m)^pub const CAPTURE: str = "(.*)"$', t)
    if said != [capture()]: bad.append(f"CAPTURE is {said}, and release/capture says {capture()!r} for this build")
    said = re.findall(r'(?m)^pub const LOOK: str = "(.*)"$', t)
    if said != [look()]: bad.append(f"LOOK is {said}, and this build's is {look()!r}")
    for b in bad: print(f"names: {ws}: {b}")
    if over_it and not bad: print(f"names: {ws}: A TEST BUILD UNDER THE INSTALLED APP'S NAMES (VB_OVER_INSTALLED=yes): IT GOES OVER THAT APP'S VAULT AND KEYS")
    if dry and not bad: print(f"names: {ws}: A DRY RUN OF THE RELEASE KIND UNDER THE REHEARSAL'S NAMES: FOR MADE-UP VAULTS ALONE")
    return 1 if bad else 0


def main(a):
    if a[:1] == ["--say"] and len(a) == 2:
        n = names("macos" if a[1] == "TEAM" else None, a[1]); n.update(windows_keys(n))
        if a[1] not in n: sys.exit(f"names: own_name.blood does not say {a[1]}")
        print(n[a[1]]); return
    if a[:1] == ["--check"] and len(a) == 2: sys.exit(check(Path(a[1])))
    if a == ["--installed"]:
        bad = installed()
        for b in bad: print(f"names: {b}")
        sys.exit(1 if bad else 0)
    if a == ["--all"]:
        n = names(); n.update(windows_keys(n))
        for k, v in n.items(): print(f"{k}={v}")
        return
    if len(a) != 1: sys.exit(__doc__)
    app = Path(a[0])
    ver = dict(l.split("=", 1) for l in (root / "release/version").read_text().splitlines() if re.match(r"[A-Z]+=", l))
    reviewed = os.environ.get("VB_KIND") == "release" and os.environ.get("VULTI_REVIEWED") == "yes"
    (app / "core/build_version.blood").write_text(
        "// Made by release/names.py from release/version: the one place for both.\nnamespace app.build_kind\n\n"
        f'pub const VERSION: str = "{ver["VERSION"]}"\npub const BUILD: str = "{ver["BUILD"]}"\n'
        "/// What stands behind the version where an app says it: nothing once the owner has said VULTI_REVIEWED=yes for a release build.\n"
        f'pub const SAID: str = "{"" if reviewed else ", an experiment"}"\n')
    n = names()
    p = app / "core/own_name.blood"; t = p.read_text()
    there = dict(re.findall(LINE, t))
    for k in there:
        if k not in n: sys.exit(f"names: the workspace's own_name.blood has {k}, which the tree's has not")
        t, c = re.subn(rf'(?m)^pub const {k}: str = ".*"$', lambda m: f'pub const {k}: str = "{n[k]}"', t)
        if c != 1: sys.exit(f"names: own_name.blood has {c} lines for {k}")
    p.write_text(t)


if __name__ == "__main__": main(sys.argv[1:])
