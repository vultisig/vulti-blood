#!/usr/bin/env python3
"""phone_names_test.py NEWFOLDER     the iPhone's names, without a Mac: the phone's workspace and its project, once with the installed app's names and once with those of
the rehearsal of the update (VB_TRIAL=upgrade), and the gate of each (ios/lab/check-package.py) with every broken copy of ios/lab/test-update.py.
What blood/ui_app/workspace.sh needs (BLOOD_SRC, BLOOD_STD_STORE), and VULTI, a checkout of vultisig/vulti at v26.9. Nothing is compiled: the library is a stand-in
that holds the one thing the gate looks for in it, and XcodeGen is not run. That it builds, and is signed so, only a Mac says."""
import os, plistlib, re, subprocess, sys
from pathlib import Path
root = Path(__file__).resolve().parents[2]; out = Path(sys.argv[1]); out.mkdir(); out = out.resolve(); bad = 0
(out / "bin").mkdir(); (out / "bin/xcodegen").write_text("#!/bin/sh\nexit 0\n"); (out / "bin/xcodegen").chmod(0o755)


def ok(what, good):
    global bad
    bad += not good; print("ok   " if good else "WRONG", what, flush=True)


def run(e, *a): return subprocess.run([str(x) for x in a], capture_output=True, text=True, env=e)


SETS = {"installed": dict(VB_OVER_INSTALLED="yes"), "upgrade": dict(VB_TRIAL="upgrade", VB_NO_WATCH="yes")}      # the names alone are looked at, and no watch app is at hand here
env = {k: v for k, v in os.environ.items() if k not in ("VB_KIND", "VB_TRIAL", "VB_OVER_INSTALLED", "REPLACES_RELEASED", "VB_APP_ID", "VB_TEAM", "VULTI_WATCH")}
env.update(VB_KIND="test", VB_ENCLAVE="1", PATH=f"{out}/bin:{os.environ['PATH']}")
text = {}
for which, more in SETS.items():
    e = {**env, **more}; stage = out / which
    r = run({**e, "VB_PROJECT_ONLY": "1"}, "sh", root / "ios/lab/project.sh", stage); ok(f"{which}: the project's files {r.stderr[-600:]}", r.returncode == 0)
    r = run(e, "sh", root / "ios/ui_shell/workspace.sh", stage / "phone"); ok(f"{which}: the workspace, held to its names as it is made {(r.stderr[-600:] if r.returncode else str())}", r.returncode == 0)
    n = dict(l.split("=", 1) for l in run(e, sys.executable, root / "release/names.py", "--all").stdout.splitlines())
    own = (stage / "phone/app/core/own_name.blood").read_text()
    # as ios/ext/lib.sh makes the extensions' of it
    ext = stage / "ioext/work/lib/ws/app/core"; ext.mkdir(parents=True); (ext / "own_name.blood").write_text(re.sub(r'(?m)^pub const SHARED: str = ".*"$', f'pub const SHARED: str = "{n["PHONE_SHARED"]}"', own))
    (stage / "phone/libapp.a").write_bytes(f"{n['TEAM']}.{n['PHONE_SHARED']}\0".encode())
    r = run(e, sys.executable, root / "ios/lab/test-update.py", stage); ok(f"{which}: {(r.stdout or r.stderr).strip().splitlines()[-1][-170:]}", r.returncode == 0)
    files = [p for p in (stage / "xcode").iterdir() if p.suffix in (".plist", ".entitlements", ".yml")]
    text[which] = {p.name: p.read_text() for p in files} | {"main.blood": (stage / "phone/app/main.blood").read_text(), "own_name.blood": "\n".join(re.findall(r'(?m)^pub const .*$', own))}
    info = plistlib.loads((stage / "xcode/Info.plist").read_bytes()); ok(f"{which}: folder {info['VultiFolder']}, group {info['VultiAppGroup']}, {info['NSBonjourServices'][0]}", (info["VultiFolder"], info["VultiAppGroup"], info["NSBonjourServices"][0]) == (n["NAME"], n["PHONE_GROUP"], n["SERVICE"]))
ok(f"the installed app's project is as it lies in ios/lab ({len(text['installed']) - 2} files)", all((root / "ios/lab" / f).read_text() == t for f, t in text["installed"].items() if not f.endswith(".blood")))
left = [(f, m) for f, t in text["upgrade"].items() for m in re.findall(r"(?:org|com)\.vulti\.[A-Za-z0-9.-]+|Vulti Blood|_vulti\._tcp", t) if not re.match(r"(org|com)\.vulti\.blood\.upgrade\b", m)]
left = [x for x in left if x not in (("own_name.blood", "org.vulti.blood.restoremac"),)]
ok(f"the rehearsal's has no name of the installed or of the released app {left[:6] or ''}", not left)
# A rehearsal told to be over the installed app, and the other way round.
for which, other in (("installed", "upgrade"), ("upgrade", "installed")):
    r = run({**env, **SETS[other]}, sys.executable, root / "ios/lab/check-package.py", out / which); ok(f"the {which} one is refused as the {other} one ({r.stderr.strip().splitlines()[-1][:80]})", r.returncode != 0)
