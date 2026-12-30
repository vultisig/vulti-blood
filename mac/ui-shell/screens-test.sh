#!/bin/sh
# bundle.sh --screens: the app of the screens has its own name, id, group and helpers. Needs no Mac.
#   mac/ui-shell/screens-test.sh
set -eu
here=$(cd "$(dirname "$0")" && pwd); w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
name=$("$here/own-name.sh" NAME); id=$("$here/own-name.sh" ID); bad=0
printf 'program' > "$w/exe"; mkdir "$w/ours" "$w/theirs"
printf 'x%s\0y' "/Library/Application Support/$name" > "$w/ours/vulti-mcp"; printf 'x%s\0y' "/Library/Application Support/Vulti Blood" > "$w/theirs/vulti-mcp"
make() { o=$1; shift; "$here/bundle.sh" --exe "$w/exe" --out "$w/$o" --no-sign "$@" > "$w/said" 2>&1; }
yes() { if "$@"; then echo "$what: yes"; else echo "$what: NO"; bad=1; fi; }
no() { if "$@"; then echo "$what: NOT REFUSED"; bad=1; else echo "$what: refused"; fi; }
what="the bundle is made"; yes make good --screens --helper "$w/ours/vulti-mcp"
# Without a profile it is given no group: its keys go to the login keychain (bundle.sh).
what="its name and id are its own, and it names no group without a profile"; yes python3 - "$w/good/$name.app/Contents/Info.plist" "$name" "$id" <<'P'
import plistlib, sys
p = plistlib.load(open(sys.argv[1], "rb"))
sys.exit(not ([p["CFBundleName"], p["CFBundleDisplayName"], p["CFBundleIdentifier"]] == [sys.argv[2], *sys.argv[2:]] and "VultiAppGroup" not in p and "VultiSharedKeychainGroup" not in p))
P
what="it may use the app's Bonjour type and the tests'"; yes python3 - "$w/good/$name.app/Contents/Info.plist" "$here/../../blood/ui_app/core/way_out.blood" <<'P'
import plistlib, re, sys
p, t = plistlib.load(open(sys.argv[1], "rb")), open(sys.argv[2]).read()
sys.exit(p["NSBonjourServices"] != [re.search(rf'(?m)^pub const {n}: str = "(.*)"$', t)[1] for n in ("NEARBY", "TESTS")])
P
what="a helper that talks to another app's folder"; no make theirs --screens --helper "$w/theirs/vulti-mcp"
what="another id"; no make id --screens --id org.vulti.blood
what="another name"; no make name --screens --name "Vulti Blood"
exit $bad
