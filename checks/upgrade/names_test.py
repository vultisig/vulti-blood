#!/usr/bin/env python3
"""names_test.py CLONE: release/released-names, its check, the rehearsal's names and scratch.py, with a clone of vultisig/vulti that has v26.9. Each broken copy has to be seen."""
import os, re, shutil, subprocess, sys, tempfile
from pathlib import Path
root = Path(__file__).resolve().parents[2]; clone = Path(sys.argv[1]).resolve(); tmp = Path(tempfile.mkdtemp()); bad = 0
env = {**os.environ, "GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@t", "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@t"}


def ok(what, good):
    global bad
    bad += not good; print("ok   " if good else "WRONG", what, flush=True)


def run(*a, tree=root, **e): return subprocess.run([sys.executable, *map(str, a)], capture_output=True, text=True, cwd=tree, env={**env, **e})


def tree(change=None):
    """A copy of what the two scripts need, one thing of it changed."""
    t = Path(tempfile.mkdtemp(dir=tmp))
    for p in ("release", "checks/upgrade"): shutil.copytree(root / p, t / p, ignore=shutil.ignore_patterns("__pycache__"))
    (t / "blood/ui_app/core").mkdir(parents=True); shutil.copy(root / "blood/ui_app/core/own_name.blood", t / "blood/ui_app/core")
    if change:
        path, old, new = change; f = t / path; s = f.read_text(); assert s.count(old) == 1, (path, old, s.count(old)); f.write_text(s.replace(old, new))
    return t


def other(path, old, new):
    """The released app with one thing changed, under its tag."""
    c = Path(tempfile.mkdtemp(dir=tmp)) / "c"
    subprocess.run(["git", "clone", "-q", "--shared", "--no-checkout", str(clone), str(c)], check=True, env=env)
    git = lambda *a, **k: subprocess.run(["git", "-C", str(c), *a], check=True, capture_output=True, text=True, env=env, **k).stdout.strip()
    s = git("show", f"v26.9:{path}"); assert s.count(old) == 1, (path, old, s.count(old))
    git("read-tree", "v26.9"); blob = git("hash-object", "-w", "--stdin", input=s.replace(old, new) + "\n"); git("update-index", "--cacheinfo", f"100644,{blob},{path}")
    git("tag", "-f", "v26.9", git("commit-tree", git("write-tree"), "-m", "x")); return c


r = run("release/released.py", "--check", clone); ok(f"the record is what v26.9 has: {r.stdout.strip()}", r.returncode == 0)
new = tmp / "good"; r = run("checks/upgrade/scratch.py", clone, new, "--number", 1000009); ok(f"the scratch app is made: {(r.stdout or r.stderr).strip().splitlines()[-1][-150:]}", r.returncode == 0)
names = dict(l.split("=", 1) for l in run("release/names.py", "--all", VB_TRIAL="upgrade", VB_KIND="test").stdout.splitlines())
swift = (new / "apple/Shared/Core/MacShared.swift").read_text(); group = (new / "apple/Mac/Info.plist").read_text()
ok("on a Mac the two look for one group, one group service and one key service, and the last two are not the id's",
   f'keychainService = "{names["SHARED"]}"' in swift and f'appService = "{names["KEYS"]}"' in swift and group.count(f"<string>$(AppIdentifierPrefix){names['SHARED']}</string>") == 2 and names["KEYS"] != names["ID"] and names["SHARED"] != names["ID"] + ".shared")
take = dict(REPLACES_RELEASED="yes", VB_KIND="release", VULTI_APP_NAME="Vulti", VULTI_BUNDLE_ID="org.vulti.app", VULTI_HOST_NAME="com.vulti.host", VULTI_TEAM="5BP27CHH4Y", VULTI_CHROME_ID="-", VULTI_EDGE_ID="-", VB_FOR="macos")
real = dict(l.split("=", 1) for l in run("release/names.py", "--all", **take).stdout.splitlines())
ok("a build in the released app's place looks for the Mac's own names", (real.get("SHARED"), real.get("KEYS"), real.get("PHONE_SHARED")) == ("org.vulti.shared", "org.vulti.mac", "org.vulti.app.shared"))
r = run("release/names.py", "--all", **{**take, "VULTI_BUNDLE_ID": "org.vulti.other"}); ok("and under another id it is not made", r.returncode != 0 and "not the released app's" in r.stderr)
for w in ("linux", "windows"): r = run("release/names.py", "--all", **{**take, "VB_FOR": w}); ok(f"nor for {w}, which reads nothing of the released app's yet", r.returncode != 0 and "no " + w in r.stderr)
ok("no other build has one of the released app's names", not any(re.search(r"org\.vulti\.(app|mac|shared)\b|com\.vulti\.host$", v) for w in ("screens", "try", "upgrade") for v in run("release/names.py", "--all", VB_TRIAL=w, VB_KIND="test").stdout.splitlines()))

# An item that names no group goes into the first of the app's key groups: the same one in the released app, in a build in its place and in its rehearsal.
import plistlib; sys.path.insert(0, str(root / "release")); import mac
theirs = plistlib.loads(subprocess.run(["git", "-C", str(clone), "show", "v26.9:apple/Mac/Vulti.entitlements"], capture_output=True, check=True).stdout)
for what, n in (("in the released app's place", real), ("in the rehearsal", names)):
    want = [g.replace("$(AppIdentifierPrefix)", "T.").replace("org.vulti.shared", n["SHARED"]) for g in theirs["keychain-access-groups"]]; have = mac.entitlements({**n, "TEAM": "T"}, True)["VultiApp"]["keychain-access-groups"]
    ok(f"{what} the key groups are 26.9's, in its order: {have}", have == want)

