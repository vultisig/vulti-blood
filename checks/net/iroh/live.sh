#!/bin/sh
# live.sh BLOOD RUST: the Blood program (`tool`) and the real iroh 1.7.0 (`src/main.rs`) with each other, 16 MiB there and
# back each time, and what has to be refused. Run it by loopback.sh: 127.0.0.1 is all it needs.
set -u
b=$1 r=$2 t=$(mktemp -d) bad=0 port=47000
trap 'rm -rf "$t"' EXIT
# pair NAME WANT SERVER... -- CLIENT...: WANT is ok, or a text that has to be in what either side says.
pair() {
    name=$1 want=$2; shift 2; port=$((port + 1)); s=""
    while [ "$1" != -- ]; do s="$s $1"; shift; done; shift
    $(echo "$s" | sed "s/PORT/$port/") > "$t/s" 2>&1 & pid=$!
    n=0; until grep -qs listening "$t/s" || [ $n = 100 ]; do sleep 0.05; n=$((n + 1)); done
    $(echo "$*" | sed "s/PORT/$port/") > "$t/c" 2>&1; c=$?
    if [ "$want" = ok ]; then wait $pid; s=$?; else sleep 0.3; kill $pid 2> /dev/null; wait $pid 2> /dev/null; s=0; fi
    if { [ "$want" = ok ] && [ $c = 0 ] && [ $s = 0 ]; } || { [ "$want" != ok ] && [ $c != 0 ] && cat "$t/s" "$t/c" | grep -q "$want"; }
    then echo "ok: $name"; else echo "BAD: $name (client $c, server $s)"; bad=1; fi
    sed 's/^/    /' "$t/s" "$t/c" | grep -v listening | cut -c1-230
}
pair "Blood dials Blood"            ok "$b" serve 1 PORT 30         -- "$b" dial 2 1 PORT 16777216
pair "Blood dials iroh"             ok "$r" serve 1 PORT 2          -- "$b" dial 2 1 PORT 16777216
pair "iroh dials Blood"             ok "$b" serve 1 PORT 30         -- "$r" dial 2 1 PORT
pair "Blood dials X25519 alone"     ok "$r" serve 1 PORT 2 plain    -- "$b" dial 2 1 PORT 16777216
pair "X25519 alone dials Blood"     ok "$b" serve 1 PORT 30         -- "$r" dial 2 1 PORT plain
pair "Blood refuses another iroh"   "UnknownIssuer\|not trusted\|refused" "$r" serve 1 PORT 2 -- "$b" dial 2 3 PORT 1
pair "iroh refuses another Blood"   "UnknownIssuer" "$b" serve 1 PORT 5 -- "$r" dial 2 3 PORT
exit $bad
