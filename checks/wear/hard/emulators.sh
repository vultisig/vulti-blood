#!/bin/sh
# emulators.sh WATCH PHONE KILLS EVENTS     the built watch app (WEAR_FOR_EMULATOR) treated badly, on two emulators joined as in checks/wear/pair.sh: WATCH helps
# one test vault already, PHONE has pair/src/Phone.kt. No room while a share is saved; the app killed at any moment of a join; presses anywhere.
# YES: a command that waits for the question on the watch and presses yes (it knows the screen). Both rooted; test vaults only.
set -u
ADB=${ADB:-adb}; W="$ADB -s $1" H="$ADB -s $2" p=org.vulti.blood d=/data/data/org.vulti.blood/no_backup/cosigner; wrong=0
bad() { echo "WRONG: $*"; wrong=$((wrong + 1)); }
front() { $W shell "input keyevent KEYCODE_WAKEUP; am start -W -n $p/com.vulti.watch.WatchActivity" | grep -c "Status: ok"; }
phone() { $H shell "am force-stop org.vulti.blood.pair; logcat -c; am start -n org.vulti.blood.pair/com.vulti.pair.Phone --ez keep true" > /dev/null; }
heard() { n=0; until $H shell "logcat -d -s pair" | grep -qE "$1"; do n=$((n + 1)); [ $n -lt ${2:-75} ] || return 1; sleep 4; done; }
kept() { $W shell "cd $d && sha256sum * 2>/dev/null" | tr -d '\r' | grep -v '\.tmp$' | sort; }
first=$(kept); [ -n "$first" ] || { echo "the watch helps no vault yet"; exit 2; }; $W shell "logcat -b crash -c; logcat -c"; had=$(printf '%s\n' "$first" | wc -l)
echo "-- no room where the shares are"
# A whole disk with no room ends the emulator's Bluetooth first. So the folder alone, as the running app sees it, is a file system with one page free: a share takes two.
front > /dev/null; sleep 5; a=$($W shell pidof $p); u=$($W shell "stat -c %u $d"); pages=$($W shell "stat -c %s $d/*" | tr -d '\r' | awk '{n += int(($1 + 4095) / 4096)} END {print n}')
$W shell "rm -f $d/*.tmp; rm -rf /data/local/tmp/share; cp -r $d /data/local/tmp/share; nsenter -t $a -m -- sh -c 'mount -t tmpfs -o size=$((pages * 4 + 4))k,uid=$u,gid=$u,mode=700 tmpfs $d && cp /data/local/tmp/share/* $d/ && chown $u:$u $d/* && df -k $d | tail -1'; rm -r /data/local/tmp/share"
inside() { $W shell "nsenter -t $a -m -- sh -c 'cd $d && sha256sum *'" | tr -d '\r' | grep -v '\.tmp$' | sort; }
[ "$(inside)" = "$first" ] || bad "the small file system is not set up"
phone; heard "takes the connection"; $YES > /dev/null; heard "the watch is added" 40; $H shell "logcat -d -s pair" | grep "the watch is added" | cut -c32-200
$W shell "logcat -d -s Vulti" | grep join | tail -1 | cut -c20-160; [ "$(inside)" = "$first" ] || bad "what it kept is not what it was"; [ "$($W shell pidof $p)" = "$a" ] || bad "the app ended"
$H shell "logcat -d -s pair" | grep -q "FAIL *the watch is added" || bad "the phone was not told no"
$W shell "nsenter -t $a -m -- ls -la $d; am force-stop $p"; front > /dev/null; sleep 5; [ "$(kept)" = "$first" ] || bad "a share from before is another"
echo "-- with room again"; for t in 1 2 3; do phone; heard "takes the connection"; $YES > /dev/null; t0=$(date +%s); heard "the watch is added"; span=$(($(date +%s) - t0)); heard "is kept|the watch is added \((Fail|null)" && $H shell "logcat -d -s pair" | grep -q "is kept" && break; done
$H shell "logcat -d -s pair" | grep "checks," | cut -c32-; $H shell "logcat -d -s pair" | grep -q "6 checks, 0 failed" || bad "not added with room"
[ -z "$(printf '%s\n' "$first" | grep -vxF "$(kept)")" ] || bad "a share from before is another"; [ "$(kept | wc -l)" = $((had + 1)) ] || bad "$(kept | wc -l) shares, $((had + 1)) wanted"
echo "-- killed in a join, $3 times, in the second half of the $span s it takes and a little after"; none=0 saved=0 k=0
while [ $k -lt $3 ]; do k=$((k + 1)); was=$(kept); phone; heard "takes the connection" || bad "no connection at $k"; $YES now > /dev/null; ms=$(python3 -c "import random; print(random.uniform(0.5, 1.15) * $span)")
    $W shell "sleep $ms; kill -9 \$(pidof $p)"; now=$(kept); [ -z "$(printf '%s\n' "$was" | grep -vxF "$now")" ] || bad "a share that was there is gone or another, at $k"
    echo "  $k: after $ms s, $(printf '%s\n' "$now" | wc -l) shares"
    if [ "$was" = "$now" ]; then none=$((none + 1)); else saved=$((saved + 1)); fi
    $W shell "stat -c '%s %n' $d/*" | awk '$1 < 4000 && !/tmp/ {print "SHORT " $0}' | grep . && bad "a share cut short at $k"; [ "$(front)" = 1 ] || bad "it does not start after $k"; sleep 6; done
echo "killed: $none before its share was saved, $saved after; files half written beside: $($W shell "ls $d" | grep -c tmp)"
for t in 1 2 3; do phone; heard "takes the connection"; $YES > /dev/null; heard "is kept|the watch is added \((Fail|null)" && $H shell "logcat -d -s pair" | grep -q "is kept" && break; done
$H shell "logcat -d -s pair" | grep "checks," | cut -c32-; $H shell "logcat -d -s pair" | grep -q "6 checks, 0 failed" || bad "not added after the kills"
echo "-- $4 presses anywhere (two of them, \"...\" and Stop, end the help for every vault: the shares may be gone after it, and phones.xml empty)"; # Other apps' faults are passed over: Google's own screen ends again and again in an emulator whose Google services are switched off (pair.sh's notes).
$W shell "monkey -p $p --throttle 40 --pct-syskeys 0 --ignore-crashes --ignore-timeouts -s 7 -v $4" | grep -E "^// (CRASH|NOT RESP)|aborted|Events injected" | sed 's/ (pid.*//' | sort | uniq -c
c=$($W shell "logcat -d -b crash" | grep -c "Process: $p"); [ "$c" = 0 ] || bad "$c crashes"; front > /dev/null; sleep 5; [ -n "$($W shell pidof $p)" ] || bad "it does not run in the end"
[ "$(kept | wc -l)" -gt 0 ] || [ "$($W shell "grep -c string /data/data/$p/shared_prefs/phones.xml")" = 0 ] || bad "the shares are gone and nobody pressed Stop"
echo "emulators: $c crashes, $wrong wrong"; [ $wrong = 0 ]
