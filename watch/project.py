#!/usr/bin/env python3
"""Turns a checkout of vultisig/vulti (v26.9 or 3f6bfc16, for this alone) into one whose WATCH app has the
Blood core, under the experiment's own names. The iPhone app keeps the Rust core: the two cores
then talk to each other. Called by drop-in.sh; changes text only and stops when a place is not as it knows it.

  project.py <checkout> [--floor 10.4] [--rust] [--id ID --name NAME]
      --rust: the released watch app as it is, under the names of this build: its own core and its own floor
      --id, --name: of the iPhone app that it goes with. Else org.vulti.blood, and with VB_TRIAL or REPLACES_RELEASED what release/names.py says

- The watch target alone takes bindings/blood/vulti_ffi.swift and bindings/blood/VultiBloodWatch.xcframework,
  in project.yml and in Vulti.xcodeproj. No file of apple/Watch changes but for its names.
- Both apps have the version and the build of release/version.
- org.vulti.app -> the iPhone app's id, in all that the iPhone and watch apps are made of; it ends by looking for what is left. THE WATCH'S KEY SERVICE
  GOES WITH THE ID: `<id>.watch`, as 26.9 has org.vulti.app.watch. Its share of the vault is found by that name alone: under another one an update finds
  none, and the watch has to be added again. So the released app's id keeps the released app's name, and the rehearsal's is that of checks/upgrade/scratch.py.
"""
import os, re, sys
from pathlib import Path

args = [a for a in sys.argv[1:]]
rust = "--rust" in args
if rust: args.remove("--rust")
floor = "10.4"
if "--floor" in args:
    i = args.index("--floor"); floor = args[i + 1]; del args[i:i + 2]
given = {}
for k in ("--id", "--name"):
    if k in args: i = args.index(k); given[k] = args[i + 1]; del args[i:i + 2]
if len(args) != 1 or len(given) == 1: sys.exit(__doc__)
apple = Path(args[0]) / "apple"
die = lambda s: sys.exit(f"project: {s}")
yml, pbx = apple / "project.yml", apple / "Vulti.xcodeproj/project.pbxproj"
y, p = yml.read_text(), pbx.read_text()
THEIRS = "org.vulti.app"
if THEIRS + ".watch;" not in p or "B100D0" in p: die("this checkout was changed already: take a fresh one")
if given: ID, NAME = given["--id"], given["--name"]
elif os.environ.get("REPLACES_RELEASED") == "yes" or os.environ.get("VB_TRIAL"):
    sys.dont_write_bytecode = True; sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "release"))
    import names
    ID, NAME = (names.names("ios", k)[k] for k in ("PHONE_ID", "NAME"))
else: ID, NAME = "org.vulti.blood", "Vulti Blood"
# One without the other would be a wrong app over the right one, or the right names in a test.
if (ID == THEIRS) != (os.environ.get("REPLACES_RELEASED") == "yes"): die(f"the id {ID} does not go with REPLACES_RELEASED={os.environ.get('REPLACES_RELEASED', '')}")
if not re.fullmatch(r"[A-Za-z0-9.-]+", ID) or not re.fullmatch(r"[A-Za-z0-9 ]+", NAME): die(f"no id and name: {ID!r}, {NAME!r}")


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
    y = once(y, 'watchOS: "10.0"', f'watchOS: "{floor}"', "project.yml, the watch's floor")
    p = once(p, "WATCHOS_DEPLOYMENT_TARGET = 10.0;", f"WATCHOS_DEPLOYMENT_TARGET = {floor};", "the watch's floor", 2)

# ---------------------------------------------------------------- the version: release/version, as every app of this repository
said = dict(re.findall(r"(?m)^(VERSION|BUILD)=(\S+)$", (Path(__file__).resolve().parents[1] / "release/version").read_text()))
for key, now in (("MARKETING_VERSION", said["VERSION"]), ("CURRENT_PROJECT_VERSION", said["BUILD"])):
    y, a = re.subn(rf'(?m)^    {key}: "[0-9.]+"$', f'    {key}: "{now}"', y); p, b = re.subn(rf"(?m)^(\t+{key} = )[0-9.]+;$", rf"\g<1>{now};", p)
    if (a, b) != (1, 2): die(f"{key} is in project.yml {a} times and in the Xcode project {b} times, not once and twice")

# The watch says VERSION alone, as every Blood app (decision 103), and not the number that the system counts by.
home = apple / "Watch/WatchHome.swift"
WAS = r'''"\(i?["CFBundleShortVersionString"] as? String ?? "?") (\(i?["CFBundleVersion"] as? String ?? "?"))"'''
home.write_text(once(home.read_text(), "return " + WAS, 'return i?["CFBundleShortVersionString"] as? String ?? "?"', "WatchHome.swift, the version"))

# ---------------------------------------------------------------- names
RENAME = [] if ID == THEIRS else [(THEIRS, ID), ("org.vulti.otpauth", ID + ".otpauth")]


def renamed(s):
    for a, b in RENAME: s = s.replace(a, b)
    return s


yml.write_text(once(renamed(y), "CFBundleDisplayName: Vulti\n", f"CFBundleDisplayName: {NAME}\n", "the display names", y.count("CFBundleDisplayName: Vulti\n")))
pbx.write_text(renamed(p))
own = ["Phone", "Watch", "PhoneWatch", "AutoFill", "ShareAction", "Shared", "Privacy"]
files = [f for d in own for f in sorted((apple / d).rglob("*")) if f.is_file() and f.suffix in (".swift", ".plist", ".entitlements", ".strings")]
n = 0
for f in files:
    was = f.read_text(); now = renamed(was)
    if f.name == "Info.plist" and f.parent.name in ("Phone", "Watch"):
        now, k = re.subn(r"(<key>CFBundleDisplayName</key>\s*<string>)Vulti(</string>)", rf"\g<1>{NAME}\2", now)
        if k != 1: die(f"{f}: no display name")
    if now != was: f.write_text(now); n += 1
left = [f"{f.relative_to(apple)}:{i}" for f in files + [yml, pbx] for i, l in enumerate(f.read_text().splitlines(), 1) if any(a in l for a, _ in RENAME)]
if left: die("the real app's names are left: " + " ".join(left))
model = (apple / "Watch/WatchModel.swift").read_text()
if model.count(f'PasscodeKeychain(service: "{ID}.watch")') != 1 or model.count("PasscodeKeychain(") != 1: die(f"the watch's key service is not {ID}.watch, once")
print(f"project: the watch app has the {'Rust' if rust else 'Blood'} core, the iPhone app the Rust one; {n} files, project.yml and the Xcode project have the names {ID}*; the watch's keys are {ID}.watch")
