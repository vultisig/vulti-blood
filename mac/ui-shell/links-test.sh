#!/bin/sh
# The generic build opts into setup links. Lab screens register by default. Probes never do.
set -eu
here=$(cd "$(dirname "$0")" && pwd); w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
printf x > "$w/exe"
"$here/bundle.sh" --exe "$w/exe" --out "$w/with" --links --no-sign > /dev/null
"$here/bundle.sh" --exe "$w/exe" --out "$w/without" --no-sign > /dev/null
probe=yes; "$here/bundle.sh" --exe "$w/exe" --out "$w/probe" --name "Vulti Blood Probe" --id org.vulti.blood.probe --links --no-sign > /dev/null 2>&1 || probe=refused
[ $probe = refused ] || { echo "a probe claims links: NO"; exit 1; }
python3 - "$w" <<'P'
import plistlib, sys
def read(p): return plistlib.load(open(f"{sys.argv[1]}/{p}/Contents/Info.plist", "rb"))
app, plain = read("with/Vulti Blood.app"), read("without/Vulti Blood.app")
want = [{"CFBundleTypeRole": "Editor", "CFBundleURLName": "org.vulti.blood.otpauth", "CFBundleURLSchemes": ["otpauth"]}]
ok = app.get("CFBundleURLTypes") == want and "CFBundleURLTypes" not in plain and app["CFBundleVersion"] == plain["CFBundleVersion"] == "1"
print("otpauth: links are opt-in for generic builds and never claimed by a probe:", "yes" if ok else "NO"); sys.exit(not ok)
P
