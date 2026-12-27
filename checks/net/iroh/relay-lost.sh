#!/bin/sh
# relay-lost.sh BLOOD RUST RELAY [ROUNDS [WHAT]]: the relay ends or freezes in the middle of a connection, which has to go on when it is back. One byte
# goes there and back every 100 ms; the longest wait for one is told, beside the real iroh's. Run it by loopback.sh. All at once, some 25 s.
#   ended   killed after 1.5 s, and there again 3 s later    tls   the same by HTTPS    frozen   stopped for 9 s
set -u
here=$(dirname "$0") b=$1 r=$2 relay=$3 t=$(mktemp -d)
trap 'kill -CONT $(cat "$t"/*.pid) 2> /dev/null; kill $(cat "$t"/*.pid) 2> /dev/null; rm -rf "$t"' EXIT
sh "$here/relay/certs.sh" "$t" || exit 2
run() { ( # what client server port
    n=$1-$2-$3-$4 p=$4 u=http://127.0.0.1:$4; [ "$1" = tls ] && u=https://localhost:$4
    { echo 'enable_relay = true'; echo "http_bind_addr = \"127.0.0.1:$([ "$1" = tls ] && echo $((p + 200)) || echo $p)\""; echo 'enable_metrics = false'
      echo 'enable_quic_addr_discovery = false'; echo "relay_urls = [\"$u\"]"
      [ "$1" != tls ] || { echo '[tls]'; echo "https_bind_addr = \"127.0.0.1:$p\""; echo 'hostname = "localhost"'; echo 'cert_mode = "Manual"'
        echo "manual_cert_path = \"$t/good.pem\""; echo "manual_key_path = \"$t/good.key\""; echo 'prod_tls = false'; }; } > "$t/$n.toml"
    up() { "$relay" $([ "$1" = tls ] || echo --dev) --config-path "$t/$n.toml" >> "$t/$n.log" 2>&1 & rp=$!; echo $rp > "$t/$n.pid"; }
    up $1; sleep 0.6
    export RELAY=$u CA=$t/ca.pem; ours=$u; [ "$1" = tls ] && ours=$u,$CA
    if [ $3 = Blood ]; then "$b" serve 1 0 40 $ours; else "$r" serve 1 0 2; fi > "$t/$n.s" 2>&1 & sp=$!
    k=0; until grep -qs listening "$t/$n.s" || [ $k = 100 ]; do sleep 0.05; k=$((k + 1)); done
    if [ $2 = Blood ]; then "$b" beat 2 1 0 60 $ours; else "$r" beat 2 1 60; fi > "$t/$n.c" 2>&1 & cp=$!
    sleep 1.5
    if [ $1 = frozen ]; then kill -STOP $rp; sleep 9; kill -CONT $rp; else kill -9 $rp; wait $rp 2> /dev/null; sleep 3; up $1; fi
    date +"there again at %s%3N" > "$t/$n.t"
    wait $cp; c=$?; wait $sp; s=$?
    { if [ $c = 0 ] && [ $s = 0 ]; then echo "ok: $1, $2 to $3: $(grep -h 'longest' "$t/$n.c")"; else echo "BAD: $1, $2 to $3 (client $c, server $s)"; fi
      grep -hE 'lost|back at|there again|failed|Error' "$t/$n.s" "$t/$n.c" "$t/$n.t" | sort -t t -k 3 | sed 's/^/    /'; } > "$t/$n.out"
) & }
p=3400
for _ in $(seq ${4:-1}); do for what in ${5:-ended tls frozen}; do for pair in "Blood Blood" "Blood iroh" "iroh Blood" "iroh iroh"; do
    run $what $pair $p; jobs="${jobs:-} $!"; p=$((p + 1)); done; done; done
wait $jobs
[ "${4:-1}" = 1 ] && cat "$t"/ended*.out "$t"/tls*.out "$t"/frozen*.out 2> /dev/null
grep -h BAD "$t"/*.out
for what in ${5:-ended tls frozen}; do for pair in Blood-Blood Blood-iroh iroh-Blood iroh-iroh; do
    echo "$what $pair, longest wait in ms: $(sed -n 's/.*longest wait \([0-9]*\) ms/\1/p' "$t"/$what-$pair-*.out | sort -n | tr '\n' ' ')"; done; done
! grep -q BAD "$t"/*.out
