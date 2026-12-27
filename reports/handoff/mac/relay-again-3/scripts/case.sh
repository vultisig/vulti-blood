#!/bin/zsh
# case.sh CASE : under with-relay.sh. The Blood app twice, by the relay alone (VULTI_NET=tr): pair.sh, then the automatic sync of app-mac.sh. All under isolate.sb: nothing leaves this Mac.
set -u; E=SCRATCH/mac3/e75; k=$1; D=$E/px/$k; mkdir $D || exit 2; cd $D
mkfifo in; python3 -I $E/px/stand.py $D/s $RELAY < in & s=$!; exec 8> in; trap 'exec 8>&-; kill $s 2>/dev/null' EXIT
for i in $(seq 100); do [ -e s/ready ] && break; sleep 0.1; done
unset HTTPS_PROXY https_proxy HTTP_PROXY http_proxy ALL_PROXY all_proxy NO_PROXY no_proxy SSL_CERT_FILE
export VULTI_NET=tr VULTI_KIND=_vbtest75._tcp VULTI_PORT=47893 VULTI_STAMPS=1 VULTI_ROOTS=$D/s/roots.pem VULTI_AREA=$D/s/area13.json
case $k in
 proxy) export HTTPS_PROXY=$(cat s/proxy) ;;
 past) export HTTPS_PROXY=$(cat s/proxy) NO_PROXY=relay.example ;;
 past-other) export HTTPS_PROXY=$(cat s/proxy) NO_PROXY=elsewhere.example ;;
 none) ;;
 direct) export VULTI_AREA=$RELAY/blood.json VULTI_ROOTS=$RELAY/root.pem ;;
 old) export VULTI_AREA=$D/s/area12.json ;;
esac
mkdir bin; printf '#!/usr/bin/perl\nalarm shift; exec @ARGV or die;\n' > bin/timeout; chmod +x bin/timeout; export PATH=$D/bin:$PATH
printf '#!/bin/sh\nexec /usr/bin/sandbox-exec -D HOME=$HOME -f %s %s "$@"\n' $E/vb/reports/handoff/mac/baseline-time/isolate.sb $E/vulti-ui > app; chmod +x app
sh $E/vb/blood/ui_app/pair.sh $D/app $E/wbase $D/pair 2>&1 | tail -12
[ $k = old ] && exit 0
wc -l s/proxy.log s/front.log > at-sync.txt; echo "== the automatic sync begins" >> s/proxy.log; echo "== the automatic sync begins" >> s/front.log
mkdir sync; export VULTI_XFER=$D/pair/a; S=$E/vb/checks/net/road/scripts
VULTI_NAME="Mac A" timeout 90 $D/app walk $D/pair/a $S/syncA.txt > sync/A.log 2>&1 & a=$!; VULTI_NAME="Mac B" timeout 90 $D/app walk $D/pair/b $S/syncB.txt > sync/B.log 2>&1 & b=$!; wait $a; wait $b
echo "sync: $(cat sync/*.log | grep -c 'ok  ') lines went well, $(cat sync/*.log | grep -c FAIL) did not"
