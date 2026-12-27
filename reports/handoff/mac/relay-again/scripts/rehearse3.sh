#!/bin/zsh
# rehearse3.sh: the same start with a map server on this Mac that speaks TLS 1.2 at most
E=MAC3/e15; [ -n "${RELAY:-}" ] || exec $E/rl/with-relay.sh 100 $0
python3 $E/maps12.py $RELAY old & m=$!; trap "kill $m" EXIT; for i in $(seq 50); do [ -e $RELAY/s.murl ] && break; sleep 0.1; done
export SSL_CERT_FILE=$RELAY/both.pem; rm -rf $E/vaults/O; $E/choice.sh rnl O1-map-by-tls12 O $(cat $RELAY/s.murl)
