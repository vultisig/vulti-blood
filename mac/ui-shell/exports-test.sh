#!/bin/sh
# bundle.sh says that the app takes other apps' exports with --exports alone, and never for a probe. Needs no Mac.
set -eu
here=$(cd "$(dirname "$0")" && pwd); w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
printf x > "$w/exe"
"$here/bundle.sh" --exe "$w/exe" --out "$w/with" --screens --exports --no-sign > /dev/null
"$here/bundle.sh" --exe "$w/exe" --out "$w/without" --screens --no-sign > /dev/null
if "$here/bundle.sh" --exe "$w/exe" --out "$w/probe" --name "Vulti Blood Probe" --id org.vulti.blood.probe --exports --no-sign > /dev/null 2>&1; then echo "a probe takes exports: NO"; exit 1; fi
if "$here/extensions/build.sh" --exports "$w/x" > /dev/null 2>&1; then echo "a probe's extension takes exports: NO"; exit 1; fi
python3 - "$w" <<'P'
import glob, plistlib, sys
def read(d): return plistlib.load(open(glob.glob(f"{sys.argv[1]}/{d}/*.app/Contents/Info.plist")[0], "rb")).get("NSUserActivityTypes")
ok = read("with") == ["ASCredentialExchangeActivity"] and read("without") is None
print("exports are taken with --exports alone, and never by a probe:", "yes" if ok else "NO"); sys.exit(not ok)
P
