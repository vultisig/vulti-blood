#!/bin/sh
# rights.sh      which builds of the phone's project ask Apple for the links of vulti.org/c and for joining Wi-Fi (names.py), and that the app is told of the second.
# On any system, without Xcode: on copies of the project's own files.
set -eu
here=$(cd "$(dirname "$0")" && pwd); d=$(mktemp -d "${TMPDIR:-/tmp}/ios-rights.XXXXXXXX"); trap 'rm -rf "$d"' EXIT
unset VB_KIND VB_TRIAL VB_OVER_INSTALLED REPLACES_RELEASED VB_WIFI_RIGHT VB_DRY_RUN VB_FOR
try() { # WANTED NAME ENV...
    want=$1 name=$2; shift 2; mkdir "$d/$name"; cp "$here"/*.plist "$here"/*.entitlements "$here"/*.yml "$d/$name/"
    env "$@" python3 "$here/names.py" "$d/$name"
    python3 - "$d/$name" "$want" "$name" <<'P'
import plistlib, sys
from pathlib import Path
d, want, name = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
e, i = (plistlib.loads((d / f).read_bytes()) for f in ("App.entitlements", "Info.plist"))
got = ("links " if e.get("com.apple.developer.associated-domains") == ["applinks:vulti.org"] else "") + ("wifi" if e.get("com.apple.developer.networking.HotspotConfiguration") is True else "")
if got.strip() != want or (i.get("VultiJoinsWifi") == "yes") != ("wifi" in want): sys.exit(f"rights: {name} has [{got.strip()}], the app is told {i.get('VultiJoinsWifi')}; wanted [{want}]")
for f in d.glob("Vulti*.entitlements"):
    if "developer.associated" in f.read_text() or "Hotspot" in f.read_text(): sys.exit(f"rights: {name}: {f.name} has the app's")
P
}
try "" trial A=1
try "" installed VB_OVER_INSTALLED=yes
try "" upgrade VB_TRIAL=upgrade
try "wifi" asked VB_OVER_INSTALLED=yes VB_WIFI_RIGHT=yes
try "links wifi" released VB_KIND=release REPLACES_RELEASED=yes VULTI_TEAM=5BP27CHH4Y VULTI_CHROME_ID=- VULTI_EDGE_ID=- VULTI_APP_NAME=Vulti VULTI_BUNDLE_ID=org.vulti.app VULTI_HOST_NAME=com.vulti.host
echo "rights: five builds; the links are the released name's alone"
