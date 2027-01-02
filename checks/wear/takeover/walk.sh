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
for n in $([ -n "${PART:-}" ] && echo 1 || echo 1 2 3); do watch open > /dev/null; unlock "26.9-$n" && opened "26.9-$n"; done; shot base
[ "${UNTIL:-}" != base ] || finish
say "ours over the phone's"; put $PH phone-ours; u=$(h "stat -c %u $R"); h "f=$R/no_backup/vulti/local-only; echo > \$f; chown $u:$u \$f; chmod 600 \$f; restorecon \$f; ls \$f" | grep -q local-only || { echo "local-only is not there"; exit 1; }
for n in $([ -n "${PART:-}" ] || echo 1 2 3); do watch open > /dev/null; unlock "ours-269-$n" && opened "ours-269-$n"; done; shot ours-phone
say "ours over the watch's"; w "am force-stop $P"; share share-0; put $WA watch-ours; share share-1; cmp -s "$S/share-0" "$S/share-1" && right "the share is byte for byte 26.9's" || wrong "the share changed by the update"
watch open 'see Allow 60' 'shot asks' 'tap Allow' 'see Add as complication 60' list || { wrong "Android's question for notices did not come by itself"; shot notices; }
watch open 'tap Add as complication' 'see Hold the watch face* 10' 'shot face' back 'see Add as complication 10' && right "how the mark gets on the face" || wrong "the page on the mark"
has "$(w "dumpsys package $P")" 'BIND_COMPLICATION_PROVIDER' && right "the mark's service is there" || wrong "no service for the mark"
has "$(w "dumpsys package $P")" 'POST_NOTIFICATIONS: granted=true' && right "notices are allowed" || wrong "notices are not allowed"; kept | sed 's/^/    watch: /'
unlock ours-front && opened ours-front; share share-2; cmp -s "$S/share-0" "$S/share-2" && right "the share is still 26.9's" || say "the share was written anew by ours"
notice() { for _ in $(seq 120); do has "$(w 'dumpsys notification --noredact')" 'asking to unlock' && return 0; sleep 0.25; done; return 1; }
closed() { # NAME: Home on the watch, an ask, the notice, a tap on it
    t=$(date +%s%N); unlock "$1" || return 1; t=$(date +%s%N); notice || { wrong "$1: no notice"; on $WA logcat -d -s Vulti | tail -20; return 1; }; right "$1: the notice after $((($(date +%s%N) - t) / 1000000)) ms"
    tapped "$1" || { wrong "$1: the notice could not be tapped"; watch open > /dev/null; return 1; }; opened "$1" && { sleep 6; front_ && wrong "$1: the watch app stays" || right "$1: the watch app went away by itself"; }; }
