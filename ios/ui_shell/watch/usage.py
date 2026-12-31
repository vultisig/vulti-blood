#!/usr/bin/env python3
"""usage.py VULTI [--check]     why the iPhone app asks for Bluetooth and Nearby Interaction, in the released app's words and languages.

VULTI: a checkout of github.com/vultisig/vulti at v26.9 (read only). Writes, or with --check compares, usage/<lang>.strings
beside this file. build.sh and ios/lab/project.sh put them into the app; ios/lab/Info.plist and
the English here say the same (--check). The watch app brings its own two (they say "iPhone")."""
import re, sys
from pathlib import Path
here = Path(__file__).resolve().parent / "usage"; src = Path(sys.argv[1]) / "apple/Phone"
KEYS = ("NSBluetoothAlwaysUsageDescription", "NSNearbyInteractionUsageDescription")
plist = (src / "Info.plist").read_text("utf-8")
out = {"en": {k: re.search(rf"<key>{k}</key>\s*<string>([^<]*)</string>", plist)[1] for k in KEYS}}
for d in sorted(src.glob("*.lproj")):
    if d.stem == "en": continue
    said = dict(re.findall(r'^(\w+) = "((?:[^"\\]|\\.)*)";$', (d / "InfoPlist.strings").read_text("utf-8"), re.M))
    out[d.stem] = {k: said[k] for k in KEYS}
bad = 0
for lang, said in out.items():
    f = here / f"{lang}.strings"; text = "".join(f'{k} = "{said[k]}";\n' for k in KEYS)
    if "--check" not in sys.argv: here.mkdir(exist_ok=True); f.write_text(text, "utf-8")
    elif not f.is_file() or f.read_text("utf-8") != text: print("differs:", f.name, file=sys.stderr); bad += 1
lab = (Path(__file__).resolve().parents[2] / "lab/Info.plist").read_text("utf-8")
for k in KEYS:
    if f"<key>{k}</key>\n\t<string>{out['en'][k]}</string>" not in lab: print("differs: ios/lab/Info.plist", k, file=sys.stderr); bad += 1
print(f"usage: {len(out)} languages, {bad} differ"); sys.exit(bad > 0)
