#!/usr/bin/env python3
"""make.py VULTI [--check]     the usage strings of the iPhone and Mac apps, in the released app's words and languages.

VULTI: a checkout of github.com/vultisig/vulti (read only). Writes, or with --check compares, ios/<lang>.lproj/InfoPlist.strings
and mac/<lang>.lproj/InfoPlist.strings beside this file, and the English of keys.plist: only the keys whose API the Blood app
calls (KEYS below). Bluetooth and Nearby Interaction, for the watch, are added once ios/ui_shell/watch is in the tree: run this
again then, and --check says so until it is.
Nothing is signed, registered or built here; the build scripts do not read these files yet."""
import plistlib, re, sys
from pathlib import Path

here = Path(__file__).resolve().parent
WATCH = ["NSBluetoothAlwaysUsageDescription", "NSNearbyInteractionUsageDescription"] if (here.parent / "ios/ui_shell/watch").is_dir() else []
KEYS = {"ios": ("Phone", WATCH + ["NSCameraUsageDescription", "NSFaceIDUsageDescription", "NSLocalNetworkUsageDescription", "NSPhotoLibraryAddUsageDescription"]),
        "mac": ("Mac", ["NSCameraUsageDescription", "NSLocalNetworkUsageDescription"])}
LINE = re.compile(r'^(\w+) = "((?:[^"\\]|\\.)*)";$')


def made(vulti):
    out = {}
    for ours, (theirs, keys) in KEYS.items():
        src = vulti / "apple" / theirs
        english = plistlib.loads((src / "Info.plist").read_bytes())
        out[f"{ours}/en.plist"] = plistlib.dumps({k: english[k] for k in keys}, sort_keys=True).decode()
        for lang in sorted(p.name for p in src.glob("*.lproj")):
            said = dict(m.groups() for m in map(LINE.match, (src / lang / "InfoPlist.strings").read_text("utf-8").splitlines()) if m)
            missing = [k for k in keys if k not in said]
            if missing: sys.exit(f"{theirs}/{lang}: no {missing}")
            out[f"{ours}/{lang}/InfoPlist.strings"] = "/* From the released app's apple/%s/%s, by apple-store/make.py. */\n" % (theirs, lang) + "".join(f'{k} = "{said[k]}";\n' for k in keys)
    return out


files = made(Path(sys.argv[1])); bad = 0
for name, text in files.items():
    f = here / name
    if "--check" in sys.argv:
        if not f.is_file() or f.read_text("utf-8") != text: print("differs:", name, file=sys.stderr); bad += 1
    else:
        f.parent.mkdir(parents=True, exist_ok=True); f.write_text(text, "utf-8")
print(f"apple-store: files={len(files)} differ={bad}")
sys.exit(1 if bad else 0)
