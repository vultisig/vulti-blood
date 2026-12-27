#!/bin/zsh
# rehearse.sh: every case of the choice that needs no public relay, through the relay on this Mac (nothing answers at port 443 here, so nothing can be measured)
E=MAC3/e15; [ -n "${RELAY:-}" ] || exec $E/rl/with-relay.sh 400 $0
python3 $E/maps.py $RELAY & m=$!; trap "kill $m" EXIT; for i in $(seq 50); do [ -e $RELAY/s.murl ] && break; sleep 0.1; done
M=$(cat $RELAY/s.murl); export SSL_CERT_FILE=$RELAY/both.pem
python3 -c 'import json,sys; r=json.load(open(sys.argv[1])); json.dump({"RegionID":77,"RegionCode":"dead","RegionName":"nobody","Nodes":[{"Name":"d","RegionID":77,"HostName":"127.0.0.1","IPv4":"127.0.0.1","IPv6":"none","DERPPort":1}]},open(sys.argv[2],"w")); json.dump({"RegionID":0,"RegionCode":"broken","RegionName":"no relay in it","Nodes":[]},open(sys.argv[3],"w"))' $RELAY/blood.json $E/dead.json $E/broken.json
python3 $E/kept.py L set $E/broken.json $M; $E/choice.sh rnl L6-kept-cannot-start-no-number L $M
export SSL_CERT_FILE=$RELAY/root.pem; H=$(cat $RELAY/h.murl)
python3 $E/kept.py G set $E/dead.json $H; $E/choice.sh rg G3-go-dead-relay-kept G $H
python3 $E/kept.py G set $E/broken.json $H; $E/choice.sh rg G4-go-kept-cannot-start G $H
