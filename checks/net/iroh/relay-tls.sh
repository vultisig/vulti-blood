#!/bin/sh
# relay-tls.sh BLOOD RUST RELAY: the Blood program and the real iroh 1.7.0 through the real iroh-relay 1.7.0 by HTTPS, 16 MiB there
# and back; and relays whose certificate is wrong, which both must refuse. Run it by loopback.sh. Certificates: relay/certs.sh.
set -u
here=$(dirname "$0") b=$1 r=$2 relay=$3 t=$(mktemp -d) bad=0 pids=
trap 'kill $pids 2> /dev/null; rm -rf "$t"' EXIT
sh "$here/relay/certs.sh" "$t" || exit 2
export CA="$t/ca.pem"
start() { # name port
    u=https://localhost:$2
    { echo 'enable_relay = true'; echo "http_bind_addr = \"127.0.0.1:$(($2 + 100))\""; echo 'enable_metrics = false'; echo 'enable_quic_addr_discovery = false'
      echo "relay_urls = [\"$u\"]"; echo '[tls]'; echo "https_bind_addr = \"127.0.0.1:$2\""; echo 'hostname = "localhost"'; echo 'cert_mode = "Manual"'
      echo "manual_cert_path = \"$t/$1.pem\""; echo "manual_key_path = \"$t/$1.key\""; echo 'prod_tls = false'; } > "$t/$1.toml"
    "$relay" --config-path "$t/$1.toml" > "$t/$1.log" 2>&1 & pids="$pids $!"
}
pair() {
    name=$1; shift; s=""
    while [ "$1" != -- ]; do s="$s $1"; shift; done; shift
    $s > "$t/s" 2>&1 & pid=$!
    n=0; until grep -qs listening "$t/s" || [ $n = 200 ]; do sleep 0.05; n=$((n + 1)); done
    "$@" > "$t/c" 2>&1; c=$?; wait $pid; s=$?
    if [ $c = 0 ] && [ $s = 0 ]; then echo "ok: $name"; else echo "BAD: $name (client $c, server $s)"; bad=1; fi
    sed 's/^/    /' "$t/s" "$t/c" | grep -v listening | cut -c1-200
}
refused() { # name, words, command
    name=$1 want=$2; shift 2
    "$@" > "$t/c" 2>&1; c=$?
    if [ $c != 0 ] && grep -q "$want" "$t/c"; then echo "ok: $name is refused"; else echo "BAD: $name (exit $c)"; bad=1; fi
    sed 's/^/    /' "$t/c" | cut -c1-200
}
start good 3350; start other 3351; start old 3352; start self 3353; sleep 0.6
u=https://localhost:3350 i=https://127.0.0.1:3350
pair "Blood dials Blood" "$b" serve 1 0 30 $u,$CA -- "$b" dial 2 1 0 16777216 $u,$CA
pair "Blood dials iroh"  env RELAY=$u "$r" serve 1 0 2 -- "$b" dial 2 1 0 16777216 $u,$CA
pair "iroh dials Blood"  "$b" serve 1 0 30 $u,$CA -- env RELAY=$u "$r" dial 2 1 0
pair "iroh dials iroh"   env RELAY=$u "$r" serve 1 0 2 -- env RELAY=$u "$r" dial 2 1 0
# The relay knows itself as localhost and gets another URL here: only the login by what TLS exports, which has no URL, gets in.
pair "Blood dials Blood, by the relay's address" "$b" serve 1 0 30 $i,$CA -- "$b" dial 2 1 0 65536 $i,$CA
pair "iroh dials Blood, by the relay's address"  "$b" serve 1 0 30 $i,$CA -- env RELAY=$i "$r" dial 2 1 0
for c in "other 3351 another name" "old 3352 an old certificate" "self 3353 an unknown root"; do
    set -- $c; port=$2; shift 2; what="$*"
    refused "$what, Blood" "BadCertificate" "$b" dial 2 1 0 16 https://localhost:$port,$CA
    refused "$what, iroh" "no relay lets us in" env RELAY=https://localhost:$port "$r" dial 2 1 0
done
exit $bad
