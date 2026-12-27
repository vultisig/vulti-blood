# round.sh old|new pulls|taps N HOW : HOW front (the window has the keys at each press) or asis (it opens without them, as in e90); with the other program running
E=SCRATCH/e103; t=$1 s=$2 n=$3 how=$4 other=${5:-panel}; N=$s-$t-$how-$n${TAG:-}; cd $E/cwd
idle(){ ioreg -c IOHIDSystem -r -d1 -k HIDIdleTime | awk '/"HIDIdleTime"/{printf "%d",$NF/1e9; exit}'; }
i=0; [ $how$other = asisnone ] || while [ $(idle) -lt 30 ]; do sleep 5; i=$((i+1)); [ $i -gt 100 ] && { echo "$N: a person is at the Mac, not run"; exit 7; }; done
rm -rf $E/w-$N; if [ $s != pulls ]; then mkdir $E/w-$N; else cp -R $E/w0 $E/w-$N; fi; export BLOOD_UI_TEST_PASTEBOARD=org.vulti.blood.pull.test; [ $how = front ] && export DK_FRONT=1
DYLD_INSERT_LIBRARIES=$E/${KIT:-kit}.dylib DRAGKIT=$E/dk/$s.txt "$E/$t-dk/Vulti Blood Pull.app/Contents/MacOS/vulti-blood" window $E/w-$N > $E/dk/$N.out 2>&1 & p=$!
until grep -q "mark ready" $E/dk/$N.out; do sleep 0.3; kill -0 $p 2>/dev/null || { echo "$N: ended early"; tail -5 $E/dk/$N.out; exit 1; }; done
q=; [ $other = none ] || { $E/taker $((n*7+3)) 400 $other > $E/dk/$N.taker 2>&1 & q=$!; }
j=0; while kill -0 $p 2>/dev/null; do sleep 1; j=$((j+1)); [ $j -gt 700 ] && { echo "$N: ended at the limit"; kill $p; }; done
[ -z "$q" ] || kill $q 2>/dev/null; wait $p; echo "exit $?" >> $E/dk/$N.out; rm -rf $E/w-$N
python3 $E/sum.py $N; echo "  idle after $(idle) s, load $(uptime | sed 's/.*averages: //')"
