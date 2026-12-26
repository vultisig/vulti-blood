#!/bin/sh
# Transfers with the real tailcat while the relay's connections are cut every 700 ms, plain and over TLS, in a network
# namespace with loopback alone (needs root): rejoin.sh TAILCAT PEER SCRATCH. About 1 minute.
set -u
here=$(cd "$(dirname "$0")" && pwd)
if [ "${VN_INSIDE:-}" != 1 ]; then VN_INSIDE=1 exec "$here/../tailcat-peer/loopback.sh" "$0" "$@"; fi
tool=$1; peer=$2; mkdir -p "$3"; cd "$3" || exit 1
umask 077; rm -f real.json blood.txt blood.json port.* fifo; mkfifo fifo
"$peer" serve -file real.json <fifo >real.txt 2>&1 & server=$!
exec 3>fifo
wait_for() { i=0; while [ ! -s "$1" ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i + 1)); done; }
wait_for real.json
field() { python3 -I -c 'import json,sys; print(json.load(open("real.json"))[sys.argv[1]])' "$1"; }
field derp_tls_cert >root.pem; field address >address.txt
python3 -I "$here/dropper.py" "$(field derp_plain_port)" 700 port.plain & d1=$!
python3 -I "$here/dropper.py" "$(field derp_tls_port)" 700 port.tls & d2=$!
wait_for port.plain; wait_for port.tls
bad=0
ok() { if [ "$1" = 0 ]; then echo "ok      $2"; else echo "FAILED  $2"; bad=1; fi; }
timeout 60 "$tool" dial address.txt "$(cat port.plain)" 67108864 1 >plain.txt 2>&1; ok $? "Blood dials the real server, plain: 64 MiB each way"; cat plain.txt
timeout 60 "$tool" dial address.txt "$(cat port.tls)" 67108864 1 root.pem >tls.txt 2>&1; ok $? "the same over TLS"; cat tls.txt
"$tool" serve blood.txt "$(cat port.tls)" 60 root.pem >serve.txt 2>&1 & s=$!
wait_for blood.txt
python3 -I -c 'import json; json.dump({"address": open("blood.txt").read().strip()}, open("blood.json", "w"))'
# Its address names the same forwarder, so the real client is cut off as well.
SSL_CERT_FILE=$PWD/root.pem timeout 60 "$peer" dial -relayed -size 16777216 -file blood.json >real-dial.txt 2>&1; ok $? "the real client dials Blood, both cut off: 16 MiB each way"; cat real-dial.txt
kill $s $d1 $d2; exec 3>&-; wait $server
exit $bad
