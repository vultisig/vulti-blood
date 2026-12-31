#!/bin/sh
# homes.sh REAL.so BLOOD.so PEER SCRATCH MODE SERVER CLIENT: two devices in two homes (netlab.py), each go or blood. Root, Linux.
# MS=100: the relay is a round trip of so many ms away. SOON=1: only whether and when it is direct. QUIET=1,1,2: only 100 B there and back after each pause, in ms.
# With the road's program (../road) for both libraries: from an ask to a session, and when that is direct.
# QUICK=1: without the pause of 35 s. RELAY_DIES=1: the relay ends once there is a direct path. MOVES=1: the client gets another address.
set -u
here=$(cd "$(dirname "$0")" && pwd); lib_go=$1; lib_blood=$2; peer=$3; mode=$5 s=$6 c=$7
rm -rf "$4"; mkdir -p "$4"; d=$(cd "$4" && pwd); mkfifo "$d/fifo"
eval "ls=\$lib_$s lc=\$lib_$c"
export NAME="$s serves, $c dials"
unset HTTPS_PROXY https_proxy HTTP_PROXY http_proxy ALL_PROXY all_proxy
exec timeout 110 python3 -I "$here/netlab.py" "$mode" \
    sh -c "sleep 1000 >$d/fifo & env VN_RELAY_IP=198.51.100.1 $peer serve -file $d/real.json <$d/fifo >$d/real.txt 2>&1 & [ -z \"${MS:-}\" ] || python3 $here/homes.py - slow $mode $d >$d/slow.txt 2>&1 & while [ ! -e $d/stop ]; do sleep 0.2; done; pkill -P \$\$ tailcat-peer; wait" -- \
    sh -c "exec python3 $here/homes.py $ls server $mode $d >$d/server.txt 2>&1" -- python3 "$here/homes.py" "$lc" client "$mode" "$d"
