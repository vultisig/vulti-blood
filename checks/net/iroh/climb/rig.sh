#!/bin/bash
# rig.sh, on the rig's desk (c; checks/net/rig/README.md), from its folder /srv/iroh, where `lay` has put everything:
#   rig.sh lay                             the files from /srv/iroh-* here and to the two others; certificates of our own; the relay up
#   rig.sh relay up|down
# The first set of machines is a and b with the relay on c itself; SET=2: d and e with the relay on f, and a lock of its own.
#   rig.sh run OUT ROUNDS PAIRS DIALLER SERVER WHAT ...    PAIRS dialler:server with commas (ours, ways: the same with several paths in a connection, before: the ours that libclimb0.so holds, rust, rustrelay), in turn, ROUNDS times: lines of JSON after OUT. DIALLER, SERVER: a, b or c. Under the rig's lock.
set -u
cd /srv/iroh 2> /dev/null || { mkdir -p /srv/iroh; cd /srv/iroh; }
on() { if [ "$1" = c ]; then bash -c "$2"; else ssh -o BatchMode=yes "$1" "$2"; fi; }
if [ "${SET:-1}" = 2 ]; then two="d e" r=f lock=/srv/rig2.lock; else two="a b" r=c lock=/srv/rig.lock; fi
host=$(on "$r" "curl -s http://169.254.169.254/metadata/v1/interfaces/public/0/ipv4/address" | tr . -).sslip.io; url=https://$host:3310/
stop_relay() { on "$r" "cd /srv/iroh; [ -f relay.pid ] && kill \$(cat relay.pid); rm -f relay.pid"; }
start_relay() { on "$r" "cd /srv/iroh; setsid nohup ./iroh-relay --config-path relay.toml > relay.log 2>&1 < /dev/null 9>&- & echo \$! > relay.pid"; }
case $1 in
lay)
    for f in ends.py rig.sh libclimb.so libvulti_net.so iroh-relay; do [ -f "/srv/iroh-$f" ] && cp "/srv/iroh-$f" "$f.new" && mv "$f.new" "$f"; done
    ca=ca-$r.pem; if [ ! -f "$ca" ]; then
        key() { openssl ecparam -name prime256v1 -genkey -noout | openssl pkcs8 -topk8 -nocrypt -out "$1.key"; }
        key ca; openssl req -x509 -new -key ca.key -sha256 -days 30 -subj "/CN=rig" -out ca.pem -addext basicConstraints=critical,CA:TRUE -addext keyUsage=critical,keyCertSign
        key good; openssl req -new -key good.key -subj "/CN=relay" -out good.csr
        printf 'subjectAltName=DNS:%s\nbasicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=serverAuth\n' "$host" > good.ext
        openssl x509 -req -in good.csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 20 -extfile good.ext -out good.pem 2> /dev/null; cp ca.pem "$ca"; cp good.pem "good-$r.pem"; cp good.key "good-$r.key"
    fi
    printf 'enable_relay = true\nhttp_bind_addr = "[::]:3300"\nenable_metrics = false\nenable_quic_addr_discovery = true\n[tls]\nhttps_bind_addr = "[::]:3310"\nquic_bind_addr = "[::]:7842"\nhostname = "%s"\ncert_mode = "Manual"\nmanual_cert_path = "/srv/iroh/good.pem"\nmanual_key_path = "/srv/iroh/good.key"\nprod_tls = false\n' "$host" > "relay-$r.toml"
    on "$r" "mkdir -p /srv/iroh"; stop_relay
    if [ "$r" = c ]; then cp "relay-$r.toml" relay.toml; cp "good-$r.pem" good.pem; cp "good-$r.key" good.key; else
        scp -q iroh-relay "$r:/srv/iroh/"; for f in relay.toml good.pem good.key; do scp -q "${f%.*}-$r.${f#*.}" "$r:/srv/iroh/$f"; done
    fi
    for m in $two; do ssh "$m" mkdir -p /srv/iroh; scp -q ends.py lib*.so "$m:/srv/iroh/"; scp -q "$ca" "$m:/srv/iroh/ca.pem"; done
    start_relay; sleep 1; on "$r" "cat /srv/iroh/relay.log; ss -lntup | grep -c iroh-relay" ;;
relay) if [ "$2" = up ]; then start_relay; else stop_relay; fi ;;
run)
    out=$2 rounds=$3 pairs=$4 d=$5 s=$6; shift 6
    exec 9> "$lock"; flock 9
    lib() { case $1 in ours | ways) echo libclimb.so ;; before) echo libclimb0.so ;; *) echo libvulti_net.so ;; esac; }
    kinds=$(echo "$pairs" | tr , '\n' | cut -d: -f2 | sort -u)
    for k in $kinds; do on "$s" "cd /srv/iroh; rm -f address-$k; setsid nohup python3 ends.py serve $k ./$(lib "$k") $url ca.pem address-$k > serve-$k.log 2>&1 < /dev/null 9>&- & echo \$! > serve-$k.pid"; done
    for k in $kinds; do
        for _ in $(seq 60); do on "$s" "cat /srv/iroh/address-$k 2> /dev/null" > "to-$k"; [ -s "to-$k" ] && break; sleep 0.5; done
        [ -s "to-$k" ] || echo "no address of $k" >&2
        [ "$d" = c ] || scp -q "to-$k" "$d:/srv/iroh/"
    done
    for r in $(seq "$rounds"); do for p in $(echo "$pairs" | tr , ' '); do
        a=${p%:*} b=${p#*:}
        on "$d" "cd /srv/iroh; timeout ${LIMIT:-300} python3 ends.py dial $a ./$(lib "$a") $url ca.pem to-$b $* 2> dial.err || { echo '{\"what\": \"ended by force\"}'; tail -2 dial.err >&2; }" | sed "s/^{/{\"pair\": \"$p\", \"round\": $r, /" >> "$out"
    done; done
    for k in $kinds; do on "$s" "kill \$(cat /srv/iroh/serve-$k.pid)"; done ;;
esac
