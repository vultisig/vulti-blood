#!/usr/bin/env python3
"""release/names.py    every name an installed app is found by, for the kind of build this is. THE one function for it.

  names.py APP-FOLDER     writes them into a workspace's app/core/own_name.blood, and app/core/build_version.blood from release/version
  names.py --say KEY      prints one (NAME ID SHARED SAFARI ACCOUNTS HOST TEAM PHONE_ID PHONE_GROUP PHONE_SHARED PHONE_KEYS STORE_IDS PICTURED)
  names.py --all          prints all of them, KEY=value
  names.py --check WS     holds a workspace's names against its kind: exit 1 when a test build has a real name or a release build a trial one

The release names are the constants of blood/ui_app/core/own_name.blood, and nowhere else. Which a build gets:
  release   VB_KIND=release; or VB_NAMES=release; or any build for an iPhone (VB_FOR=ios: it runs under the app's own id, over the vault and keys
            that are there, as the Mac's commit 4bccc3d4 made it after the phone's fault; the simulator has its own container)
            the tree's names. TEAM from VULTI_TEAM, STORE_IDS from VULTI_CHROME_ID and VULTI_EDGE_ID (or "-"): no default.
            With REPLACES_RELEASED=yes (decision 74, the owner's alone): NAME, ID, HOST from VULTI_APP_NAME, VULTI_BUNDLE_ID, VULTI_HOST_NAME.
  trial     every other build. Derived from the release names, so that a test can never touch an installed app's folder or keys:
            "<NAME> Screens", "<ID>.screens" and what is made of the id, "….screens.host". The phone's names stay (a simulator's app has
            its own container), as do TEAM and PICTURED."""
import os, re, subprocess, sys
from pathlib import Path

root = Path(__file__).resolve().parents[1]
TREE = root / "blood/ui_app/core/own_name.blood"
LINE = r'(?m)^pub const (\w+): str = "(.*)"$'


def env(name, what):
    r = subprocess.run(["sh", "-c", f'vb_root="$1"; . "$1/release/lib.sh"; vb_id {name} "" "$2"', "sh", str(root), what], capture_output=True, text=True)
    if r.returncode: sys.exit(r.stderr.strip() or f"release: {name}")
    return r.stdout.strip()


def names(platform=None, only=None):
    """`only`: the one name asked for; what it does not need of the environment is then not asked."""
    n = dict(re.findall(LINE, TREE.read_text()))
    for k in ("NAME", "ID", "SHARED", "SAFARI", "ACCOUNTS", "HOST"):
        if k not in n: sys.exit(f"names: own_name.blood does not say {k}")
    release = os.environ.get("VB_KIND", "test") == "release"
    if not release and os.environ.get("VB_NAMES") != "release" and os.environ.get("VB_FOR") != "ios":
        ident = n["ID"] + ".screens"; name = n["NAME"] + " Screens"
        if not n["HOST"].endswith(".host"): sys.exit("names: HOST does not end in .host")
        n.update(NAME=name, ID=ident, SHARED=ident + ".shared", SAFARI=ident + ".safari", ACCOUNTS="/Users/Shared/" + name, HOST=n["HOST"][:-5] + ".screens.host")
        return n
    n["PICTURED"] = ""
    if not release: return n     # the release names in a test build (VB_NAMES=release, an iPhone): the lab's team, no store
    if os.environ.get("REPLACES_RELEASED") == "yes":
        name, ident, host = env("VULTI_APP_NAME", "the name people see"), env("VULTI_BUNDLE_ID", "the app's identifier"), env("VULTI_HOST_NAME", "the browsers' native messaging host")
        for v in (name, ident, host):
            if re.search(r'["\\$\n]', v): sys.exit(f"release: {v!r} cannot be a name")
        n.update(NAME=name, ID=ident, SHARED=ident + ".shared", SAFARI=ident + ".safari", ACCOUNTS="/Users/Shared/" + name, HOST=host)
        if "PHONE_ID" in n: n.update(PHONE_ID=ident, PHONE_GROUP=f"group.{ident}.shared", PHONE_SHARED=ident + ".shared", PHONE_KEYS=ident)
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


SIX = ("NAME", "ID", "SHARED", "SAFARI", "ACCOUNTS", "HOST")


def check(ws):
    """--check WORKSPACE: the six names in the workspace's own app/core/own_name.blood against its kind (the file `kind`) and what it was made for
    (the file `for`). 1: a test workspace has a real name, or a release one a trial name, or a line is missing or there twice. 2: it cannot be read.
    An iPhone's test workspace has the real names on purpose (the app runs under its own id): said in a line, and only when it was made for ios."""
    try:
        kind = (ws / "kind").read_text().strip(); made_for = (ws / "for").read_text().strip(); t = (ws / "app/core/own_name.blood").read_text()
    except OSError as e:
        print(f"names: {ws} cannot be read: {e}"); return 2
    if kind not in ("test", "release"): print(f"names: {ws}/kind says {kind!r}"); return 2
    got, bad = {}, []
    for k in SIX:
        lines = re.findall(rf'(?m)^pub const {k}: str = "(.*)"$', t)
        if len(lines) != 1: bad.append(f"{k} is there {len(lines)} times")
        else: got[k] = lines[0]
    real = dict(re.findall(LINE, TREE.read_text()))
    saved = {k: os.environ.pop(k, None) for k in ("VB_KIND", "VB_NAMES", "VB_FOR", "REPLACES_RELEASED")}
    trial = names()     # with nothing in the environment: the derived ones
    for k, v in saved.items():
        if v is not None: os.environ[k] = v
    for k in SIX:
        if real[k] == trial[k]: bad.append(f"the trial {k} is the real one: the rule derives nothing for it")
    ios = made_for == "ios"
    for k, v in got.items():
        if kind == "test" and not ios and v == real[k]: bad.append(f"a test build has the real {k} = {v}")
        if kind == "test" and not ios and v != trial[k]: bad.append(f"a test build's {k} = {v} is not the derived {trial[k]}")
        if (kind == "release" or ios) and v == trial[k]: bad.append(f"a {kind} build made for {made_for} has the trial {k} = {v}")
        if ios and kind == "test" and v != real[k]: bad.append(f"an iPhone's build has {k} = {v}, not the installed app's {real[k]}")
    for b in bad: print(f"names: {ws}: {b}")
    if ios and kind == "test" and not bad: print("iOS: a test build under the installed app's names")
    return 1 if bad else 0


def main(a):
    if a[:1] == ["--say"] and len(a) == 2:
        n = names("macos" if a[1] == "TEAM" else None, a[1])
        if a[1] not in n: sys.exit(f"names: own_name.blood does not say {a[1]}")
        print(n[a[1]]); return
    if a[:1] == ["--check"] and len(a) == 2: sys.exit(check(Path(a[1])))
    if a == ["--all"]:
        for k, v in names().items(): print(f"{k}={v}")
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
