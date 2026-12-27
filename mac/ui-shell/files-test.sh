#!/bin/sh
# bundle.sh offers the app for files with --files alone, with the very types of the released app, and never for a probe. Needs no Mac.
#   mac/ui-shell/files-test.sh <apple/Mac/Info.plist of vultisig/vulti>
set -eu
here=$(cd "$(dirname "$0")" && pwd); w=$(mktemp -d); trap 'rm -rf "$w"' EXIT; theirs=${1:?the Info.plist of the released app}
printf x > "$w/exe"
"$here/bundle.sh" --exe "$w/exe" --out "$w/with" --screens --files --no-sign > /dev/null
"$here/bundle.sh" --exe "$w/exe" --out "$w/without" --screens --no-sign > /dev/null
if "$here/bundle.sh" --exe "$w/exe" --out "$w/probe" --name "Vulti Blood Probe" --id org.vulti.blood.probe --files --no-sign > /dev/null 2>&1; then echo "a probe takes files: NO"; exit 1; fi
python3 - "$w" "$theirs" <<'P'
import glob, plistlib, sys
def read(p): return plistlib.load(open(glob.glob(p)[0], "rb"))
app, plain, theirs = read(f"{sys.argv[1]}/with/*.app/Contents/Info.plist"), read(f"{sys.argv[1]}/without/*.app/Contents/Info.plist"), read(sys.argv[2])
types = app.pop("CFBundleDocumentTypes")
ok = types == theirs["CFBundleDocumentTypes"] and all(t["LSHandlerRank"] == "Alternate" for t in types) and app == plain
print("files are taken with --files alone, as the released app takes them, and never by a probe:", "yes" if ok else "NO"); sys.exit(not ok)
P
