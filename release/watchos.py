"""What only a watchOS app's bundle can say, for release/check.py (kind `watch`, or `watch-released`: 26.9's own watch app carried by our iPhone app): VultiWatch.app, as xcodebuild leaves it in Products/Release-watchos or
inside a phone app's Watch folder. Reads the bundle and its Mach-O program alone; nothing of Apple's is needed, so it runs on Linux too."""
import os, plistlib, re, struct
from pathlib import Path

FLOOR = "10.4"                                                  # watch/drop-in.sh, decision of 30 December: the core waits with a call that is there from 10.4 on
FLOORS = {"arm64_32": FLOOR, "arm64": "26.0"}                     # no watch runs arm64 programs before watchOS 26: Xcode marks that slice so by itself
CPUS = {(0x0100000C, 0): "arm64", (0x0200000C, 1): "arm64_32", (0x0100000C, 2): "arm64e", (0x01000007, 3): "x86_64"}
WANTED = {"arm64", "arm64_32"}                                  # App Store Connect refuses a watch app without arm64_32
WRAPPER = b"vb_mac_new_pq_identity_seed"                        # the Swift over Blood's core names each call it makes
# Where a Rust library's own std says it was written: /rustc/<commit>/library/… where the std came ready made, and the folder of the toolchain's sources where it was
# built with the core (arm64_32, for which Rust ships none), by whatever name that folder was given.
RUST = re.compile(rb"/library/(?:std|core|alloc)/src/[a-z0-9_/]+\.rs")
# The folder of whoever built it, on a Mac.
OF_A_PERSON = re.compile(rb"/Users/[^/\x00-\x20]+(/[\x21-\x7e]{0,70})?")
# Everything that is in it, and nothing else: a file that this does not know is looked at by a person first.
FILES = [r"Info\.plist", r"PkgInfo", r"Assets\.car", r"core\.json", r"words/[A-Za-z-]+\.json", r"PrivacyInfo\.xcprivacy", r"words/(NOTICE|LICENSE|THIRD-PARTY-NOTICES\.md)", r"[A-Za-z-]+\.lproj/InfoPlist\.strings",
         r"AppIcon[\w@~.-]*\.png", r"_CodeSignature/CodeResources", r"embedded\.mobileprovision", r"META-INF/.*", r"SC_Info/.*"]
# What the watch app may have on the watch's face: one WidgetKit extension in its PlugIns, named <the watch app's id>.face, or none. It opens the app and knows nothing: no
# core, no keychain, no group that it would share with the app. 26.9's own watch app never has it.
FACE, FACE_FILES = ".watch.face", [r"Info\.plist", r"PkgInfo", r"Assets\.car", r"PrivacyInfo\.xcprivacy", r"[A-Za-z-]+\.lproj/(InfoPlist|Localizable)\.strings", r"_CodeSignature/CodeResources", r"embedded\.mobileprovision", r"SC_Info/.*"]
FACE_NOT = [(rb"_SecItem[A-Z]\w*", "asks the keychain"), (rb"vb_mac_[a-z]\w*", "holds calls into Blood's core"), (RUST.pattern, "holds a Rust library"), (rb"com\.apple\.security\.application-groups|group\.org\.vulti[\w.]*", "names an app group"),
            (rb"org\.vulti\.[a-z.]*\.watch(?![A-Za-z0-9.-])", "names the keychain group of the watch app")]


def slices(b):
    if b[:4] in (b"\xca\xfe\xba\xbe", b"\xca\xfe\xba\xbf"):
        wide = b[3] == 0xBF; n = struct.unpack(">I", b[4:8])[0]; size = 32 if wide else 20
        for i in range(n):
            cpu, sub, at, length = struct.unpack(">IIQQ" if wide else ">IIII", b[8 + size * i:8 + size * i + (24 if wide else 16)])
            yield b[at:at + length]
    else: yield b


