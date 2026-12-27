#!/bin/zsh
E=SCRATCH/mac3/e75; D=$E/px/two12; mkdir $D; cd $D; mkfifo in; python3 -I $E/px/stand.py $D/s $RELAY < in & s=$!; exec 8> in
while [ ! -e s/ready ]; do sleep 0.1; done; unset SSL_CERT_FILE; cp -cR $E/wbase/base a; mkdir b
printf 'wait\tlocked\t8\npress\tUnlock\nwait\tkeyopen\t5\nsleep\t0.3\ndrop\t/x/picture.png\nwait\temergencyopen\t5\nsleep\t0.4\ntype\tVault name\tblood test one\npress\tOpen\nwait\tunlocked\t9\nsleep\t0.6\npress\tAdd device\nwait\tshowqr\t9\nsavekey\t/x/pair.png\nsleep\t60\nstate\ntree\nend\n' > A.txt
cp $E/vb/reports/handoff/mac/first-build-probe-3/scripts/addB.txt B0.txt; sed '/^drop/q' B0.txt > B.txt; printf 'sleep\t15\nstate\ntree\nsleep\t30\nstate\ntree\nend\n' >> B.txt
export VULTI_XFER=$D/a VULTI_NET=tr VULTI_KIND=_vbtest75._tcp VULTI_PORT=47893 VULTI_STAMPS=1 VULTI_ROOTS=$D/s/roots.pem VULTI_AREA=$D/s/area12.json
r() { sandbox-exec -D HOME=$HOME -f $E/vb/reports/handoff/mac/baseline-time/isolate.sb $E/vulti-ui walk $1 $2.txt > $2.log 2>&1; }
VULTI_NAME="Mac A" r a A & x=$!; VULTI_NAME="Mac B" r b B & y=$!; wait $x; wait $y; cat B.log; tail -16 A.log; cut -c19- s/front.log | sort | uniq -c; exec 8>&-; kill $s
