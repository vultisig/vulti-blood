#!/bin/sh
# Blood and the real tailcat over TLS to Tailscale's own DERP server on 127.0.0.1, in a network namespace with loopback
# alone (needs root): tls.sh TAILCAT PEER SCRATCH. About 20 s. The relay's certificate comes from a root made for the run;
# both clients check it.
set -u
here=$(cd "$(dirname "$0")" && pwd)
if [ "${VN_INSIDE:-}" != 1 ]; then VN_INSIDE=1 exec "$here/../tailcat-peer/loopback.sh" "$0" "$@"; fi
tool=$1; peer=$2; mkdir -p "$3"; cd "$3" || exit 1
umask 077; rm -f real.json blood.txt blood.json fifo; mkfifo fifo
"$peer" serve -file real.json <fifo >real.txt 2>&1 & server=$!
exec 3>fifo
wait_for() { i=0; while [ ! -s "$1" ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i + 1)); done; }
wait_for real.json
field() { python3 -I -c 'import json,sys; print(json.load(open("real.json"))[sys.argv[1]])' "$1"; }
port=$(field derp_tls_port); field derp_tls_cert >root.pem; field address >address.txt
bad=0
ok() { if [ "$1" = 0 ]; then echo "ok      $2"; else echo "FAILED  $2"; bad=1; fi; }
timeout 30 "$tool" dial address.txt "$port" 1048576 2 root.pem >dial.txt 2>&1; ok $? "Blood dials the real server: 1 MiB each way, both ports"; cat dial.txt
timeout 30 "$tool" dial address.txt "$port" 67108864 1 root.pem >big.txt 2>&1; ok $? "64 MiB each way"; cat big.txt
timeout 30 "$tool" dial address.txt "$port" 100 1 root.pem other.example >other.txt 2>&1
grep -q '^failed: TLS: Error.BadCertificate' other.txt; ok $? "a certificate for another host is refused"
timeout 30 "$tool" dial address.txt "$port" 100 1 /etc/ssl/certs/ca-certificates.crt >public.txt 2>&1
grep -q '^failed: TLS: Error.BadCertificate' public.txt; ok $? "a root that is not among the system's is refused"
"$tool" serve blood.txt "$port" 60 root.pem >serve.txt 2>&1 & s=$!
wait_for blood.txt
python3 -I -c 'import json; json.dump({"address": open("blood.txt").read().strip()}, open("blood.json", "w"))'
SSL_CERT_FILE=$PWD/root.pem timeout 30 "$peer" dial -relayed -file blood.json >real-dial.txt 2>&1; ok $? "the real client dials Blood, and checks the relay too"; cat real-dial.txt
SSL_CERT_FILE=/dev/null timeout 30 "$peer" dial -relayed -file blood.json >real-other.txt 2>&1; [ $? != 0 ]; ok $? "without the root it does not"
kill $s; exec 3>&-; wait $server
exit $bad
