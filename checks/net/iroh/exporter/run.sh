#!/bin/sh
# run.sh BLOOD RUST GO: what our TLS exports (blood/net/tls/exporter.blood) against Go's crypto/tls and rustls, over real connections on
# this machine: 6 cases with each of rustls' three suites and with Go. BLOOD is iroh_try, RUST vn-iroh, GO built from main.go. By loopback.sh.
set -u
here=$(dirname "$0") t=$(mktemp -d) bad=0
trap 'kill $p 2> /dev/null; rm -rf "$t"' EXIT
sh "$here/../relay/certs.sh" "$t" || exit 2
try() { # name port command
    name=$1 port=$2; shift 2; "$@" > "$t/s" 2>&1 & p=$!
    n=0; until grep -qs listening "$t/s" || [ $n = 100 ]; do sleep 0.05; n=$((n + 1)); done
    if out=$("$b" export $port "$t/ca.pem"); then echo "ok: $name: $out"; else echo "BAD: $name: $out"; bad=1; fi
    kill $p; wait $p 2> /dev/null; [ -z "${KEEP:-}" ] || cp "$t/s" "$KEEP.$port"
}
b=$1
for s in 0 1 2; do try "rustls, suite $s" 360$s "$2" export 360$s "$t/good.pem" "$t/good.key" $s; done
try Go 3610 "$3" 3610 "$t/good.pem" "$t/good.key"
exit $bad
