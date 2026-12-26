#!/bin/sh
# The same as speed.sh, over TLS, and the handshake alone: speed-tls.sh TAILCAT PEER SCRATCH [TIMES]. Needs root.
set -u
here=$(cd "$(dirname "$0")" && pwd)
if [ "${VN_INSIDE:-}" != 1 ]; then VN_INSIDE=1 exec "$here/../tailcat-peer/loopback.sh" "$0" "$@"; fi
tool=$1; peer=$2; mkdir -p "$3"; cd "$3" || exit 1; size=67108864
umask 077; rm -f real.json blood.txt blood.json fifo; mkfifo fifo
"$peer" serve -file real.json <fifo >real.txt 2>&1 & server=$!
exec 3>fifo
wait_for() { i=0; while [ ! -s "$1" ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i + 1)); done; }
wait_for real.json
field() { python3 -I -c 'import json,sys; print(json.load(open("real.json"))[sys.argv[1]])' "$1"; }
port=$(field derp_tls_port); field derp_tls_cert >root.pem; field address >address.txt
export SSL_CERT_FILE=$PWD/root.pem
"$tool" serve blood.txt "$port" 300 root.pem >serve.txt 2>&1 & s=$!
wait_for blood.txt
python3 -I -c 'import json; json.dump({"address": open("blood.txt").read().strip()}, open("blood.json", "w"))'
uptime
for t in $(seq "${4:-3}"); do
    echo "Go:    $("$peer" shake -size 500 -file real.json)"
    echo "Blood: $("$tool" shake "$port" 500 root.pem)"
    echo "real to real:   $(timeout 60 "$peer" dial -relayed -size $size -file real.json 2>&1 | grep -o 'equal=.*')"
    echo "real to Blood:  $(timeout 60 "$peer" dial -relayed -size $size -file blood.json 2>&1 | grep -o 'equal=.*')"
    echo "Blood to real:  $(timeout 60 "$tool" dial address.txt "$port" $size 1 root.pem 2>&1 | grep -E 'connection|failed')"
    echo "Blood to Blood: $(timeout 60 "$tool" dial blood.txt "$port" $size 1 root.pem 2>&1 | grep -E 'connection|failed')"
done
kill $s; exec 3>&-; wait $server