def program(b):
    """Of one slice: its processor, the system and the lowest version it is for, what it loads."""
    magic, cpu, sub, kind, n, size = struct.unpack("<IIIIII", b[:24])
    if magic not in (0xFEEDFACE, 0xFEEDFACF): raise ValueError("no Mach-O program")
    at, system, least, loads = 32 if magic == 0xFEEDFACF else 28, None, None, []
    for _ in range(n):
        cmd, length = struct.unpack("<II", b[at:at + 8])
        if length < 8: raise ValueError("a load command of no length")
        if cmd == 0x32: system, v = struct.unpack("<II", b[at + 8:at + 16]); least = f"{v >> 16}.{v >> 8 & 255}"
        if cmd in (0x0C, 0x80000018, 0x8000001F): o = struct.unpack("<I", b[at + 8:at + 12])[0]; loads.append(b[at + o:at + length].split(b"\0")[0].decode())
        at += length
    return CPUS.get((cpu, sub & 0xFFFFFF), f"{cpu:x}/{sub:x}"), system, least, loads


def face(app, phone, version, floor, floors, said, released):
    """The extension for the watch's face, if the app has one."""
    inside = sorted((app / "PlugIns").iterdir()) if (app / "PlugIns").is_dir() else []
    ids = []
    if released and inside: said(f"has {', '.join(x.name for x in inside)} in PlugIns: the released app's own watch app has no extension"); return
    for x in inside:
        try: d = plistlib.loads((x / "Info.plist").read_bytes())
        except Exception: d = {}
        ids.append(d.get("CFBundleIdentifier"))
        if not x.is_dir() or x.suffix != ".appex" or ids[-1] != phone + FACE: said(f"PlugIns/{x.name} is {ids[-1] or 'no extension'}: none may be in it but {phone}{FACE}"); continue
        bad = lambda s: said(f"PlugIns/{x.name}: {s}")
        for key, want in (("CFBundlePackageType", "XPC!"), ("CFBundleShortVersionString", version[0]), ("CFBundleVersion", version[1]), ("MinimumOSVersion", floor)):
            if d.get(key) != want: bad(f"{key} is {d.get(key)!r}, not {want!r}")
        if d.get("CFBundleSupportedPlatforms", ["WatchOS"]) != ["WatchOS"]: bad(f"it is built for {d['CFBundleSupportedPlatforms']}")
        kind = (d.get("NSExtension") or {}).get("NSExtensionPointIdentifier")
        if kind != "com.apple.widgetkit-extension": bad(f"is an extension for {kind}, not for WidgetKit")
        for key in sorted(k for k in d if re.fullmatch(r"NS\w+UsageDescription", k) or k == "UIBackgroundModes"): bad(f"{key}: it asks for nothing")
        name = d.get("CFBundleExecutable", "")
        for f in sorted(x.rglob("*")):
            at = str(f.relative_to(x))
            if f.is_file() and at != name and not any(re.fullmatch(r, at) for r in FACE_FILES): bad(f"{at}: a file that is not one of its own")
        if not name or not (x / name).is_file(): bad(f"its program {name!r} is not there"); continue
        had = set()
        try:
            for s in slices((x / name).read_bytes()):
                cpu, system, least, loads = program(s); had.add(cpu)
                if system != 4: bad(f"{cpu}: is for system {system}, not watchOS")
                if least != floors.get(cpu, floor): bad(f"{cpu}: is for watchOS {least} and later, not {floors.get(cpu, floor)}")
                for l in loads:
                    if not l.startswith(("/System/Library/", "/usr/lib/")): bad(f"{cpu}: loads {l}")
                for what, why in FACE_NOT:
                    if re.search(what, s): bad(f"{cpu}: {why}")
                if OF_A_PERSON.search(s): bad(f"{cpu}: names the folder of whoever built it")
        except (ValueError, struct.error) as err: bad(f"{name}: {err}"); continue
        if had != WANTED and not (os.environ.get("VB_REHEARSAL") and had == {"arm64_32"}): bad(f"is for {' and '.join(sorted(had))}, not {' and '.join(sorted(WANTED))}")
    if ids.count(phone + FACE) > 1: said(f"has {phone}{FACE} more than once")


