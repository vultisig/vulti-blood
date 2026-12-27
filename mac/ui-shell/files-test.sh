#!/bin/sh
# bundle.sh offers the app of the screens for files, with the very types of the released app; not with --no-files, not another app unasked, and never a probe. Needs no Mac.
#   mac/ui-shell/files-test.sh <apple/Mac/Info.plist of vultisig/vulti>
set -eu
here=$(cd "$(dirname "$0")" && pwd); w=$(mktemp -d); trap 'rm -rf "$w"' EXIT; theirs=${1:?the Info.plist of the released app}
printf x > "$w/exe"
"$here/bundle.sh" --exe "$w/exe" --out "$w/with" --screens --no-sign > /dev/null
"$here/bundle.sh" --exe "$w/exe" --out "$w/without" --screens --no-files --no-sign > /dev/null
"$here/bundle.sh" --exe "$w/exe" --out "$w/other" --name "Vulti Blood Probe" --id org.vulti.blood.probe --no-sign > /dev/null
if "$here/bundle.sh" --exe "$w/exe" --out "$w/probe" --name "Vulti Blood Probe" --id org.vulti.blood.probe --files --no-sign > /dev/null 2>&1; then echo "a probe takes files: NO"; exit 1; fi
python3 - "$w" "$theirs" <<'P'
import glob, plistlib, sys
def read(p): return plistlib.load(open(glob.glob(p)[0], "rb"))
app, plain, theirs = read(f"{sys.argv[1]}/with/*.app/Contents/Info.plist"), read(f"{sys.argv[1]}/without/*.app/Contents/Info.plist"), read(sys.argv[2])
other = read(f"{sys.argv[1]}/other/*.app/Contents/Info.plist")
types = app.pop("CFBundleDocumentTypes")
ok = types == theirs["CFBundleDocumentTypes"] and all(t["LSHandlerRank"] == "Alternate" for t in types) and app == plain and "CFBundleDocumentTypes" not in other and not any("CFBundleURLTypes" in p for p in (app, plain, other))
print("the app of the screens takes files as the released app does, --no-files leaves that out, a probe never does, and no links are claimed:", "yes" if ok else "NO"); sys.exit(not ok)
P
