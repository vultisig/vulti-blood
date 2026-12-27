#!/bin/zsh
E=SCRATCH/mac3/e75; D=$E/px/lib12; mkdir $D; cd $D; mkfifo in; python3 -I $E/px/stand.py $D/s $RELAY < in & s=$!; exec 8> in
while [ ! -e s/ready ]; do sleep 0.1; done
export SSL_CERT_FILE=$D/s/roots.pem TS_DEBUG_NEVER_DIRECT_UDP=1 HTTPS_PROXY=$(cat s/proxy)
for a in 12 13; do for k in blood go; do [ $k = go ] && lib=$E/../tc/go/libtailcat.dylib || lib=$E/tc-tst/libtailcat.dylib
 echo "== relay $([ $a = 13 ] && echo 'up to TLS 1.3' || echo 'held to TLS 1.2'), $k"; : > s/proxy.log
 sandbox-exec -D HOME=$HOME -f $E/vb/reports/handoff/mac/baseline-time/isolate.sb $(python3 -c 'import sys; print(sys.executable)') $E/px/lib12.py $lib $k s/area$a.json 2>&1; echo "connections asked of the proxy: $(grep -c CONNECT s/proxy.log)"; done; done
unset SSL_CERT_FILE; echo "== the app's own server on the 1.2 relay, by the proxy, 20 s of 'Add device'"; : > s/proxy.log
cp -cR $E/wbase/base a; printf 'wait\tlocked\t8\npress\tUnlock\nwait\tkeyopen\t5\nsleep\t0.3\ndrop\t/x/picture.png\nwait\temergencyopen\t5\nsleep\t0.4\ntype\tVault name\tblood test one\npress\tOpen\nwait\tunlocked\t9\nsleep\t0.6\npress\tAdd device\nwait\tshowqr\t9\nsleep\t20\nstate\ntree\nend\n' > s.txt
VULTI_XFER=$D/a VULTI_NET=tr VULTI_KIND=_vbtest75._tcp VULTI_PORT=47893 VULTI_STAMPS=1 VULTI_ROOTS=$D/s/roots.pem VULTI_AREA=$D/s/area12.json VULTI_NAME="Mac A" sandbox-exec -D HOME=$HOME -f $E/vb/reports/handoff/mac/baseline-time/isolate.sb $E/vulti-ui walk a s.txt
wc -l < s/proxy.log; cut -c19- s/front.log | sort | uniq -c; exec 8>&-; kill $s
