#!/usr/bin/env python3
"""release/released.py --check CLONE     release/released-names against the sources of the released app: CLONE is a clone of vultisig/vulti with its tags, only read.

Red when a name is not where its line says, once, and the same; when two places of the released app that must agree do not (the Mac's group, as the app, its two
extensions and its entitlements name it); and when the Apple sources name something org.vulti.…, com.vulti.… or group.… that is neither a line's name nor in OTHERS.
names() gives the names to release/names.py; scratch() is the one rule that makes the rehearsal's of them, and checks/upgrade/scratch.py renames the released app by it."""
import re, subprocess, sys
from pathlib import Path

FILE = Path(__file__).resolve().parent / "released-names"
SCRATCH_ID, SCRATCH_NAME = "org.vulti.blood.upgrade", "Vulti Upgrade Test"
# What the sources name besides, and why no vault and no key is found by it.
OTHERS = {"org.vulti": "xcodegen's prefix, which every target's own id stands in for", "org.vulti.net": "the log's subsystem", "org.vulti.otpauth": "what the setup links' entry is called",
          "org.vulti.phone": "a comment", "group.org.vulti.shared": "a comment", "org.vulti.native-host": "a helper's signature", "org.vulti.mcp": "a helper's signature", "org.vulti.harness": "its tests", "com.vulti.host.json": "the file of the host's name"}
OF_THE_APP = (".autofill", ".share", ".safari", ".watch")     # the extensions' ids and the watch app's: the app's id and this


def lines():
    out = {}
    for l in FILE.read_text().splitlines():
        if not l or l.startswith("#"): continue
        f = l.split("\t")
        if f[0] in out or len(f) not in (2, 4): sys.exit(f"released: released-names: {l!r}")
        out[f[0]] = f[1:]
    return out


def names(): return {k: f[-1] for k, f in lines().items() if k != "TAG"}


def scratch(text):
    """The rehearsal's name for each of the released app's in `text`. Every place stays apart as it is there: the Mac's odd ones are as odd here."""
    for old, new in ((r"org\.vulti\.app\b", SCRATCH_ID), (r"org\.vulti\.shared\b", SCRATCH_ID + ".macgroup"), (r"org\.vulti\.mac\b", SCRATCH_ID + ".mackeys"),
                     (r"org\.vulti\.(native-host|mcp|otpauth)\b", SCRATCH_ID + r".\1"), (r"com\.vulti\.host\b", "com.vulti.blood.upgrade.host"), (r"_vulti\._tcp\b", "_vultiupgrade._tcp"),
                     (r"/Users/Shared/Vulti\b(?! )", "/Users/Shared/" + SCRATCH_NAME)):
        text = re.sub(old, new, text)
    return text


def rehearsed():
    n = {k: scratch(v) for k, v in names().items()}
    n["NAME"] = SCRATCH_NAME
    return n


def check(clone):
    all_, bad = lines(), []
    tag = all_.pop("TAG")[0]
    git = lambda *a: subprocess.run(["git", "-C", str(clone), *a], capture_output=True, text=True)
    at = lambda path: git("show", f"{tag}:{path}").stdout
    for k, (path, around, name) in all_.items():
        found = re.findall(around, at(path))
        if found != [name]: bad.append(f"{k}: {path} at {tag} says {found}, and released-names {name!r}")
    n = names()
    mac = "$(AppIdentifierPrefix)" + n["SHARED"]
    for path, key, want, times in (("apple/Mac/Info.plist", "VultiAppGroup", mac, 1), ("apple/Mac/Info.plist", "VultiSharedKeychainGroup", mac, 1), ("apple/MacAutoFill/Info.plist", "VultiAppGroup", mac, 1),
                                   ("apple/MacAutoFill/Info.plist", "VultiSharedKeychainGroup", mac, 1), ("apple/SafariExtension/Info.plist", "VultiAppGroup", mac, 1),
                                   ("apple/Phone/Info.plist", "VultiSharedKeychainGroup", "$(AppIdentifierPrefix)" + n["PHONE_SHARED"], 1)):
        got = re.findall(rf"<key>{key}</key>\s*<string>(.*)</string>", at(path))
        if got != [want] * times: bad.append(f"{path}: {key} is {got}, not {want}")
    known = set(n.values()) | set(OTHERS) | {n["ID"] + x for x in OF_THE_APP}
    seen = git("grep", "-ohE", r"(group\.)?(org|com)\.vulti(\.[A-Za-z0-9-]+)*", tag, "--", "apple", ":!apple/README.md", ":!apple/Harness", ":!apple/Vulti.xcodeproj").stdout.split()
    if len(seen) < 40: bad.append(f"only {len(seen)} names in the sources of {tag}: is this the released app?")
    for x in sorted(set(seen)):
        if x not in known: bad.append(f"the released app names {x}, which neither released-names nor OTHERS has")
    made = rehearsed()
    for k, v in made.items():
        if v == n[k]: bad.append(f"the rehearsal's {k} is the released app's: {v}")
    for a in made:
        for b in made:
            if (n[a] == n[b]) != (made[a] == made[b]): bad.append(f"{a} and {b} are {'one' if n[a] == n[b] else 'two'} in the released app and not in the rehearsal")
    for b in bad: print(f"released: {b}")
    if not bad: print(f"released: {len(all_)} names as in {tag}, {len(set(seen))} names in its sources, each of them known")
    return 1 if bad else 0


if __name__ == "__main__":
    if sys.argv[1:2] != ["--check"] or len(sys.argv) != 3: sys.exit(__doc__)
    sys.exit(check(Path(sys.argv[2])))
