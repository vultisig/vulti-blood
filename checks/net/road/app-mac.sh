#!/bin/sh
# On a Mac: the Blood app's scripts for two and three devices over Bonjour, then the Blood app beside the Swift one.
#   app-mac.sh VULTI_UI BASE SCRATCH [A3]
# VULTI_UI: the app built for this Mac from this commit. BASE: the folder walk.sh made its base in. SCRATCH: a new folder. A3: attempt 3's
# folder, with probe/run.sh, pr/bin and vaults/v2-base; without it the first part alone. Test vaults and software keys only. The local network
# alone: no tailcat, no relay. Bonjour types and ports of their own in both parts: the experiment's
# signed app, which a person may have open, hears nothing of it.
set -eu
here=$(cd "$(dirname "$0")" && pwd); ui=$here/../../../blood/ui_app; R=$here/../../../reports/handoff/mac/first-build-probe-3/scripts
app=$(cd "$(dirname "$1")" && pwd)/$(basename "$1"); base=$(cd "$2" && pwd); mkdir "$3"; out=$(cd "$3" && pwd); a3=${4:-}
# macOS has no `timeout`: the same by an alarm, which an exec keeps.
mkdir "$out/bin"
command -v timeout >/dev/null || { printf '#!/usr/bin/perl\nalarm shift; exec @ARGV or die;\n' >"$out/bin/timeout"; chmod +x "$out/bin/timeout"; }
export PATH="$out/bin:$PATH" VULTI_NET=l
bad=0
said() { echo "$1: $(cat "$2"/*.log | grep -c ' *ok  ') lines went well, $(cat "$2"/*.log | grep -c 'FAIL') did not"; ! grep -H 'FAIL\|TRAP\|blood trap\|LIMIT' "$2"/*.log || bad=1; }

echo "== the Blood app with itself"
export VULTI_KIND=_vbroad._tcp VULTI_PORT=47853
sh "$ui/pair.sh" "$app" "$base" "$out/pair" || bad=1
sh "$ui/trio.sh" "$app" "$out/trio" || bad=1
mkdir "$out/sync"; export VULTI_XFER="$out/pair/a"
VULTI_NAME="Mac A" timeout 90 "$app" walk "$out/pair/a" "$here/scripts/syncA.txt" >"$out/sync/A.log" 2>&1 & a=$!
VULTI_NAME="Mac B" timeout 90 "$app" walk "$out/pair/b" "$here/scripts/syncB.txt" >"$out/sync/B.log" 2>&1 & b=$!
wait $a || bad=1; wait $b || bad=1; said "automatic sync" "$out/sync"
[ -n "$a3" ] || exit $bad

# A type that attempt 3's bundles name in their Info.plist; run.sh hands the second word to the Swift app.
export VULTI_KIND=_vbtesta._tcp VULTI_PROBE_TYPE=_vbtesta._tcp VULTI_PORT=47833
# One device by the Blood app, the other by the Swift one. $1: whose side Blood has. The pictures of codes pass through one folder.
blood() { VULTI_XFER="$x" VULTI_NAME="Test Mac $1" timeout 90 "$app" walk "$out/$d/blood" "$2" >"$l/$3-$1-blood.log" 2>&1; }
swift() { sed "s|/[^	]*/xfer/|$x/|; s|	/x/|	$x/|" "$2" >"$l/$3-$1.txt"; "$a3/probe/run.sh" "road-$d-$3-$1" "road-$d" "$l/$3-$1.txt" "$1" 90 >"$l/$3-$1-swift.log" 2>&1; }
both() { # NAME SCRIPT_A SCRIPT_B
    if [ "$d" = blood-first ]; then blood A "$2" "$1" & a=$!; swift B "$3" "$1" & b=$!; else swift A "$2" "$1" & a=$!; blood B "$3" "$1" & b=$!; fi
    wait $a || bad=1; wait $b || bad=1
}
for d in blood-first swift-first; do
    echo "== $d: that app has the vault, the other joins"
    x=$out/$d/x; l=$out/$d/log; mkdir -p "$x" "$l"; rm -rf "$a3/vaults/road-$d"
    if [ "$d" = blood-first ]; then
        cp -R "$base/base" "$out/$d/blood"; cp "$base/base/picture.png" "$x/"; mkdir "$a3/vaults/road-$d"
        sed '/^compare/q' "$R/login.txt" >"$out/$d/first.txt"
        blood A "$out/$d/first.txt" one || bad=1; blood A "$ui/scripts/second.txt" two || bad=1
    else cp -R "$a3/vaults/v2-base" "$a3/vaults/road-$d"; cp "$a3/xfer/picture.png" "$x/"; mkdir "$out/$d/blood"; fi
    both add "$R/addA.txt" "$R/addB.txt"
    both unlock "$R/unlockA.txt" "$R/unlockB.txt"
    sed 's/Linked to Mac/Linked to Test Mac/; /^#/d' "$here/scripts/syncA.txt" >"$out/$d/syncA.txt"; sed 's/Linked to Mac/Linked to Test Mac/' "$here/scripts/syncB.txt" >"$out/$d/syncB.txt"
    both sync "$out/$d/syncA.txt" "$out/$d/syncB.txt"
    said "$d" "$l"
    # The test vaults and every picture of a code go; the logs stay.
    rm -rf "${x:?}" "$out/$d/blood" "$a3/vaults/road-$d"
done
exit $bad
