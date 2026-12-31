#!/usr/bin/env python3
"""The privacy manifest of an iPhone or watch bundle, made from what its program really calls.
   privacy.py write BUNDLE            PrivacyInfo.xcprivacy in BUNDLE (.app, .appex, .framework), for its own program alone; before it is signed
   privacy.py check BUNDLE            BUNDLE and every bundle in it: each has the manifest that `write` would make, and calls nothing private. In a folder Watch: the
                                      released watch app's own manifest, which may declare more than is called, never less
   privacy.py calls FILE ...          what Mach-O files call of Apple's list
Apple's list and the reasons' words: developer.apple.com, NSPrivacyAccessedAPIType, read 2026-12-31. It holds for iOS and watchOS, not for macOS, and each
bundle with a program or a library in it needs a manifest of its own. A call is found in the file's list of undefined symbols, a selector or a class that is
looked up by name among its strings. A category without a reason below stops the build: which reason is true is for a person to say."""
import plistlib, re, struct, sys
from pathlib import Path

STAT = ["stat", "fstat", "fstatat", "lstat", "getattrlist", "getattrlistbulk", "fgetattrlist", "getattrlistat"]
DATES = ["NSFileCreationDate", "NSFileModificationDate", "NSURLContentModificationDateKey", "NSURLCreationDateKey"]
DISK = ["statfs", "statvfs", "fstatfs", "fstatvfs", "getattrlist", "fgetattrlist", "getattrlistat", "NSFileSystemFreeSize", "NSFileSystemSize", "NSURLVolumeAvailableCapacityKey",
        "NSURLVolumeAvailableCapacityForImportantUsageKey", "NSURLVolumeAvailableCapacityForOpportunisticUsageKey", "NSURLVolumeTotalCapacityKey"]
# Category: symbols (without C's underscore), names among the strings.
LIST = {
    "FileTimestamp": (STAT + DATES, ["fileModificationDate"]),
    "SystemBootTime": (["mach_absolute_time"], ["systemUptime"]),
    "DiskSpace": (DISK, []),
    "ActiveKeyboards": ([], ["activeInputModes"]),
    "UserDefaults": (["OBJC_CLASS_$_NSUserDefaults"], ["NSUserDefaults"]),
}
# Not public on iOS and watchOS: App Review refuses a program that names one.
PRIVATE = ["__getdirentries64"]
HEAD = """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
"""


def die(s): sys.exit(f"privacy: {s}")


def slices(b, name):
    """The Mach-O files in a file: one, or a fat file's."""
    magic = struct.unpack(">I", b[:4])[0] if len(b) > 32 else 0
    if magic in (0xcafebabe, 0xcafebabf):
        wide = magic == 0xcafebabf
        for i in range(struct.unpack(">I", b[4:8])[0]):
            at = 8 + i * (32 if wide else 20)
            off, size = struct.unpack(">QQ", b[at + 8:at + 24]) if wide else struct.unpack(">II", b[at + 8:at + 16])
            yield b[off:off + size]
    elif magic in (0xcffaedfe, 0xcefaedfe): yield b
    else: die(f"{name} is not a program or a library for Apple's systems")


def names(b, name):
    """Undefined symbols, without the underscore in front; and whether a whole string is in the file."""
    undefined = set()
    for m in slices(b, name):
        big = m[:4] == b"\xcf\xfa\xed\xfe"; n, at, table = struct.unpack("<I", m[16:20])[0], 32 if big else 28, None
        for _ in range(n):
            cmd, size = struct.unpack("<II", m[at:at + 8])
            if cmd == 2: table = struct.unpack("<IIII", m[at + 8:at + 24])
            at += size
        if not table or not table[1]: die(f"{name} has no list of symbols")
        syms, count, strings, _ = table; each = 16 if big else 12
        for i in range(count):
            where, kind, _, _ = struct.unpack("<IBBH", m[syms + i * each:syms + i * each + 8])
            if kind & 0xe0 == 0 and kind & 0x0e == 0 and kind & 1:
                s = m[strings + where:m.index(b"\0", strings + where)].decode("utf-8", "replace"); undefined.add(s[1:] if s.startswith("_") else s)
    # A whole string: the first of a section may have code right before it.
    return undefined, lambda t: re.search(rb"(?<![\w.:$])" + re.escape(t.encode()) + rb"\0", b) is not None


def called(path):
    b = path.read_bytes(); syms, strings = names(b, path.name); got = {}
    for c, (s, t) in LIST.items():
        hit = [x for x in s if x in syms] + [x for x in t if strings(x)]
        if hit: got[c] = hit
    # getattrlist and its like stand in both of Apple's lists; the attributes asked for are not to be seen from here.
    reasons = {"FileTimestamp": ["C617.1"], "SystemBootTime": ["35F9.1"], "UserDefaults": ["CA92.1"]}
    # A file that the person picked in the system's sheet is opened where it lies, outside the app's folders, and its size is asked for.
    if strings("UIDocumentPickerViewController") or "OBJC_CLASS_$_UIDocumentPickerViewController" in syms: reasons["FileTimestamp"].append("3B52.1")
    # Settings that the app's extensions read too.
    if strings("initWithSuiteName:") and "UserDefaults" in got: reasons["UserDefaults"].append("1C8F.1")
    return got, {c: sorted(reasons[c]) if c in reasons else None for c in got}, [p for p in PRIVATE if p in syms]


