. SCRATCH/mac3/e69/env.sh; cd $E; B=$E/vbs/target/ui-secure; export BLOOD_UI_TEST_PASTEBOARD=vulti-ui-secure-probe
p10(){ local k=$1 d=$E/sec/p10-$1; rm -rf $d; mkdir -p $d; mkfifo $d/in; UISEC_HOOKS=1 UISEC_LIMIT=60 $B/uisec < $d/in > $d/log 2>&1 & local p=$!; exec 3> $d/in; sleep 2
 $B/ax $p focus:AXSecureTextField >/dev/null; sleep .5; printf 'Test-1!amber' | sec/p5/post $p units >/dev/null; sleep .4; echo "cmd 7" >&3; sleep .8; ./still $p $d/1-revealed.png; $B/ax $p tree | grep -E 'Secure|holds' > $d/tree-1.txt
 ./filmpid $p 11 $d 10 85 520 60 > $d/film.txt & local f=$!; sleep 1; now(){ python3 -c 'import time;print("%.4f"%time.clock_gettime(time.CLOCK_UPTIME_RAW))'; }
 if [ $k = cover ]; then r69/front 200 100 1100 800 5 & c=$!; else echo "min $(now) $(./axmin $p on)" >> $d/when.txt; fi
 sleep 2; echo "locked $(now)" >> $d/when.txt; $B/ax $p press:Lock >> $d/when.txt; sleep .7; $B/ax $p tree | grep holds >> $d/when.txt; ./still $p $d/2-hidden-after-lock.png; touch $d/go
 if [ $k = cover ]; then wait $c; echo "uncovered $(now)" >> $d/when.txt; else sleep 1.5; echo "restore $(now) $(./axmin $p off)" >> $d/when.txt; fi
 sleep .3; ./still $p $d/3-back.png; $B/ax $p tree | grep -E 'Secure|holds' > $d/tree-2.txt; wait $f; kill $p; exec 3>&-; rm -f $d/in; }
for k in cover min; do for n in a b; do p10 $k > sec/p10-$k.log 2>&1; rm -rf sec/P-$k-$n; mv sec/p10-$k sec/P-$k-$n; done; done; date +%s > last
