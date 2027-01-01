#!/usr/bin/env python3
"""The Vulti Blood red on the watch app of a checkout of vultisig/vulti (v26.9), in the place of the released app's gold. Called by drop-in.sh.

  watch/brand-watch.py <checkout> [this repository]      the second when the script does not lie in it. Run twice it changes nothing more.

- The app's icon is this repository's: ios/ui_shell/Assets.xcassets (made from mac/ui-shell/AppIcon.icon).
- The one colour of its signs (the key, the tick, the shield of "Ready", the spinner, the yes button) is the Blood apps' accent on a dark ground,
  `primary` of blood/ui_app/screens/look.blood. What says no stays the system's red, with its own sign.
It stops when the watch app has another image than the icon or the gold is anywhere else, so that a new one is looked at and not shipped.
"""
import re, struct, subprocess, sys
from pathlib import Path

if len(sys.argv) not in (2, 3): sys.exit(__doc__)
root, watch = Path(sys.argv[2] if len(sys.argv) == 3 else Path(__file__).resolve().parents[1]), Path(sys.argv[1]) / "apple/Watch"
die = lambda s: sys.exit(f"brand-watch: {s}")
# Under the released name the watch app keeps the released app's gold and icon (release/look.py).
if subprocess.run([sys.executable, "-B", str(root / "release/look.py"), "--say"], capture_output=True, text=True, check=True).stdout.strip() == "gold": print("brand-watch: the released app's gold stays"); sys.exit(0)
GOLD = "private let gold = Color(red: 0xE9 / 255, green: 0xC0 / 255, blue: 0x88 / 255)"
look = (root / "blood/ui_app/screens/look.blood").read_text()
all_ = [m for m in re.findall(r"primary: rgb\(0x([0-9A-F]{6})\), on_primary: rgb\(0x([0-9A-F]{6})\)", look)]
light = lambda h: sum(int(h[i:i + 2], 16) for i in (0, 2, 4))
dark = {a for a, b in all_ if light(b) < 128}          # on a dark ground what stands on the accent is dark
if len(dark) != 1: die(f"look.blood has {len(dark)} accents for a dark ground, not one: {sorted(dark)}")
red = dark.pop()
if not (int(red[:2], 16) > 150 and int(red[2:4], 16) < 110 and int(red[4:], 16) < 120): die(f"the accent {red} is no red")

icon, mine = watch / "Assets.xcassets/AppIcon.appiconset/icon-1024.png", root / "ios/ui_shell/Assets.xcassets/AppIcon.appiconset/icon-1024.png"
images = sorted(p for d in (watch, watch.parent / "PhoneWatch") for p in d.rglob("*") if p.suffix.lower() in (".png", ".jpg", ".jpeg", ".pdf", ".svg", ".heic", ".webp", ".gif"))
if images != [icon]: die("the watch app's images are not the icon alone: " + " ".join(str(p) for p in images))
sets = sorted(p.name for p in (watch / "Assets.xcassets").iterdir() if p.is_dir())
if sets != ["AppIcon.appiconset"]: die(f"the watch app's assets are not the icon alone: {sets}")
new = mine.read_bytes()
if new[:8] != b"\x89PNG\r\n\x1a\n" or struct.unpack(">II", new[16:24]) != (1024, 1024): die(f"{mine} is no picture of 1024 by 1024")
if new[25] not in (0, 2, 3): die(f"{mine} has transparency: a watch's icon may not")
home = watch / "WatchHome.swift"; s = home.read_text()
line = f"private let gold = Color(red: 0x{red[:2]} / 255, green: 0x{red[2:4]} / 255, blue: 0x{red[4:]} / 255)   // Vulti Blood's red (watch/brand-watch.py)"
if s.count(GOLD) != 1 and s.count(line) != 1: die("WatchHome.swift: the colour is not where it was")
s = s.replace(GOLD, line)
swift = {p: (s if p == home else p.read_text()) for d in (watch, watch.parent / "PhoneWatch") for p in sorted(d.glob("*.swift"))}
left = [f"{p.name}:{i}" for p, t in swift.items() for i, l in enumerate(t.splitlines(), 1) if re.search(r"0xE9|E9C088|C39F6D|\.(yellow|orange|brown)\b|accentColor", l, re.I)]
if left: die("another colour to look at: " + " ".join(left))
icon.write_bytes(new); home.write_text(s)
print(f"brand-watch: the watch's icon is Vulti Blood's, and its signs are 0x{red}")
