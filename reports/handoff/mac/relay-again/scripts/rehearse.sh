#!/bin/zsh
# rehearse.sh: every case of the choice that needs no public relay, through the relay on this Mac (nothing answers at port 443 here, so nothing can be measured)
E=MAC3/e15; [ -n "${RELAY:-}" ] || exec $E/rl/with-relay.sh 400 $0
python3 $E/maps.py $RELAY & m=$!; trap "kill $m" EXIT; for i in $(seq 50); do [ -e $RELAY/s.murl ] && break; sleep 0.1; done
M=$(cat $RELAY/s.murl); export SSL_CERT_FILE=$RELAY/both.pem
python3 -c 'import json,sys; r=json.load(open(sys.argv[1])); json.dump({"RegionID":77,"RegionCode":"dead","RegionName":"nobody","Nodes":[{"Name":"d","RegionID":77,"HostName":"127.0.0.1","IPv4":"127.0.0.1","IPv6":"none","DERPPort":1}]},open(sys.argv[2],"w")); json.dump({"RegionID":88,"RegionCode":"broken","RegionName":"no relay in it","Nodes":[]},open(sys.argv[3],"w"))' $RELAY/blood.json $E/dead.json $E/broken.json
rm -rf $E/vaults/L; $E/choice.sh rnl L1-nothing-kept L $M; $E/choice.sh rnl L2-again L $M
python3 $E/kept.py L set $E/dead.json $M; $E/choice.sh rnl L3-dead-relay-kept L $M
python3 $E/kept.py L set $E/broken.json $M; $E/choice.sh rnl L4-kept-cannot-start L $M
python3 $E/kept.py L set $RELAY/blood.json https://another.invalid/map; $E/choice.sh rnl L5-kept-of-another-map L $M
export SSL_CERT_FILE=$RELAY/root.pem; rm -rf $E/vaults/G; $E/choice.sh rg G1-go-nothing-kept G $(cat $RELAY/h.murl); $E/choice.sh rg G2-go-again G $(cat $RELAY/h.murl)
