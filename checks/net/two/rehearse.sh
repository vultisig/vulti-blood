#!/bin/sh
# rehearse.sh VULTI_UI NEW_FOLDER ROUNDS      both halves on this machine, by iroh over relays of its own; no public relay sees anything of it:
#   DELAY=50 checks/net/iroh/app/pair.sh IROH_RELAY checks/net/two/rehearse.sh ...
set -u
here=$(cd "$(dirname "$0")" && pwd); ui=$1; d=$2; n=$3; m=${MODE:-i}; mkdir "$d" || exit 2
VULTI_NET=$m python3 -I "$here/make.py" "$ui" "$d/v" || exit 1
t=$(( ($(date +%s) + 8) * 1000 )); for w in a b; do g=47823; [ $w = a ] || g=47824; GID=$g python3 -I "$here/half.py" "$ui" "$d/v/$w" $w "$m" $t "$d/out-$w" "$n" > "$d/$w.txt" 2>&1 & done; wait
cat "$d/a.txt" "$d/b.txt"; python3 -I "$here/join.py" "$d/out-a" "$d/out-b"
