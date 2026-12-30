#!/bin/sh
# run.sh ROAD GO_FOLDER IROH_RELAY FOLDER PARTS: ../../road/road.py with the port of iroh beside tailcat, each part in a folder and a network of its
# own. ROAD: checks/net/road with stand.blood from here. GO_FOLDER has libtailcat.so and peer (../../libtailcat/live.sh).
set -u
here=$(cd "$(dirname "$0")" && pwd); road=$1 go=$2 relay=$3 out=$4; shift 4
for p in "$@"; do (
    d=$out/$p; mkdir -p "$d"
    printf 'enable_relay = true\nhttp_bind_addr = "127.0.0.1:4200"\nenable_metrics = false\nenable_quic_addr_discovery = false\nrelay_urls = ["http://127.0.0.1:4200/"]\n' > "$d/relay.toml"
    REAL_IROH=1 ROAD_RELAYS=http://127.0.0.1:4200/ ROAD_ONLY=$p "$here/../../libtailcat/live.sh" "$go/libtailcat.so" none "$go/peer" "$d" with sh -c '
        "$1" --dev --config-path relay.toml > relay.log 2>&1 & r=$!; sleep 0.3; timeout 170 python3 "$2" "$3" "$4" real.json; s=$?; kill $r; exit $s' - "$relay" "$here/../../road/road.py" "$go/libtailcat.so" "$road" > "$d/out.txt" 2> "$d/err.txt"
    echo "exit $?" >> "$d/out.txt" ) & done; wait
for p in "$@"; do echo "== $p: $(grep -c '^ok' "$out/$p/out.txt") ok"; grep -v '^ok' "$out/$p/out.txt" | cut -c1-300; done
