#!/bin/zsh
# applocal.sh ROUNDS MS BUILD...: app.sh through the relay on this Mac held back MS each way; BUILD pg uses Go's map
W=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/relay; S=${W:h}
[ -n "${RELAY:-}" ] || exec $W/rl/with-relay.sh ${LIM:-1500} $0 $@
r=$1; ms=$2; shift 2; python3 $W/delay.py $RELAY $ms & d=$!; trap "kill $d" EXIT; trap "kill $d; exit 4" INT TERM HUP
for i in $(seq 50); do [ -e $RELAY/go.durl ] && break; sleep 0.1; done
for i in $(seq ${FIRST:-1} $r); do for b in $@; do k=blood; [ $b = pg ] && k=go; $W/app.sh $b L-$b-$i $(cat $RELAY/$k.durl); sleep 2; done; done
