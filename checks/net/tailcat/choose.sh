#!/bin/sh
# Blood picks the nearest of four relays on 127.0.0.1 (one relay behind delays of 20 and 3 ms each way, one that is not there, one
# to be avoided), then the same with the delays changed about: choose.sh TAILCAT PEER SCRATCH. Needs root; 5 s.
set -u
here=$(cd "$(dirname "$0")" && pwd)
if [ "${VN_INSIDE:-}" != 1 ]; then VN_INSIDE=1 exec "$here/../tailcat-peer/loopback.sh" "$0" "$@"; fi
tool=$1; peer=$2; mkdir -p "$3"; cd "$3" || exit 1
umask 077; rm -f real.json port.* fifo; mkfifo fifo
"$peer" serve -file real.json <fifo >real.txt 2>&1 & server=$!
exec 3>fifo
wait_for() { i=0; while [ ! -s "$1" ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i + 1)); done; }
wait_for real.json
field() { python3 -I -c 'import json,sys; print(json.load(open("real.json"))[sys.argv[1]])' "$1"; }
field derp_tls_cert >root.pem; port=$(field derp_tls_port)
python3 -I "$here/dropper.py" "$port" 0 port.far 20 & a=$!
python3 -I "$here/dropper.py" "$port" 0 port.near 3 & b=$!
wait_for port.far; wait_for port.near
map() { # FIRST SECOND
    python3 -I -c '
import json, sys
def r(i, port, **k): return dict(RegionID=i, RegionCode="r%d" % i, Nodes=[dict(Name="n", RegionID=i, HostName="127.0.0.1", DERPPort=int(port))], **k)
print(json.dumps({"Regions": {"1": r(1, sys.argv[1]), "2": r(2, sys.argv[2]), "3": r(3, 9), "4": r(4, sys.argv[3], Avoid=True)}}))' "$1" "$2" "$port" >map.json
}
bad=0
for want in 2 1; do
    if [ $want = 2 ]; then map "$(cat port.far)" "$(cat port.near)"; else map "$(cat port.near)" "$(cat port.far)"; fi
    timeout 20 "$tool" choose map.json root.pem >choose.txt 2>&1; cat choose.txt
    if grep -qx "nearest: $want" choose.txt; then echo "ok      region $want is the nearest"; else echo "FAILED  region $want is the nearest"; bad=1; fi
done
kill $a $b; exec 3>&-; wait $server
exit $bad
