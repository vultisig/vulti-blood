#!/bin/zsh
# with-relay.sh LIMIT_SECONDS CMD...: the relay up, CMD run with a hard limit, both ended by pid on every way out. RELAY is the relay's folder.
M=${0:A:h}; lim=$1; shift; export RELAY=$M/run.$$; mkdir -p $RELAY; mkfifo $RELAY/in; child=; relay=; guard=
stop(){ for p in $child $guard $relay; do kill -KILL $p 2>/dev/null; done; }
trap stop EXIT; trap 'stop; exit 4' INT TERM HUP
$M/bench-relay $RELAY < $RELAY/in & relay=$!; exec 9> $RELAY/in
for i in $(seq 100); do [ -e $RELAY/ready ] && break; sleep 0.1; done
export SSL_CERT_FILE=$RELAY/root.pem
"$@" 9>&- & child=$!
( for i in $(seq $((lim * 2))); do sleep 0.5; done; kill -KILL $child ) >/dev/null 2>&1 9>&- & guard=$!
wait $child; r=$?; exec 9>&-; exit $r
