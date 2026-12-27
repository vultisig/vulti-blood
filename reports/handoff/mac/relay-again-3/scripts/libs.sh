#!/bin/zsh
# libs.sh SIDE(blood|go) local|public: onepub.py once, its connections counted
S=SCRATCH/mac3/e75/r; side=$1; n=lib-$2-$side; export TS_DEBUG_NEVER_DIRECT_UDP=1 LIVE=$S/src/checks/net/libtailcat
if [ $2 = public ]; then unset SSL_CERT_FILE; [ -e $S/runs/$n.used ] && { echo "$n was run already"; exit 9; }; date +%T > $S/runs/$n.used; r=${S:h}/tc/tc-mac/region.json; b=$S/tc-rel; else b=$S/tc-tst; r=$RELAY/$side.json; fi
[ $side = go ] && lib=${S:h}/tc/go/libtailcat.dylib || lib=$b/libtailcat.dylib
python3 -I $S/watch.py $S/runs/$n.conns ${LIM:-3} & w=$!; sleep 0.4; echo "load $(sysctl -n vm.loadavg)"
python3 $S/onepub.py $lib $r $side $S/runs/libs-$2.txt & p=$!; ( sleep 90; kill $p ) >/dev/null 2>&1 & k=$!; wait $p; echo "exit $?"; pkill -P $k; kill $k 2>/dev/null; sleep 0.4; kill $w
echo "connections that left this Mac: $(grep -c '	' $S/runs/$n.conns)"
