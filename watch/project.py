#!/usr/bin/env python3
"""Turns a checkout of vultisig/vulti (v26.9 or 3f6bfc16, for this alone) into one whose WATCH app has the
Blood core, under the experiment's own names. The iPhone app keeps the Rust core: the two cores
then talk to each other. Called by drop-in.sh; changes text only and stops when a place is not as it knows it.

  project.py <checkout> [--floor 10.4] [--rust]     --rust: own names only, the watch keeps the Rust core (to compare)

- The watch target alone takes bindings/blood/vulti_ffi.swift and bindings/blood/VultiBloodWatch.xcframework,
  in project.yml and in Vulti.xcodeproj. No file of apple/Watch changes but for its names.
- The watch app carries THIRD-PARTY-NOTICES.md, and both apps the version and the build of release/version.
- org.vulti.app -> org.vulti.blood and the like (reports/handoff/mac/APP-IDENTITY.md), in all that the
  iPhone and watch apps are made of. It ends by looking for what is left.
"""
import re, sys
from pathlib import Path

args = [a for a in sys.argv[1:]]
rust = "--rust" in args
if rust: args.remove("--rust")
floor = "10.4"
if "--floor" in args:
    i = args.index("--floor"); floor = args[i + 1]; del args[i:i + 2]
if len(args) != 1: sys.exit(__doc__)
apple = Path(args[0]) / "apple"
die = lambda s: sys.exit(f"project: {s}")
yml, pbx = apple / "project.yml", apple / "Vulti.xcodeproj/project.pbxproj"
y, p = yml.read_text(), pbx.read_text()
if "org.vulti.blood" in p: die("this checkout was changed already: take a fresh one")


def once(text, old, new, what, times=1):
    if text.count(old) != times: die(f"{what}: {text.count(old)} places, not {times}")
    return text.replace(old, new)


# ---------------------------------------------------------------- the core, for the watch target alone
SWIFT, KIT = "bindings/swift/vulti_ffi.swift", "bindings/ios/VultiFFI.xcframework"
MINE = {SWIFT: ("bindings/blood/vulti_ffi.swift", "B100D0000000000000000001"), KIT: ("bindings/blood/VultiBloodWatch.xcframework", "B100D0000000000000000002")}
if not rust:
    start = y.index("\n  VultiWatch:\n    type: application"); end = y.index("\n  # AutoFill Credential Provider", start)
    block = y[start:end]
    for was, (now, _) in MINE.items(): block = once(block, was, now, f"project.yml, {was}")
    y = y[:start] + block + y[end:]

    target = re.search(r"/\* VultiWatch \*/ = \{\s*isa = PBXNativeTarget;.*?buildPhases = \((.*?)\);", p, re.S) or die("no target VultiWatch")
    phases = re.findall(r"([0-9A-F]{24}) /\*", target[1])
    held = "".join(re.search(rf"\t\t{i} /\* \w+ \*/ = \{{.*?\n\t\t\}};", p, re.S)[0] for i in phases)
    for was, (now, new) in MINE.items():
        name = was.rsplit("/", 1)[1]
        entry = re.findall(rf"([0-9A-F]{{24}}) /\* {re.escape(name)} in", held)
        if len(entry) != 1: die(f"the watch target has {name} {len(entry)} times")
        old = re.search(rf"\t\t([0-9A-F]{{24}}) /\* {re.escape(name)} \*/ = \{{isa = PBXFileReference;[^\n]*\n", p) or die(f"no reference to {name}")
        line = re.search(rf"\t\t{entry[0]} /\*[^\n]*\n", p)[0]
        p = p.replace(line, once(line, f"fileRef = {old[1]}", f"fileRef = {new}", name))
        mine = old[0].replace(old[1], new).replace(f"../{was}", f"../{now}").replace(name, now.rsplit("/", 1)[1])
        p = p.replace(old[0], old[0] + mine)
        # Beside the other one in its group, so that Xcode shows it.
        p = once(p, f"\n\t\t\t\t{old[1]} /* {name} */,\n", f"\n\t\t\t\t{old[1]} /* {name} */,\n\t\t\t\t{new} /* {now.rsplit('/', 1)[1]} */,\n", f"the group of {name}")
    # The notices of what the app is made from, in its bundle (drop-in.sh puts the file there). Beside the word list, in the watch target's resources.
    word = re.findall(r"\t\t([0-9A-F]{24}) /\* core\.json in Resources \*/", p); mine = sorted({w for w in word if w in held})
    if len(mine) != 1: die(f"the watch target has core.json {len(mine)} times")
    ref, made, note = "B100D0000000000000000003", "B100D0000000000000000004", "THIRD-PARTY-NOTICES.md"
    line = f"\t\t{mine[0]} /* core.json in Resources */ = {{isa = PBXBuildFile;"
    p = once(p, line, f"\t\t{made} /* {note} in Resources */ = {{isa = PBXBuildFile; fileRef = {ref} /* {note} */; }};\n" + line, "the notices' build file")
    p = once(p, f"\t\t\t\t{mine[0]} /* core.json in Resources */,\n", f"\t\t\t\t{mine[0]} /* core.json in Resources */,\n\t\t\t\t{made} /* {note} in Resources */,\n", "the watch's resources")
    core = re.search(r"\t\t([0-9A-F]{24}) /\* core\.json \*/ = \{isa = PBXFileReference;[^\n]*\n", p) or die("no reference to core.json")
    p = p.replace(core[0], core[0] + f'\t\t{ref} /* {note} */ = {{isa = PBXFileReference; lastKnownFileType = net.daringfireball.markdown; name = "{note}"; path = "../bindings/blood/{note}"; sourceTree = SOURCE_ROOT; }};\n')
    p = once(p, f"\n\t\t\t\t{core[1]} /* core.json */,\n", f"\n\t\t\t\t{core[1]} /* core.json */,\n\t\t\t\t{ref} /* {note} */,\n", "the group of core.json")
    start = y.index("\n  VultiWatch:\n    type: application"); end = y.index("\n  # AutoFill Credential Provider", start)
    y = y[:start] + once(y[start:end], "      - path: ../i18n/core.json\n        buildPhase: resources\n", f"      - path: ../i18n/core.json\n        buildPhase: resources\n      - path: ../bindings/blood/{note}\n        buildPhase: resources\n", "project.yml, core.json") + y[end:]
    y = once(y, 'watchOS: "10.0"', f'watchOS: "{floor}"', "project.yml, the watch's floor")
    p = once(p, "WATCHOS_DEPLOYMENT_TARGET = 10.0;", f"WATCHOS_DEPLOYMENT_TARGET = {floor};", "the watch's floor", 2)

