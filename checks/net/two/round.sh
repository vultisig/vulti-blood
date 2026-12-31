#!/bin/sh
# round.sh PLACE BIN FOLDER ROUNDS PARTS WAYS BUILD...   far.py's parts for several builds by turns, so that the hour is the same for each. Run on c, in tmux.
# FROM=2 begins at the second round. PARTS: all, or away for the two that need a third machine. The lock is taken by far.py for each part alone: between two of them another session has its turn.
set -u
place=$1 bin=$2 new=$3 rounds=$4 parts=$5 ways=$6; shift 6
go() { env $extra python3 -I "$bin/far.py" "$place" "$bin/$b" "$bin/tools" "$new" "$@" 2>&1 | cut -c1-900; }
extra=LOGINS=1000
for r in $(seq "${FROM:-1}" "$rounds"); do for w in $ways; do for b in "$@"; do
    echo "== round $r, $w, $b, $(date -u +%T)"
    if [ "$parts" = all ]; then
        go save "$w" 10; go code "$w" 5; extra="LOGINS=1000 EACH=12 KB=1000"; go file "$w" 4; extra="LOGINS=1000 EACH=35 KB=10000"; go file "$w" 4; extra=LOGINS=1000; go beside "$w" 3; go open "$w" 1
    else export FIRST=$((r - 1)) MOVER=$(echo a b a | cut -d' ' -f$(( (r - 1) % 3 + 1 ))); go travel "$w" 1; go away "$w" 1; fi
done; done; done
echo "== done $(date -u +%T)"