words() { w 'uiautomator dump /sdcard/n.xml > /dev/null 2>&1; cat /sdcard/n.xml' | python3 -c 'import re,sys; print("      after the tap: " + "; ".join(x for x in re.findall(r"(?:text|content-desc)=\"([^\"]+)\"", sys.stdin.read()))[:300])'; }
where() { w 'uiautomator dump /sdcard/n.xml > /dev/null 2>&1; cat /sdcard/n.xml' | python3 -c 'import re,sys
for n in re.findall(r"<node [^>]*>", sys.stdin.read()):
    g = lambda k: (re.search(k + "=\"([^\"]*)\"", n) or [0, ""])[1]
    if re.search(sys.argv[1], g("text") + g("content-desc")):
        b = list(map(int, re.findall(r"\d+", g("bounds")))); print((b[0] + b[2]) // 2, (b[1] + b[3]) // 2); break' "$1"; }
seen() { where 'asking to unlock'; }
front_() { has "$(w 'dumpsys window' | grep mCurrentFocus)" $P; }
tapped() { # the one press: the notice, which the watch shows by itself, and its button; a tap on the card first if the button is not on it yet
    local i at; for i in 1 2 3 4; do at=$(seen); [ -z "$at" ] || break; w 'input swipe 227 440 227 60 200; sleep 1'; done; [ -n "$at" ] || { say "    no notice on the screen"; return 1; }; [ $i = 1 ] || say "    the notice had to be looked for"
    [ "$1" != closed-1 ] || { words; shot "notice"; }
    b=$(where '^(Unlock|Send code)$'); [ -n "$b" ] && say "    the button is on the notice at once" || { w "input tap $at; sleep 1"; front_ && { wrong "$1: a tap beside the button opens the app"; return 1; }; b=$(where '^(Unlock|Send code)$'); }
    [ -n "$b" ] || { words; return 1; }; w "input tap $b; sleep 1.5"; front_ && { right "$1: Unlock pressed on the notice: the app is open"; return 0; }; words; return 1; }
on $WA shell dumpsys battery unplug > /dev/null   # a watch on its charger shows a notice otherwise
if [ "${PART:-}" = pieces ]; then . "$(dirname "$0")/pieces.sh"; finish; fi
if [ "${PART:-}" = many ]; then . "$(dirname "$0")/many.sh"; finish; fi
if [ "${PART:-}" = one ]; then . "$(dirname "$0")/one.sh"; finish; fi
if [ "${PART:-}" = two ]; then . "$(dirname "$0")/two.sh"; finish; fi
if [ "${PART:-}" = rest ]; then . "$(dirname "$0")/rest.sh"; finish; fi
for n in $(seq "${ASKS:-4}"); do w 'am start -a android.intent.action.MAIN -c android.intent.category.HOME > /dev/null; sleep 2'; closed "closed-$n"; done
# Worn, a watch stays unlocked while its face sleeps; an emulator has no wrist and would lock: a locked watch shows nothing, as it should.
linked() { for _ in $(seq 120); do has "$(on $WA logcat -d -s Vulti)" 'watch link: connected' && return 0; sleep 0.25; done; return 1; }
early() { # NAME: the phone's app opened: the link, and no notice; then the press of Unlock, before the name and the PIN: the notice; tapped then, and the vault opens after them with nothing more to press on the watch
    h "am force-stop $P"; open_ $PH; w 'am start -a android.intent.action.MAIN -c android.intent.category.HOME > /dev/null'; sleep 2; on $WA logcat -c; say "    the watch's clock $(w date +%T.%3N)"; t=$(date +%s%N); phone open 'see Unlock 60' > "$S/e-$1" 2>&1 || { wrong "$1: the phone's locked page"; tail -25 "$S/e-$1"; return 1; }
    linked && right "$1: the link $((($(date +%s%N) - t) / 1000000)) ms after the phone's app was opened" || { wrong "$1: no link before the press"; on $WA logcat -d -s Vulti | tail -12; }
    on $WA logcat -d -s Vulti | grep -E "heard|connected" | head -2 | cut -c7-80
    sleep 4; has "$(w 'dumpsys notification --noredact')" 'asking to unlock' && wrong "$1: a notice before the press" || right "$1: no notice before the press"
    t=$(date +%s%N); phone 'tap Unlock' > "$S/e-$1" 2>&1 || { wrong "$1: Unlock could not be pressed"; tail -25 "$S/e-$1"; return 1; }; say "    $1: the press itself took $((($(date +%s%N) - t) / 1000000)) ms here"
    notice || { wrong "$1: no notice at the press"; on $WA logcat -d -s Vulti | tail -12; return 1; }
    right "$1: the notice $((($(date +%s%N) - t) / 1000000)) ms after the press, nothing typed yet"; [ "${2:-}" = left ] && return 0
    tapped "$1" || { wrong "$1: not tapped"; return 1; }; phone "field Vault name = $V" 'tap Unlock' > "$S/u-$1" 2>&1; pin 90 && opened "$1"; }
for n in 1 2 3; do early "early-$n"; done; early early-left left; phone back back > /dev/null; sleep 6; has "$(w 'dumpsys notification --noredact')" 'asking to unlock' && { wrong "left: the notice stays"; on $WA logcat -d -s Vulti | tail -12; } || right "left: the notice is gone"
say "the watch's face asleep"; w 'svc power stayon false; settings put secure lockscreen.power_button_instantly_locks 0; settings put secure lock_screen_lock_after_timeout 1800000'; for n in 1; do w 'am start -a android.intent.action.MAIN -c android.intent.category.HOME > /dev/null; sleep 2; input keyevent SLEEP; sleep 5'; say "    the screen: $(w 'dumpsys power' | grep -m1 mWakefulness=), $(w 'dumpsys trust' | grep -om1 'deviceLocked=[01]')"; closed "asleep-$n"; done; w 'svc power stayon true; input keyevent WAKEUP'
say "a notice that is wiped away"; w 'am start -a android.intent.action.MAIN -c android.intent.category.HOME > /dev/null; sleep 2'; unlock wiped; notice && { w 'am start -a android.intent.action.MAIN -c android.intent.category.HOME > /dev/null; sleep 1; service call notification 1' > /dev/null; for i in 1 2 3; do at=$(seen) && [ -n "$at" ] && w "input swipe ${at% *} ${at#* } 450 ${at#* } 150; sleep 1"; w 'dumpsys notification --noredact' > "$S/n"; grep -q 'asking to unlock' "$S/n" || break; done
    grep -q 'asking to unlock' "$S/n" && say "    it could not be wiped here" || { phone 'see Declined on your watch* 15' > "$S/wiped" 2>&1 && right "wiped: the phone says so" || { wrong "wiped: the phone does not say so"; tail -14 "$S/wiped"; }; }; }
for n in $(seq "${RESTARTS:-1}"); do say "the watch started again, its app not opened ($n)"; on $WA reboot; sleep 5; on $WA wait-for-device; until [ "$(w getprop sys.boot_completed)" = 1 ]; do sleep 1; done; ready $WA; sleep 20; on $WA shell dumpsys battery unplug; closed "restarted-$n"; on $WA logcat -d -s Vulti | grep -i "heard" | tail -2; done
say "after a use the watch listens more often, and ten minutes later not, its process gone"; say "    $(on $WA logcat -d -s Vulti | grep -c 'wake: quicker') times quicker"; sleep 5; w "am kill $P"; sleep 2; [ -z "$(w pidof $P)" ] && say "    its process is gone" || say "    its process is still there"
has "$(w dumpsys alarm)" com.vulti.watch.REST && right "the system's alarm is set" || wrong "no alarm"; on $WA logcat -c; for _ in $(seq 75); do has "$(on $WA logcat -d -s Vulti)" 'wake: at rest' && break; sleep 10; done; has "$(on $WA logcat -d -s Vulti)" 'wake: at rest' && right "at rest again, by the alarm" || wrong "it never went back to rest"
say "26.9 back on the watch"; put $WA watch-269 -d; share share-3; watch open 'see Ready 60' list; unlock back-watch && opened back-watch
watch open 'tap Stop being a co-signer' 'see Stop helping* 20' 'tap Stop' 'see Add on your phone 30' && right "26.9 stops, and helps none" || wrong "26.9 after Stop"; kept | sed 's/^/    watch: /'
finish
