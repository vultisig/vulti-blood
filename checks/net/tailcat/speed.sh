#!/bin/sh
# How long SIZE bytes each way take through the same relay on 127.0.0.1, relayed, for each
# pairing: speed.sh TAILCAT PEER SCRATCH [SIZE] [TIMES]. Needs root. The relay is Tailscale's Go in all of them.
set -u
here=$(cd "$(dirname "$0")" && pwd)
if [ "${VN_INSIDE:-}" != 1 ]; then VN_INSIDE=1 exec "$here/../tailcat-peer/loopback.sh" "$0" "$@"; fi
tool=$1; peer=$2; mkdir -p "$3"; cd "$3" || exit 1; size=${4:-67108864}; times=${5:-3}
umask 077; rm -f real.json blood.txt blood.json fifo; mkfifo fifo
"$peer" serve -plain -relayed -file real.json <fifo >real.txt 2>&1 & server=$!
exec 3>fifo
while [ ! -s real.json ]; do sleep 0.1; done
port=$(python3 -I -c 'import json; print(json.load(open("real.json"))["derp_plain_port"])')
python3 -I -c 'import json; print(json.load(open("real.json"))["address"])' >address.txt
"$tool" serve blood.txt "$port" 100 >serve.txt 2>&1 & s=$!
while [ ! -s blood.txt ]; do sleep 0.1; done
python3 -I -c 'import json; json.dump({"address": open("blood.txt").read().strip()}, open("blood.json", "w"))'
uptime
for t in $(seq "$times"); do
    echo "real to real:   $(timeout 60 "$peer" dial -plain -relayed -size "$size" -file real.json 2>&1 | grep -o 'equal=.*')"
    echo "real to Blood:  $(timeout 60 "$peer" dial -plain -relayed -size "$size" -file blood.json 2>&1 | grep -o 'equal=.*')"
    echo "Blood to real:  $(timeout 60 "$tool" dial address.txt "$port" "$size" 1 2>&1 | grep -E 'connection|failed')"
    echo "Blood to Blood: $(timeout 60 "$tool" dial blood.txt "$port" "$size" 1 2>&1 | grep -E 'connection|failed')"
done
kill $s; exec 3>&-; wait $server
