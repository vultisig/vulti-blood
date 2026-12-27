#!/bin/sh
# live.sh REAL.so BLOOD.so PEER SCRATCH [PAIR ...]: live.py in a namespace with loopback alone, with a relay of its own; with `again`, again.py; with `far DELAY_MS KB PAIR ...`, far.py; with `kept [short]`, kept.py; with `refused`, refused.py; with `often`, often.py; with `judge BLOOD_LIKE_IOS.so`, judge.py; with `nearest [BLOOD_LIKE_IOS.so]`, nearest.py; with `direct WAY`, ../direct/direct.py; with `road ROAD`, ../road/road.py; with `proxied [CASE ...]`, proxied.py; with `changed`, changed.py; with `six`, six.py; with `with COMMAND ...`, that, beside the relay.
set -u
here=$(cd "$(dirname "$0")" && pwd)
if [ "${VN_INSIDE:-}" != 1 ]; then VN_INSIDE=1 exec "$here/../tailcat-peer/loopback.sh" "$0" "$@"; fi
real=$1; blood=$2; peer=$3; mkdir -p "$4"; cd "$4" || exit 1; shift 4
umask 077; rm -f real.json fifo; mkfifo fifo
"$peer" serve -file real.json <fifo >real.txt 2>&1 & server=$!
exec 3>fifo
i=0; while [ ! -s real.json ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i + 1)); done
python3 -I -c 'import json; open("root.pem", "w").write(json.load(open("real.json"))["derp_tls_cert"])'
[ "${LIGHT:-}" = 1 ] && python3 -I -c 'import json; json.dump({"RegionID": 900, "RegionCode": "test", "Nodes": [{"Name": "900a", "RegionID": 900, "HostName": "127.0.0.1", "IPv4": "127.0.0.1", "IPv6": "none", "STUNPort": -1, "DERPPort": json.load(open("real.json"))["derp_tls_port"]}]}, open("real.json.x", "w"))' && mv real.json.x real.json
export SSL_CERT_FILE=$PWD/root.pem
if [ "${1:-}" = again ]; then timeout 90 python3 "$here/again.py" "$blood" real.json; elif [ "${1:-}" = far ]; then shift; TS_DEBUG_NEVER_DIRECT_UDP=1 timeout 110 python3 "$here/far.py" "$real" "$blood" real.json "$@"; elif [ "${1:-}" = kept ]; then timeout 60 python3 "$here/kept.py" "$blood" real.json ${2:-}; elif [ "${1:-}" = refused ]; then timeout 110 python3 "$here/refused.py" "$real" "$blood" real.json; elif [ "${1:-}" = often ]; then timeout 110 python3 "$here/often.py" "$blood" real.json; elif [ "${1:-}" = judge ]; then timeout 110 python3 "$here/judge.py" "$blood" "$2" real.json; elif [ "${1:-}" = trust ]; then timeout 110 python3 "$here/../direct/judge.py" "$2" real.json; elif [ "${1:-}" = between ]; then shift; python3 "$here/../direct/between.py" "$real" real.json "$@"; elif [ "${1:-}" = direct ]; then timeout 110 python3 "$here/../direct/direct.py" "$real" "$2" real.json; elif [ "${1:-}" = proxied ]; then shift; python3 "$here/proxied.py" "$real" "$blood" "$peer" "$@"; elif [ "${1:-}" = changed ]; then shift; timeout 170 python3 "$here/changed.py" "$real" "$blood" real.json "$@"; elif [ "${1:-}" = six ]; then shift; timeout 170 python3 "$here/six.py" "$blood" "$peer" "$@"; elif [ "${1:-}" = with ]; then shift; "$@"; elif [ "${1:-}" = road ]; then shift; timeout ${ROAD_LIMIT:-170} python3 "$here/../road/road.py" "$real" "$1" real.json; elif [ "${1:-}" = nearest ]; then timeout 110 python3 "$here/nearest.py" "$real" "${2:-$blood}" real.json ${2:+judged}; else timeout 90 python3 "$here/live.py" "$real" "$blood" real.json "$@"; fi; r=$?
exec 3>&-; wait $server
exit $r