def own(bundle):
    info = bundle / "Info.plist"
    if not info.is_file(): die(f"{bundle} has no Info.plist")
    exe = bundle / plistlib.loads(info.read_bytes()).get("CFBundleExecutable", "")
    if not exe.is_file(): die(f"{bundle} has no program")
    return exe


def made(got, reasons):
    why = "\n".join(f"\t     {c}: {', '.join(got[c])}." for c in sorted(got)) or "\t     Nothing of it."
    rows = "".join(f"\t\t<dict>\n\t\t\t<key>NSPrivacyAccessedAPIType</key>\n\t\t\t<string>NSPrivacyAccessedAPICategory{c}</string>\n\t\t\t<key>NSPrivacyAccessedAPITypeReasons</key>\n\t\t\t<array>\n"
                   + "".join(f"\t\t\t\t<string>{r}</string>\n" for r in reasons[c]) + "\t\t\t</array>\n\t\t</dict>\n" for c in sorted(got))
    return (HEAD + '<plist version="1.0">\n<dict>\n\t<!-- Made by apple-store/privacy.py from what this bundle\'s program calls of Apple\'s list:\n' + why + " -->\n"
            "\t<key>NSPrivacyTracking</key>\n\t<false/>\n\t<key>NSPrivacyTrackingDomains</key>\n\t<array/>\n\t<key>NSPrivacyCollectedDataTypes</key>\n\t<array/>\n"
            "\t<key>NSPrivacyAccessedAPITypes</key>\n" + (f"\t<array>\n{rows}\t</array>\n" if rows else "\t<array/>\n") + "</dict>\n</plist>\n").encode()


def look(bundle):
    got, reasons, private = called(own(bundle)); bad = [f"{bundle.name} names {p}, which is not public here" for p in private]
    bad += [f"{bundle.name} calls {', '.join(got[c])} ({c}) and no reason is written for it in apple-store/privacy.py" for c in got if not reasons[c]]
    return got, reasons, bad


def declared(p):
    return {r["NSPrivacyAccessedAPIType"].removeprefix("NSPrivacyAccessedAPICategory"): sorted(r["NSPrivacyAccessedAPITypeReasons"]) for r in p.get("NSPrivacyAccessedAPITypes", [])}


def main(a):
    if len(a) < 2 or a[0] not in ("write", "check", "calls"): sys.exit(__doc__)
    at = Path(a[1])
    if a[0] == "calls":
        got, private = {}, set()
        for f in a[1:]:
            g, _, p = called(Path(f)); private |= set(p)
            for c in g: got.setdefault(c, set()).update(g[c])
        for c in sorted(got): print(f"{c}: {', '.join(sorted(got[c]))}")
        for p in sorted(private): print(f"NOT PUBLIC: {p}")
        return 1 if private else 0
    if a[0] == "write":
        got, reasons, bad = look(at)
        if bad: die("; ".join(bad))
        (at / "PrivacyInfo.xcprivacy").write_bytes(made(got, reasons))
        print(f"privacy: {at.name}: " + ("; ".join(f"{c} {'+'.join(reasons[c])} ({', '.join(got[c])})" for c in sorted(got)) or "calls nothing of Apple's list")); return 0
    faults, n = [], 0
    for b in [at] + sorted(p for p in at.rglob("*") if p.suffix in (".app", ".appex", ".framework") and p.is_dir()):
        got, reasons, bad = look(b); faults += bad; n += 1; f = b / "PrivacyInfo.xcprivacy"
        if not f.is_file(): faults.append(f"{b.name} has no PrivacyInfo.xcprivacy"); continue
        p = plistlib.loads(f.read_bytes()); have = declared(p)
        for k, want in (("NSPrivacyTracking", False), ("NSPrivacyTrackingDomains", []), ("NSPrivacyCollectedDataTypes", [])):
            if p.get(k, "absent") != want: faults.append(f"{b.name}: {k} is {p.get(k, 'absent')}")
        for c in reasons:
            if reasons[c] and not set(reasons[c]) <= set(have.get(c, [])): faults.append(f"{b.name} calls {', '.join(got[c])} and its manifest does not say {c} {'+'.join(reasons[c])}")
        if b.parent.name != "Watch" and not bad and f.read_bytes() != made(got, reasons): faults.append(f"{b.name}: the manifest is not the one that its program asks for")
    for x in faults: print(f"privacy: {x}", file=sys.stderr)
    print(f"privacy: bundles={n} faults={len(faults)}"); return 1 if faults else 0


if __name__ == "__main__": sys.exit(main(sys.argv[1:]))
