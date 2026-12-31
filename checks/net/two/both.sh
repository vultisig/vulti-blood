#!/bin/bash
# both.sh TAILCAT_PEER VULTI_UI NEW_FOLDER MODE GAP|asks|seen|faults|parts TIMES [busy]: together.py by tailcat's relay (tr), both ways (ti) or iroh (i), with the vault made in the same run, for its addresses
# carry the relay's port. Run by ../iroh/app/pair.sh, whose four iroh relays are there then; tailcat's is DELAY ms away too.
set -u; here=$(cd "$(dirname "$0")" && pwd); peer=$1 ui=$2 mode=$4 gap=$5 n=$6; mkdir "$3" || exit 2; d=$(cd "$3" && pwd); mkfifo "$d/in"; sleep 100000 > "$d/in" & k=$!
"$peer" serve -file "$d/real.json" < "$d/in" > "$d/tailcat.txt" 2>&1 & r=$!; while [ ! -s "$d/real.json" ]; do sleep .1; done; sleep .2
p=$(python3 -I - "$d" <<'P'
import json,sys; d=sys.argv[1]; r=json.load(open(d+"/real.json")); open(d+"/root.pem","w").write(r["derp_tls_cert"])
json.dump({"RegionID":900,"RegionCode":"test","RegionName":"Test","Nodes":[{"Name":"900a","RegionID":900,"HostName":"127.0.0.1","IPv4":"127.0.0.1","IPv6":"none","STUNPort":-1,"DERPPort":9443}]},open(d+"/area.json","w")); print(r["derp_tls_port"])
P
); env -u CUT python3 -I "$here/../iroh/app/slow.py" "${DELAY:-0}" "127.0.0.1:9443=127.0.0.1:$p" & s=$!; sleep .4
export VULTI_AREA=$d/area.json VULTI_ROOTS=$d/root.pem VULTI_NET=$mode; b=; python3 -I "$here/make.py" "$ui" "$d/v" || { kill $k $r $s; exit 1; }
# Beside other work only now: the making has limits of its own.
[ "${7:-}" != busy ] || for _ in $(seq $((2 * $(nproc)))); do sh -c 'while :; do :; done' & b="$b $!"; done
case "$gap" in
asks) python3 -I "$here/asks.py" "$ui" "$d/v" "$d/g" "$n" 8 "$mode" ;;       # GAP asks: TIMES asks, by asks.py
faults) python3 -I "$here/faults.py" "$ui" "$d/v" "$d/g" "$mode" $n ;;     # GAP faults: TIMES the cases, all= every one; run with WAY=a file
seen) python3 -I "$here/seen.py" "$ui" "$d/v" "$d/g" "$n" "$mode" ;;         # GAP seen: saves alone, UI_B on the other side
parts) python3 -I "$here/parts.py" "$ui" "$d/v" "$d/g" "$n" "$mode" ;;       # GAP parts: saves and asks, by parts.py
*) python3 -I "$here/together.py" "$ui" "$d/v" "$d/g" "$gap" "$n" ;; esac; c=$?; kill $k $r $s $b 2> /dev/null; exit $c