r = run(env, sys.executable, root / "ios/lab/check-package.py", out / "upgrade"); ok("and neither without a word which it is", r.returncode != 0)

# in_place.py over a phone that is a folder here: what it asks of devicectl is as its help says; that iOS gives it, only a phone shows.
phone = out / "a phone"; own, group = phone / "appDataContainer/org.vulti.blood.upgrade/Library/Application Support/Vulti Upgrade Test", phone / "appGroupDataContainer/group.org.vulti.blood.upgrade.shared"
for lays in ("itself", "inside"):
    (out / "bin/xcrun").write_text(f"""#!{sys.executable}
import shutil, sys
from pathlib import Path
a = sys.argv[1:]; assert a[:3] == ["devicectl", "device", "copy"], a
o = dict(zip(a[4::2], a[5::2])); assert o["--device"] == "D"; at = Path({str(phone)!r}) / o["--domain-type"] / o["--domain-identifier"]
if a[3] == "from":
    s = at / o["--source"].strip("/"); d = Path(o["--destination"]); shutil.copytree(s, d / s.name if {lays!r} == "inside" and o["--source"] != "/" else d, dirs_exist_ok=True)
else:
    s = Path(o["--source"]); d = at / o["--destination"].strip("/"); assert o["--remove-existing-content"] == "true"
    if d.is_dir(): shutil.rmtree(d)
    (shutil.copytree if s.is_dir() else shutil.copyfile)(s, d)
"""); (out / "bin/xcrun").chmod(0o755)
    for p in (phone, out / "snaps"): subprocess.run(["rm", "-rf", str(p)], check=True)
    for d in (own / "homes/0/slots", group / "homes/0", group / "Library/Caches"): d.mkdir(parents=True)
    for n in range(4): (own / f"homes/0/slots/{n}").write_bytes(bytes([n]) * 64)
    (group / "homes/0/vault.bin").write_bytes(b"v" * 90); (group / "Library/Caches/x").write_text("iOS's")
    e = {**env, "SNAPS": str(out / "snaps")}; do = lambda *a: run(e, sys.executable, root / "checks/upgrade/in_place.py", *a)
    r = do("--phone", "D", "snap", "released"); ok(f"a phone's folders fetched, {lays}: {r.stdout.strip()}{r.stderr[-300:]}", "own 4 files, group 1 files" in r.stdout)
    (own / "homes/0/slots/2").write_bytes(b"n" * 64); (group / "homes/0/had-vault").write_text(""); do("--phone", "D", "snap", "opened")
    r = do("told", "released", "opened"); ok("what an update wrote is told: one slot", "slots new, gone or with other bytes: 1" in r.stdout and "had-vault: new" in r.stdout)
    r = do("--phone", "D", "back", "released"); ok(f"and put back: {r.stdout.strip()[-110:]}{r.stderr[-300:]}", r.returncode == 0 and (own / "homes/0/slots/2").read_bytes() == bytes([2]) * 64 and (group / "Library/Caches/x").exists())
x = (out / "bin/xcrun").read_text(); (out / "bin/xcrun").write_text(x.replace("(shutil.copytree if", "0 and (shutil.copytree if")); r = do("--phone", "D", "back", "opened")
ok(f"a phone that takes nothing is seen ({r.stderr.strip()[:60]})", r.returncode != 0)
# The same script over a Mac's two folders, in a home made here. The group's has a link of macOS's own, which in a copy of it leads nowhere.
home = out / "a home"; own, group = home / "Library/Application Support/Vulti Upgrade Test", home / "Library/Group Containers/243DQ8379V.org.vulti.blood.upgrade.macgroup"
(own / "homes/0/slots").mkdir(parents=True); (own / "homes/0/slots/0a").write_bytes(b"s" * 64); (group / "homes/0").mkdir(parents=True); (group / "homes/0/vault.bin").write_bytes(b"v" * 90)
(group / "Library").mkdir(); (group / "Library/Application Scripts").symlink_to("../../../Application Scripts/of this group")
e = {**env, "HOME": str(home), "SNAPS": str(out / "snaps of a Mac")}; r = do("snap", "released"); ok(f"a Mac's folders: {r.stdout.strip()}{r.stderr[-300:]}", "own 1 files, group 1 files" in r.stdout)
(own / "homes/0/slots/0a").write_bytes(b"n" * 64); r = do("back", "released"); link = group / "Library/Application Scripts"
ok(f"put back, with the system's link in it: {r.stderr.strip()[-160:]}", r.returncode == 0 and (own / "homes/0/slots/0a").read_bytes() == b"s" * 64 and (group / "homes/0/vault.bin").read_bytes() == b"v" * 90 and link.is_symlink())
do("snap", "again"); r = do("told", "released", "again"); ok("and nothing is another", " 0 kinds of file written" in r.stdout)

print("WRONG" if bad else "all of it", bad or ""); sys.exit(bad > 0)
