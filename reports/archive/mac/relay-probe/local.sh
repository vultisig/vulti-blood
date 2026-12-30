#!/bin/zsh
# local.sh OUT ROUNDS GAP DELAY TRACE PAIR... : shot.py through the relay on this Mac, DELAY ms each way
W=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/relay; S=${W:h}
[ -n "${RELAY:-}" ] || exec $W/rl/with-relay.sh ${LIM:-100} $0 $@
python3 -c 'import json,sys;json.dump({k:json.load(open(sys.argv[1]+"/"+k+".json")) for k in("go","blood")},open(sys.argv[2],"w"))' $RELAY $W/local.json
export LT=/Users/dev/Dev/Vulti/vulti-blood/checks/net/libtailcat PYTHONDONTWRITEBYTECODE=1
export TS_DEBUG_NEVER_DIRECT_UDP=1
o=$1; shift; exec env EXTRA="${EXTRA:-}" sandbox-exec -D HOME=$HOME -f $S/tc/meas/iso.sb python3 -u $W/shot.py $S/tc/go/libtailcat.dylib ${BLOODLIB:-$S/a3/tc-blood-ssl/libtailcat.dylib} $W/local.json $o $@
