#!/usr/bin/env python3
"""scratch.py CLONE NEW [--tag v26.9] [--number N]: the released app's sources at its tag, in the new folder NEW, as "Vulti Upgrade Test", org.vulti.blood.upgrade.

For the rehearsal of the update (decision 102). Nothing is changed but names, and the build number if one is given: the way back on a phone is this same app with a
number above Blood's. CLONE (vultisig/vulti with its tags) is only read. The names are made by release/released.py's one rule, by which release/names.py makes those of
the Blood app that goes over it (VB_TRIAL=upgrade), so that the two cannot differ.

It stops if a file has another count of names than COUNTS says, or if a name of the released app is left anywhere that is built: then the copy could touch the
installed app's vault or keys. The Java and Swift module names stay (com.vulti.app is the code's package): no vault is found by them."""
import argparse, io, re, subprocess, sys, tarfile
from pathlib import Path
sys.dont_write_bytecode = True
root = Path(__file__).resolve().parents[2]; sys.path.insert(0, str(root / "release"))
import released

a = argparse.ArgumentParser(); a.add_argument("clone"); a.add_argument("new"); a.add_argument("--tag", default="v26.9"); a.add_argument("--number", type=int); a = a.parse_args()
new = Path(a.new)
if new.exists(): sys.exit(f"scratch: {new} is there already")
if a.tag == "v26.9" and released.check(a.clone): sys.exit("scratch: release/released-names is not what that tag has")
tar = subprocess.run(["git", "-C", a.clone, "archive", a.tag], capture_output=True)
if tar.returncode: sys.exit(tar.stderr.decode())
new.mkdir(parents=True); tarfile.open(fileobj=io.BytesIO(tar.stdout)).extractall(new, filter="data")

NAME = released.SCRATCH_NAME
# Where a name has to be changed by hand, for it is a word like any other: the file, what is there, what is to be, how often.
WORDS = [
    ("apple/Shared/Core/Storage.swift", 'base.appendingPathComponent("Vulti", isDirectory: true)', f'base.appendingPathComponent("{NAME}", isDirectory: true)', 1),
    # The two helpers find the app by its folder: under the released one's they would talk to the installed app.
    ("apple/MCP/main.swift", 'support.appendingPathComponent("Vulti/agent.sock")', f'support.appendingPathComponent("{NAME}/agent.sock")', 1),
    ("apple/NativeHost/main.swift", 'support.appendingPathComponent("Vulti/browser.sock")', f'support.appendingPathComponent("{NAME}/browser.sock")', 1),
    ("apple/project.yml", "        CFBundleDisplayName: Vulti\n", f"        CFBundleDisplayName: {NAME}\n", 7),
    ("android/vault/src/main/AndroidManifest.xml", 'android:label="Vulti"', f'android:label="{NAME}"', 4),
    ("android/watch/src/main/AndroidManifest.xml", 'android:label="Vulti"', f'android:label="{NAME}"', 1),
]
PLISTS = ["AutoFill", "Mac", "MacAutoFill", "Phone", "SafariExtension", "ShareAction", "Watch"]
WORDS += [(f"apple/{p}/Info.plist", "<key>CFBundleDisplayName</key>\n\t<string>Vulti</string>", f"<key>CFBundleDisplayName</key>\n\t<string>{NAME}</string>", 1) for p in PLISTS]
if a.number is not None:
    n = str(a.number)
    WORDS += [("apple/project.yml", 'CURRENT_PROJECT_VERSION: "9"', f'CURRENT_PROJECT_VERSION: "{n}"', 1), ("apple/Vulti.xcodeproj/project.pbxproj", "CURRENT_PROJECT_VERSION = 9;", f"CURRENT_PROJECT_VERSION = {n};", 2),
              ("android/vault/build.gradle.kts", "versionCode = 9\n", f"versionCode = {n}\n", 1)]
# What is built, and by the rule: every text in these that has one of the names.
BUILT = ["apple", "android", "extension"]
LEFT = r"org\.vulti\.(?!blood\.upgrade\b|net\b|phone\b|harness\b|otpauth\b)|(?<!org\.vulti\.)group\.org\.vulti\.(?!blood\.upgrade\b|shared\b)|com\.vulti\.host\b|_vulti\._tcp\b|/Users/Shared/Vulti\b(?! Upgrade)|PathComponent\(\"Vulti[\"/]"
NOT = ("README.md", "/Harness/", "/engine-test/", "/src/test/", "/src/debug/")


def texts():
    for d in BUILT:
        for p in sorted((new / d).rglob("*")):
            if not p.is_file() or p.is_symlink(): continue
            try: yield p, p.read_bytes().decode()
            except UnicodeDecodeError: continue


changed = {}
for p, t in texts():
    u = released.scratch(t)
    if u != t:
        changed[str(p.relative_to(new))] = sum(x != y for x, y in zip(t.splitlines(), u.splitlines())); p.write_text(u)
for path, old, to, times in WORDS:
    p = new / path; t = p.read_text()
    if t.count(old) != times: sys.exit(f"scratch: {path} has {old!r} {t.count(old)} times, not {times}")
    p.write_text(t.replace(old, to)); changed[path] = changed.get(path, 0) + times
left = [f"{p.relative_to(new)}: {m.group(0)} in {l.strip()[:120]}" for p, t in texts() if not any(x in "/" + str(p.relative_to(new)) for x in NOT) for l in t.splitlines() if (m := re.search(LEFT, l))]
if left: sys.exit("scratch: names of the released app are left:\n  " + "\n  ".join(left))
# What finds the vault and the keys, once more and from the outcome: as the Blood app will look for them.
want = released.rehearsed()
for k, f in released.lines().items():
    if k == "TAG": continue
    path, around, _ = f; got = re.findall(around, (new / path).read_text())
    if got != [want[k]]: sys.exit(f"scratch: {k} is {got} in {path}, and the Blood app looks for {want[k]}")
for path in sorted(changed): print(f"  {changed[path]:3} {path}")
print(f"{new}: {a.tag} as {NAME}, {released.SCRATCH_ID}{'' if a.number is None else ', number ' + str(a.number)}; {len(changed)} files, {sum(changed.values())} lines; {len(want)} names as the Blood app looks for them")
