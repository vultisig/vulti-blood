#!/bin/sh
# Blood and the real tailcat through two of tailcat's PUBLIC relays, once and politely: a handful of connections, 100 kB each way.
# Test keys, new each time. public.sh TAILCAT PEER SCRATCH. Needs root. Both programs run in a network namespace with loopback alone;
# bridge.py carries the relays' connections out and nothing else, so there is no direct path and no STUN.
set -u
here=$(cd "$(dirname "$0")" && pwd)
one=tc301a.ipn.dev; two=tc303a.ipn.dev
if [ "${VN_INSIDE:-}" != 1 ]; then
    mkdir -p "$3"; rm -f "$3"/way.*
    python3 -I "$here/bridge.py" outer $one "$3/way.1" & a=$!
    python3 -I "$here/bridge.py" outer $two "$3/way.2" & b=$!
    VN_INSIDE=1 "$here/../tailcat-peer/loopback.sh" "$0" "$@"; r=$?
    kill $a $b; exit $r
fi
tool=$1; peer=$2; cd "$3" || exit 1; roots=/etc/ssl/certs/ca-certificates.crt
umask 077; rm -f real.json blood.txt blood.json port.* fifo; mkfifo fifo
python3 -I "$here/bridge.py" inner way.1 port.1 & a=$!
python3 -I "$here/bridge.py" inner way.2 port.2 & b=$!
wait_for() { i=0; while [ ! -s "$1" ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i + 1)); done; }
wait_for port.1; wait_for port.2; p1=$(cat port.1); p2=$(cat port.2)
python3 -I -c '
import json, sys
def r(i, host, port): return dict(RegionID=i, RegionCode=str(i), Nodes=[dict(Name="a", RegionID=i, HostName=host, IPv4="127.0.0.1", IPv6="none", DERPPort=int(port), STUNPort=-1)])
x, y = r(301, sys.argv[1], sys.argv[2]), r(303, sys.argv[3], sys.argv[4])
json.dump({"Regions": {"301": x, "303": y}}, open("map.json", "w")); json.dump(x, open("region.json", "w"))' $one "$p1" $two "$p2"
bad=0
ok() { if [ "$1" = 0 ]; then echo "ok      $2"; else echo "FAILED  $2"; bad=1; fi; }
timeout 40 "$tool" choose map.json $roots >choose.txt 2>&1; ok $? "the nearer of two public relays"; cat choose.txt
"$peer" serve -region region.json -file real.json <fifo >real.txt 2>&1 & server=$!
exec 3>fifo
wait_for real.json; sleep 2
python3 -I -c 'import json; print(json.load(open("real.json"))["address"])' >address.txt
timeout 40 "$tool" dial address.txt "$p1" 100000 1 $roots $one >dial.txt 2>&1; ok $? "Blood dials the real server through $one: 100 kB each way"; cat dial.txt
"$tool" serve blood.txt "$p1" 60 $roots $one >serve.txt 2>&1 & s=$!
wait_for blood.txt
python3 -I -c 'import json; json.dump({"address": open("blood.txt").read().strip()}, open("blood.json", "w"))'
timeout 60 "$peer" dial -relayed -size 100000 -file blood.json >real-dial.txt 2>&1; ok $? "the real client dials Blood through it"; grep -v "disco ping" real-dial.txt
kill $s $a $b; exec 3>&-; wait $server
exit $bad
