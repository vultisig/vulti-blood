#!/bin/zsh
# public.sh OUT ROUNDS PAIR... : shot.py through tc301a.ipn.dev (region.json as mac.sh wrote it), relay only, 10 s between runs. Counts itself in public-count.txt; stops at 90.
W=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/relay; S=${W:h}; cd $W; o=$1; r=$2; shift 2
n=$(awk '{s+=$1} END{print s+0}' public-count.txt 2>/dev/null); add=$(( r * $# + $(print -l ${@%%-*} | sort -u | wc -l) )); [ $((n+add)) -le 90 ] || { echo "over the budget: $n + $add"; exit 9; }
echo "$add C interface $o $(date +%H:%M:%S)" >> public-count.txt
export LT=/Users/dev/Dev/Vulti/vulti-blood/checks/net/libtailcat PYTHONDONTWRITEBYTECODE=1 TS_DEBUG_NEVER_DIRECT_UDP=1; unset SSL_CERT_FILE
sb=/Users/dev/Dev/Vulti/vulti-blood/reports/handoff/mac/first-build-probe-3/isolate-public.sb
exec sandbox-exec -D HOME=$HOME -f $sb env EXTRA="${EXTRA:-}" python3 -u $W/shot.py $S/tc/go/libtailcat.dylib ${BLOODLIB:-$S/a3/tc-blood/libtailcat.dylib} $S/tc/tc-mac/region.json $o $r 10 0 1 $@
