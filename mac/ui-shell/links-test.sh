#!/bin/sh
# Which bundle of bundle.sh claims otpauth: links: the app's own, and no probe's. Needs no Mac.
set -eu
here=$(cd "$(dirname "$0")" && pwd); w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
printf x > "$w/exe"
"$here/bundle.sh" --exe "$w/exe" --out "$w/app" --no-sign > /dev/null
"$here/bundle.sh" --exe "$w/exe" --out "$w/probe" --name "Vulti Blood Probe" --id org.vulti.blood.probe --no-sign > /dev/null
python3 - "$w" <<'P'
import plistlib, sys
def read(p): return plistlib.load(open(f"{sys.argv[1]}/{p}/Contents/Info.plist", "rb"))
app, probe = read("app/Vulti Blood.app"), read("probe/Vulti Blood Probe.app")
want = [{"CFBundleTypeRole": "Editor", "CFBundleURLName": "org.vulti.blood.otpauth", "CFBundleURLSchemes": ["otpauth"]}]
ok = app.get("CFBundleURLTypes") == want and "CFBundleURLTypes" not in probe and app["CFBundleVersion"] == probe["CFBundleVersion"] == "1"
print("the app claims otpauth: links and a probe does not:", "yes" if ok else "NO"); sys.exit(not ok)
P
