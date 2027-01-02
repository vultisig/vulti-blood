#!/bin/bash
# walk.sh FOLDER     26.9's phone and watch, joined; then ours over the phone's, over the watch's, asks with the watch's app closed, and 26.9 back on each.
# FOLDER: phone-269.apk, watch-269.apk, bond.jar (build-269.sh), phone-ours.apk (checks/android/takeover/build-ours.sh), watch-ours.apk (build-ours-watch.sh).
set -uo pipefail; . "$(dirname "$0")/lib.sh"; V="wrist test vault"
finish() { crashes > "$S/crashes"; [ -s "$S/crashes" ] && { bad=$((bad + 1)); say "WRONG: a crash"; cat "$S/crashes"; }; say "$good right, $bad WRONG"; [ $bad = 0 ]; exit; }
ready $WA; ready $PH; say "watch: Android $(w getprop ro.build.version.release), $(w getprop ro.build.characteristics); phone: Android $(h getprop ro.build.version.release)"; bond || finish
say "26.9 on both, joined"; put $WA watch-269; put $PH phone-269 -g; for p in BLUETOOTH_CONNECT BLUETOOTH_SCAN; do w pm grant $P android.permission.$p; done
watch open 'see Add on your phone 60' list || finish
h "am start -W -n $P/com.vulti.app.WatchMaker --es op join" > /dev/null; pin 120; pin 120
watch 'see Be a co-signer 120' 'tap Be a co-signer' || wrong "the watch did not ask"
for _ in $(seq 120); do m=$(h "cat $R/files/maker.txt 2> /dev/null"); { has "$m" 'DONE join' || has "$m" FAILED; } && break; sleep 1; done; h "cat $R/files/maker.txt" | tee "$S/joined" | sed 's/^/    /'
grep -q '^DONE join' "$S/joined" && right "joined" || { wrong "not joined"; on $PH logcat -d -s MAKER Vulti | tail -30; on $WA logcat -d -s Vulti | tail -30; shot join; finish; }
h am force-stop $P; share share-0; kept | sed 's/^/    watch: /'
unlock() { # NAME: the phone's app opened anew, the vault's name, the PIN; the watch answers
    h "am force-stop $P"; open_ $PH; phone open 'see Unlock 60' 'tap Unlock' 'see Vault name 30' "field Vault name = $V" 'tap Unlock' > "$S/u-$1" 2>&1 || { wrong "$1: the phone's first pages"; tail -25 "$S/u-$1"; return 1; }; pin 90; }
opened() { t=$(date +%s%N); { phone "see bank.example* ${2:-60}" >> "$S/u-$1" 2>&1 || { phone 'tap Got it' 'see bank.example* 10' >> "$S/u-$1" 2>&1; }; } && right "$1: open by the watch, $((($(date +%s%N) - t) / 1000000)) ms after the PIN" || { wrong "$1: not opened"; tail -25 "$S/u-$1"; on $WA logcat -d -s Vulti | tail -12; return 1; }; }
: "the help that it shows the first times"; for n in 1 2; do phone open 'see Got it 20' 'tap Got it' > /dev/null; h "am force-stop $P"; done
for n in 1 2 3; do watch open > /dev/null; unlock "26.9-$n" && opened "26.9-$n"; done; shot base
[ "${UNTIL:-}" != base ] || finish
say "ours over the phone's"; put $PH phone-ours; u=$(h "stat -c %u $R"); h "f=$R/no_backup/vulti/local-only; echo > \$f; chown $u:$u \$f; chmod 600 \$f; restorecon \$f; ls \$f" | grep -q local-only || { echo "local-only is not there"; exit 1; }
for n in 1 2 3; do watch open > /dev/null; unlock "ours-269-$n" && opened "ours-269-$n"; done; shot ours-phone
say "ours over the watch's"; w "am force-stop $P"; share share-0; put $WA watch-ours; share share-1; cmp -s "$S/share-0" "$S/share-1" && right "the share is byte for byte 26.9's" || wrong "the share changed by the update"
watch open 'see Show when* 30' 'shot asks' 'tap Allow' 'wait 2' list || wrong "our watch app did not ask for its notices"; watch 'tap Allow' 'see Ready 60' || { wrong "Android's question for notices"; shot notices; }
has "$(w "dumpsys package $P")" 'POST_NOTIFICATIONS: granted=true' && right "notices are allowed" || wrong "notices are not allowed"; kept | sed 's/^/    watch: /'
unlock ours-front && opened ours-front; share share-2; cmp -s "$S/share-0" "$S/share-2" && right "the share is still 26.9's" || say "the share was written anew by ours"
notice() { for _ in $(seq 120); do has "$(w 'dumpsys notification --noredact')" 'asking to unlock Vulti' && return 0; sleep 0.25; done; return 1; }
closed() { # NAME: Home on the watch, an ask, the notice, a tap on it
    t=$(date +%s%N); unlock "$1" || return 1; t=$(date +%s%N); notice || { wrong "$1: no notice"; on $WA logcat -d -s Vulti | tail -20; return 1; }; right "$1: the notice after $((($(date +%s%N) - t) / 1000000)) ms"; shot "$1"
    watch 'tap Tap to approve*' > "$S/t-$1" 2>&1 || { tail -30 "$S/t-$1"; wrong "$1: the notice could not be tapped"; return 1; }; opened "$1"; }
for n in $(seq "${ASKS:-10}"); do w 'input keyevent HOME; sleep 2'; closed "closed-$n"; done; w 'input keyevent HOME'
say "the watch started again, its app not opened"; on $WA reboot; sleep 5; on $WA wait-for-device; until [ "$(w getprop sys.boot_completed)" = 1 ]; do sleep 1; done; ready $WA; sleep 20; closed restarted
say "26.9 back on the watch"; put $WA watch-269 -d; share share-3; watch open 'see Ready 60' list; unlock back-watch && opened back-watch
watch open 'tap Stop being a co-signer' 'see Stop helping* 20' 'tap Stop' 'see Add on your phone 30' && right "26.9 stops, and helps none" || wrong "26.9 after Stop"; kept | sed 's/^/    watch: /'
finish