# ---------------------------------------------------------------- the version: release/version, as every app of this repository
said = dict(re.findall(r"(?m)^(VERSION|BUILD)=(\S+)$", (Path(__file__).resolve().parents[1] / "release/version").read_text()))
for key, now in (("MARKETING_VERSION", said["VERSION"]), ("CURRENT_PROJECT_VERSION", said["BUILD"])):
    y, a = re.subn(rf'(?m)^    {key}: "[0-9.]+"$', f'    {key}: "{now}"', y); p, b = re.subn(rf"(?m)^(\t+{key} = )[0-9.]+;$", rf"\g<1>{now};", p)
    if (a, b) != (1, 2): die(f"{key} is in project.yml {a} times and in the Xcode project {b} times, not once and twice")

# ---------------------------------------------------------------- names
RENAME = [("org.vulti.app", "org.vulti.blood"), ("org.vulti.otpauth", "org.vulti.blood.otpauth")]


def renamed(s):
    for a, b in RENAME: s = s.replace(a, b)
    return s


yml.write_text(once(renamed(y), "CFBundleDisplayName: Vulti\n", "CFBundleDisplayName: Vulti Blood\n", "the display names", y.count("CFBundleDisplayName: Vulti\n")))
pbx.write_text(renamed(p))
own = ["Phone", "Watch", "PhoneWatch", "AutoFill", "ShareAction", "Shared", "Privacy"]
files = [f for d in own for f in sorted((apple / d).rglob("*")) if f.is_file() and f.suffix in (".swift", ".plist", ".entitlements", ".strings")]
n = 0
for f in files:
    was = f.read_text(); now = renamed(was)
    if f.name == "Info.plist" and f.parent.name in ("Phone", "Watch"):
        now, k = re.subn(r"(<key>CFBundleDisplayName</key>\s*<string>)Vulti(</string>)", r"\1Vulti Blood\2", now)
        if k != 1: die(f"{f}: no display name")
    if now != was: f.write_text(now); n += 1
left = [f"{f.relative_to(apple)}:{i}" for f in files + [yml, pbx] for i, l in enumerate(f.read_text().splitlines(), 1) if any(a in l for a, _ in RENAME)]
if left: die("the real app's names are left: " + " ".join(left))
print(f"project: the watch app has the {'Rust' if rust else 'Blood'} core, the iPhone app the Rust one; {n} files, project.yml and the Xcode project have the names org.vulti.blood*")
