#!/bin/sh
# relay-live.sh BLOOD RUST RELAY: the Blood program and the real iroh 1.7.0 with each other through the real iroh-relay 1.7.0,
# 16 MiB there and back each time, once with a relay that has version 3 of its protocol and once with one that has 2 at most.
# Run it by loopback.sh. The relay speaks plain HTTP here.
set -u
b=$1 r=$2 relay=$3 t=$(mktemp -d) bad=0
trap 'kill $rp 2> /dev/null; rm -rf "$t"' EXIT
pair() {
    name=$1 want=$2; shift 2; s=""
    while [ "$1" != -- ]; do s="$s $1"; shift; done; shift
    $s > "$t/s" 2>&1 & pid=$!
    n=0; until grep -qs listening "$t/s" || [ $n = 200 ]; do sleep 0.05; n=$((n + 1)); done
    "$@" > "$t/c" 2>&1; c=$?
    if [ "$want" = ok ]; then wait $pid; s=$?; else kill $pid 2> /dev/null; wait $pid 2> /dev/null; s=0; fi
    if { [ "$want" = ok ] && [ $c = 0 ] && [ $s = 0 ]; } || { [ "$want" != ok ] && [ $c != 0 ] && cat "$t/s" "$t/c" | grep -q "$want"; }
    then echo "ok: $name"; else echo "BAD: $name (client $c, server $s)"; bad=1; fi
    sed 's/^/    /' "$t/s" "$t/c" | grep -v listening | cut -c1-200
}
for v in 2 3; do
    port=334$v u=http://127.0.0.1:334$v
    { echo 'enable_relay = true'; echo "http_bind_addr = \"127.0.0.1:$port\""; echo 'enable_metrics = false'; echo 'enable_quic_addr_discovery = false'
      [ $v = 2 ] || echo "relay_urls = [\"$u\"]"; } > "$t/relay$v.toml"
    "$relay" --dev --config-path "$t/relay$v.toml" > "$t/relay$v.log" 2>&1 & rp=$!
    sleep 0.5
    echo "a relay with version $v:"
    pair "Blood dials Blood" ok "$b" serve 1 0 30 $u -- "$b" dial 2 1 0 16777216 $u
    pair "Blood dials iroh"  ok env RELAY=$u "$r" serve 1 0 2 -- "$b" dial 2 1 0 16777216 $u
    pair "iroh dials Blood"  ok "$b" serve 1 0 30 $u -- env RELAY=$u "$r" dial 2 1 0
    pair "iroh dials iroh"   ok env RELAY=$u "$r" serve 1 0 2 -- env RELAY=$u "$r" dial 2 1 0
    kill $rp; wait $rp 2> /dev/null
done
exit $bad
