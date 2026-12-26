#!/bin/sh
# The Blood app's own scripts for two and three devices, over the network instead of a folder: app.sh GO.so PEER VULTI_UI BASE SCRATCH [WAYS ...]
# VULTI_UI: the app with app.link.Real in it. BASE: the folder walk.sh made its base in. WAYS, each a round of all scripts: `l` the local
# network, `t` tailcat, `tr` tailcat by the relay alone, `lt` both. In a network that is loopback alone, with a relay of its own. Needs root.
set -eu
here=$(cd "$(dirname "$0")" && pwd); ui=$here/../../../blood/ui_app
go=$(realpath "$1"); peer=$(realpath "$2"); app=$(realpath "$3"); base=$(realpath "$4"); mkdir -p "$5"; out=$(realpath "$5"); shift 5
[ $# -gt 0 ] || set -- l tr t lt
bad=0
for w in "$@"; do
    rm -rf "$out/$w"; mkdir -p "$out/$w"
    echo "== $w"
    # shellcheck disable=SC2016
    LIGHT=1 "$here/../libtailcat/live.sh" "$go" "$go" "$peer" "$out/$w/relay" with sh -c '
        export VULTI_NET=$1 VULTI_AREA=$PWD/real.json VULTI_ROOTS=$PWD/root.pem
        r=0; sh "$2/pair.sh" "$3" "$4" "$5/pair" || r=1; [ ! -f "$2/trio.sh" ] || sh "$2/trio.sh" "$3" "$5/trio" || r=1
        # Then a device that locks: it finds the open one by itself (automatic sync), without a code.
        export VULTI_XFER=$5/pair/a; for x in A B; do VULTI_NAME="Mac $x" timeout 60 "$3" walk "$5/pair/$(echo $x | tr AB ab)" "$6/sync$x.txt" >"$5/sync$x.log" 2>&1 & done; wait
            echo "automatic sync: $(cat "$5"/sync?.log | grep -c "^ok  ") lines went well, $(cat "$5"/sync?.log | grep -c "^FAIL") did not"; ! grep -h "^FAIL" "$5"/sync?.log || r=1
        exit $r' - "$w" "$ui" "$app" "$base" "$out/$w" "$here/scripts" || bad=1
done
exit $bad