# The dry run of the release kind: what it is called, and that it is one only where all three words say so.
dry = dict(VB_KIND="release", VB_TRIAL="upgrade", VB_DRY_RUN="yes")
r = run("release/names.py", "--all", **dry); ok("the dry run of the release kind has the rehearsal's names, no other, and the gold of the build that it tries", names["LOOK"] == "red" and r.returncode == 0 and dict(l.split("=", 1) for l in r.stdout.splitlines()) == {**names, "PICTURED": "", "LOOK": "gold"})
for what, e in (("a test build", {**dry, "VB_KIND": "test"}), ("another trial", {**dry, "VB_TRIAL": "screens"}), ("the released app's place", {**take, **dry})): r = run("release/names.py", "--say", "ID", **e); ok(f"there is none for {what}", r.returncode != 0 and "VB_DRY_RUN" in r.stderr)
r = run("release/names.py", "--say", "ID", VB_KIND="release", VB_TRIAL="upgrade"); ok("a release build without the word keeps its own name", r.stdout.strip() == "org.vulti.blood")
def made(kind, e, said):
    """A workspace as blood/ui_app/workspace.sh leaves it, as far as --check reads it, and what --check says of it with `said` set."""
    w = Path(tempfile.mkdtemp(dir=tmp)); (w / "app/core").mkdir(parents=True); shutil.copy(root / "blood/ui_app/core/own_name.blood", w / "app/core")
    a = run("release/names.py", w / "app", **{**e, **({"VULTI_TEAM": "AAAAAAAAAA", "VULTI_CHROME_ID": "-", "VULTI_EDGE_ID": "-"} if kind == "release" else {})}); assert not a.returncode, a.stderr
    for f, t in (("kind", kind), ("over-installed", "no"), ("trial", e.get("VB_TRIAL", "screens")), ("dry-run", e.get("VB_DRY_RUN", "no"))): (w / f).write_text(t + "\n")
    return run("release/names.py", "--check", w, **said)
r = made("release", dry, dry); ok(f"its workspace is told as one: {r.stdout.strip()[-90:]}", r.returncode == 0 and "DRY RUN" in r.stdout)
r = made("release", dry, {"VB_KIND": "release"}); ok("and is red where nobody asks for one", r.returncode == 1 and "trial" in r.stdout)
r = made("release", {"VB_KIND": "release"}, dry); said = r.stdout.strip().splitlines(); ok(f"a release build is none: asked about as one it is red, for its look alone ({said[-1][-60:] if said else ''})", r.returncode == 1 and len(said) == 1 and "LOOK is ['red']" in said[0] and "DRY RUN" not in r.stdout)
r = made("release", {"VB_KIND": "release"}, {"VB_KIND": "release"}); ok("and as what it is it is green", r.returncode == 0 and not r.stdout.strip())

print("broken copies")
for what, change, script in (
        ("the record: the Mac's key service made of its id", ("release/released-names", "\torg.vulti.mac", "\torg.vulti.app"), "check"),
        ("the record: a line is gone", ("release/released-names", 'KEYS\tapple/Shared/Core/MacShared.swift\tstatic let appService = "(.*)"\torg.vulti.mac\n', ""), "check"),
        ("the rule: two of the Mac's names become one", ("release/released.py", 'SCRATCH_ID + ".mackeys"', "SCRATCH_ID"), "check"),
        ("the scratch app keeps the folder", ("checks/upgrade/scratch.py", 'f\'base.appendingPathComponent("{NAME}", isDirectory: true)\'', "'base.appendingPathComponent(\"Vulti\", isDirectory: true)'"), "make"),
        ("a helper of the scratch app talks to the installed one", ("checks/upgrade/scratch.py", 'f\'support.appendingPathComponent("{NAME}/agent.sock")\'', "'support.appendingPathComponent(\"Vulti/agent.sock\")'"), "make"),
        ("the rule forgets the Bonjour type", ("release/released.py", ', (r"_vulti\\._tcp\\b", "_vultiupgrade._tcp")', ""), "make")):
    t = tree(change); r = run("release/released.py", "--check", clone, tree=t) if script == "check" else run("checks/upgrade/scratch.py", clone, t / "new", tree=t)
    ok(f"{what}: seen ({(r.stdout + r.stderr).strip().splitlines()[-1][:150]})", r.returncode != 0)
for what, change in (("a released app with a name that nobody wrote down", ("apple/Shared/Core/Wire.swift", 'static let serviceType = "_vulti._tcp"', 'static let serviceType = "_vulti._tcp"\n    static let more = "org.vulti.more"')),
                     ("a released app whose AutoFill names another group", ("apple/Shared/Core/MacShared.swift", 'static let keychainService = "org.vulti.shared"', 'static let keychainService = "org.vulti.app.shared"'))):
    r = run("release/released.py", "--check", other(*change)); ok(f"{what}: seen ({r.stdout.strip().splitlines()[-1][:150] if r.stdout else r.stderr[-200:]})", r.returncode != 0)
shutil.rmtree(tmp); print("WRONG" if bad else "all of it", bad or ""); sys.exit(bad > 0)
