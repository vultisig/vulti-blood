#!/bin/sh
# Blood's tailcat against the real one, through Tailscale's own DERP server on
# 127.0.0.1, in a network namespace with loopback alone (needs root):
#   live.sh TAILCAT PEER SCRATCH [SIZE]
# TAILCAT is tailcat.tool.main built; PEER is checks/net/tailcat-peer built.
# Addresses are test keys, new each run, and stay in files.
set -u
here=$(cd "$(dirname "$0")" && pwd)
if [ "${VN_INSIDE:-}" != 1 ]; then VN_INSIDE=1 exec "$here/../tailcat-peer/loopback.sh" "$0" "$@"; fi
tool=$1; peer=$2; mkdir -p "$3"; cd "$3" || exit 1; size=${4:-1048576}
umask 077; rm -f real.json blood.txt blood.json go fifo; mkfifo fifo
"$peer" serve -plain -file real.json <fifo >real.txt 2>&1 & server=$!
exec 3>fifo
i=0; while [ ! -s real.json ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i + 1)); done
field() { python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]])' real.json "$1"; }
port=$(field derp_plain_port); field address >address.txt
bad=0
ok() { if [ "$1" = 0 ]; then echo "ok      $2"; else echo "FAILED  $2"; bad=1; fi; }
timeout 100 "$tool" dial address.txt "$port" "$size" 2 >dial.txt 2>&1; ok $? "Blood dials the real server: $size bytes each way, both ports"; cat dial.txt
timeout 100 "$tool" dial address.txt "$port" 100 200 >many.txt 2>&1; ok $? "200 connections one after the other"; cat many.txt
# 64 MiB each way, again and again: what 1 MiB is too short for (reports/net/tailcat.md, "What the speed test found").
many() { # NAME COMMAND...
    name=$1; shift; good=0
    for k in $(seq "$repeat"); do if timeout 30 "$@" >"big$k.txt" 2>&1; then good=$((good + 1)); else tail -3 "big$k.txt"; fi; done
    [ "$good" = "$repeat" ]; ok $? "$name: 64 MiB each way, $good of $repeat"
}
repeat=${REPEAT:-3}
many "Blood dials the real server" "$tool" dial address.txt "$port" 67108864 1
# A generous upper bound on the whole run (the 64 MiB bulk and the holds included); the server is stopped below, so
# an over-estimate only wastes nothing. Too small a window and the server would exit mid-hold and the peer time out.
"$tool" serve blood.txt "$port" $((120 + 30 * repeat + 2 * ${HOLD:-0})) >serve.txt 2>&1 & s=$!
i=0; while [ ! -s blood.txt ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i + 1)); done
python3 -I -c 'import json; json.dump({"address": open("blood.txt").read().strip()}, open("blood.json", "w"))'
timeout 60 "$peer" dial -plain -relayed -size "$size" -file blood.json >real-dial.txt 2>&1; ok $? "the real client dials Blood: $size bytes each way"; cat real-dial.txt
timeout 60 "$tool" dial blood.txt "$port" "$size" 2 >own.txt 2>&1; ok $? "Blood dials Blood"; cat own.txt
many "the real client dials Blood" "$peer" dial -plain -relayed -size 67108864 -file blood.json
# Only on request, as it takes that long: HOLD=260 passes two renewals of the tunnel's keys.
if [ -n "${HOLD:-}" ]; then
    timeout $((HOLD + 30)) "$tool" hold address.txt "$port" "$HOLD" >hold.txt 2>&1 & a=$!
    timeout $((HOLD + 30)) "$peer" hold -plain -relayed -size "$HOLD" -file blood.json >real-hold.txt 2>&1; ok $? "the real client holds a connection to Blood"; cat real-hold.txt
    wait $a; ok $? "Blood holds a connection to the real server"; cat hold.txt
fi
# Stop the server now the clients are done, rather than wait out its upper-bound window; a clean stop is 0 or SIGTERM (143).
kill "$s" 2>/dev/null; wait "$s"; r=$?; { [ "$r" = 0 ] || [ "$r" = 143 ]; }; ok $? "Blood's server stopped without crashing"; cat serve.txt
exec 3>&-; wait $server; grep -v ' echoed 100 bytes' real.txt
exit $bad