def faults(where, phone, notices, version, name_="Vulti Blood", released=False):
    """`phone`: the identifier of the phone's app that it belongs to, and `name_` what people call it; `notices`: what checks/notices/parts.py makes for a watch, by name; `version`: (VERSION, BUILD)."""
    out, apps = [], []
    floor, floors = ("10.0", {"arm64_32": "10.0", "arm64": "26.0"}) if released else (FLOOR, FLOORS)
    for p in sorted(Path(where).rglob("Info.plist")) if Path(where).is_dir() else []:
        try: d = plistlib.loads(p.read_bytes())
        except Exception as e: out.append(f"{p}: cannot be read ({type(e).__name__})"); continue
        if d.get("WKApplication") or d.get("WKWatchKitApp") or d.get("CFBundleIdentifier") == phone + ".watch": apps.append((p.parent, d))
    if not apps: return out + [f"{where}: holds no watch app"]
    for app, d in apps:
        said = lambda s: out.append(f"{app}: {s}")
        for key, want in (("CFBundleIdentifier", phone + ".watch"), ("WKCompanionAppBundleIdentifier", phone), ("CFBundleDisplayName", name_), ("WKApplication", True),
                          ("CFBundleShortVersionString", version[0]), ("CFBundleVersion", version[1]), ("MinimumOSVersion", floor), ("ITSAppUsesNonExemptEncryption", False)):
            if d.get(key) != want: said(f"{key} is {d.get(key)!r}, not {want!r}")
        if d.get("CFBundleSupportedPlatforms", ["WatchOS"]) != ["WatchOS"]: said(f"it is built for {d['CFBundleSupportedPlatforms']}")
        for key in ("NSBluetoothAlwaysUsageDescription", "NSNearbyInteractionUsageDescription"):
            if not d.get(key): said(f"{key} is not said, and the app ends where it asks")
        face(app, phone, version, floor, floors, said, released)
        name = d.get("CFBundleExecutable", "")
        for f in sorted(app.rglob("*")):
            if app / "PlugIns" in f.parents: continue           # face() has looked at it
            if f.is_file() and str(f.relative_to(app)) != name and not any(re.fullmatch(x, str(f.relative_to(app))) for x in FILES): said(f"{f.relative_to(app)}: a file that is not one of its own")
        for need in ("PrivacyInfo.xcprivacy", "Assets.car", "core.json", "words/en.json"):
            if not (app / need).is_file(): said(f"{need} is missing")
        for n, want in notices.items():                         # beside the word lists: watch/drop-in.sh
            if not (app / "words" / n).is_file(): said(f"has no {n} in its words")
            elif (app / "words" / n).read_bytes() != want: said(f"its {n} is not what checks/notices/parts.py makes")
        if not name or not (app / name).is_file(): said(f"its program {name!r} is not there"); continue
        b = (app / name).read_bytes(); had = set()
        try:
            for s in slices(b):
                cpu, system, least, loads = program(s); had.add(cpu)
                if system != 4: said(f"{cpu}: is for system {system}" + (", the simulator" if system == 9 else "") + ", not watchOS")
                if least != floors.get(cpu, floor): said(f"{cpu}: is for watchOS {least} and later, not {floors.get(cpu, floor)}")
                if released and (not RUST.search(s) or WRAPPER in s): said(f"{cpu}: does not hold the released app's core alone" + (": Blood's is in it" if WRAPPER in s else ": no Rust library is in it"))
                named = [m[1] or b"" for m in OF_A_PERSON.finditer(s)]      # said without the person's name
                if released and named: said(f"{cpu}: names the folder of whoever built it, {len(named)} times, as …{named[0].decode()}")
                if not released and WRAPPER not in s: said(f"{cpu}: does not hold Blood's core ({WRAPPER.decode()})")
                # The watch's share of a vault is found by this name alone: an update under another loses it (watch/project.py).
                keys = {m.decode() for m in re.findall(rb"org\.vulti\.[a-z.]*\.watch(?![A-Za-z0-9.-])", s)}
                if keys != {phone + ".watch"}: said(f"{cpu}: keeps its keys under {' and '.join(sorted(keys)) or 'no name'}, not {phone}.watch")
                for l in loads:
                    if not l.startswith(("/System/Library/", "/usr/lib/")): said(f"{cpu}: loads {l}")
        except (ValueError, struct.error) as e: said(f"{name}: {e}"); continue
        # A rehearsal may be of the older watches' slice alone, as TEST-NOW's unsigned build is.
        if had != WANTED and not (os.environ.get("VB_REHEARSAL") and had == {"arm64_32"}): said(f"is for {' and '.join(sorted(had))}, not {' and '.join(sorted(WANTED))}")
    return out
