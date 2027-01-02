#!/bin/bash
# resets.sh FOLDER later|first|copy|saved|count     the phone is reset without a word to its disk (sysrq b), and what lies there afterwards is written down BEFORE anything touches it.
#   later   ours took 26.9's place before and settled: resets under an ordinary start, and under a save
#   first   26.9's folder copied back, synced, left alone; then resets under the first start of ours
#   copy    26.9's folder copied back and a reset at once, sooner and later; ours is switched off and never runs until all is written down
set -uo pipefail; mode=$2; . "$(dirname "$0")/lib.sh"; ready; B=/data/local/tmp/before; red=0; nr=0; lc=
keyrows() { u=$(sh_ "stat -c %u $R")   # alias, row, when Android made it: read on the phone, not from a copy
    sh_ "sqlite3 /data/misc/keystore/persistent.sqlite \"select e.alias, e.id, m.data from keyentry e left join keymetadata m on m.keyentryid = e.id and typeof(m.data) = 'integer' and m.data between 1600000000000 and 2600000000000 where e.namespace = $u and e.alias is not null order by e.alias, e.id, m.data\"" |
        python3 -c 'import sys, datetime
for l in sys.stdin:
    a, i, t = (l.strip().split("|") + ["", ""])[:3]; print(a, i, datetime.datetime.fromtimestamp(int(t) / 1000, datetime.timezone.utc).strftime("%H:%M:%S.%f")[:12] if t.isdigit() else "")' > "$S/$1"; }
listen() { [ -z "$lc" ] || { kill "$lc" 2> /dev/null; wait "$lc" 2> /dev/null; }; "$ADB" logcat -b main,system,events,crash -v time > "$S/log-$nr" 2> /dev/null < /dev/null & lc=$!; }
ran() { grep -hE "am_proc_start.*$P|am_crash.*$P|keystore2.*(elet|enerat)" "$S/log-$nr" | sed -E 's/^([0-9-]+ [0-9:.]+) ./\1/' | cut -c1-210 | tail -6 | sed 's/^/      /'; }
unlocked() { [ "$(sh_ getprop sys.user.0.ce_available)" = true ]; }
back_up() { # after a reset: the boot, what lies there while the phone is locked and once it is open; nothing is started here
    for _ in $(seq 60); do x=$(booted); [ -n "$x" ] && [ "$x" != "$boot" ] && break; "$ADB" reconnect offline > /dev/null 2>&1; sleep 2; done
    if [ -z "$(booted)" ]; then say "  the emulator itself fell: started again"; pkill -9 -f qemu-system || :; sleep 3; rm -f "${AVD_LOCKS:-/nowhere}"/*.lock; $AGAIN > "$S/again" 2>&1 || { echo "it does not come back"; exit 3; }; fi
    for _ in $(seq 90); do [ "$(sh_ getprop sys.boot_completed)" = 1 ] && break; sleep 2; done; nr=$((nr + 1)); a root > /dev/null; sleep 3; a wait-for-device; listen; boot=$(booted)
    store files-locked; w="locked: $(unlocked && echo no || echo yes), $(wc -l < "$S/files-locked") files to be seen then"; for _ in $(seq 20); do unlocked && break; sh_ 'input keyevent WAKEUP; sleep 1; wm dismiss-keyguard; sleep 2; input text 1234; input keyevent 66; sleep 3'; done
    unlocked || { say "  STILL LOCKED after $w: nothing can be read"; exit 3; }; store files-k; prefs prefs-k; keyrows keys-k; say "  after the reset ($w, then opened): $(wc -l < "$S/files-k") files, empty: $(grep e3b0c44298fc "$S/files-k" | cut -c67- | grep -vcE '\.lock$|/moved$|local-only|had-vault|remind-off'), user: $(sh_ "dumpsys user" | grep -oE "RUNNING_[A-Z]+" | head -1), installed: $(sh_ "dumpsys package $P" | grep -oE "versionCode=[0-9]+" | head -1), key rows: $(wc -l < "$S/keys-k")"; }
keep_it() { # of a red one: the app's folder and the keystore's database as they lie there, before anything starts ours. Beside `seen`, so never uploaded
    mkdir -p "$W/kept/$nr"; "$ADB" exec-out "tar -C /data/data -cf - $P" < /dev/null > "$W/kept/$nr/app.tar" 2> /dev/null; "$ADB" exec-out "tar -C /data/misc -cf - keystore" < /dev/null > "$W/kept/$nr/keystore.tar" 2> /dev/null
    say "  kept: $(tar -tf "$W/kept/$nr/app.tar" | wc -l) entries of the folder, the keystore's $(tar -tf "$W/kept/$nr/keystore.tar" | tr '\n' ' ')"; }
compare() { # WHAT ALLOWED: against files-0, prefs-0, keys-0
    f=$($2 files-0 files-k | tr '\n' ' '); k=$(gone keys-0 keys-k); n=$(gone keys-k keys-0); p=$(gone prefs-0 prefs-k | cut -c67- | tr '\n' ' ')
    say "  $1: files that differ or are gone: $(echo $f | wc -w), preferences: $(echo $p | wc -w), key rows gone: $(printf %s "$k" | grep -c .), new: $(printf %s "$n" | grep -c .)"
    [ -z "$f$k$p" ] || { red=$((red + 1)); say "  DIFFERENT $f $p"; keep_it; printf '%s\n' "was $k" "now $n" | sed 's/^/      /'; ran; }; }
under() { # SECONDS: ours is started and the phone reset that long after its process is there
    timeout 25 "$ADB" shell "echo 1 > /proc/sys/kernel/sysrq; (am start -n $P/com.vulti.app.MainActivity > /dev/null 2>&1 &); i=0; while ! pidof $P > /dev/null; do i=\$((i+1)); [ \$i -lt 3000 ] || exit; done; sleep $1; echo b > /proc/sysrq-trigger" < /dev/null > /dev/null 2>&1; back_up; }
place() { python3 - "$1" << 'P'
import os, re, subprocess, sys
for _ in range(12):   # a caret that blinks keeps the screen from being quiet: again until one look succeeds
    x = subprocess.run([os.environ["ADB"], "shell", "rm -f /sdcard/w.xml; uiautomator dump /sdcard/w.xml > /dev/null 2>&1; cat /sdcard/w.xml"], capture_output=True, text=True, stdin=subprocess.DEVNULL).stdout
    for n in re.findall(r"<node [^>]*>", x):
        if f'"{sys.argv[1]}"' in n and 'enabled="true"' in n: b = list(map(int, re.findall(r"\d+", re.search(r'bounds="([^"]*)"', n)[1]))); print((b[0] + b[2]) // 2, (b[1] + b[3]) // 2); sys.exit()
P
}
export ADB
a uninstall $P > /dev/null 2>&1; T=300 a install "$W/maker.apk" | tail -1; maker make 2 made; maker check 2 check-0; [ $bad = 0 ] || { say "26.9 itself could not make or open its vaults here: ours was never started, nothing is said of it"; exit 1; }; preferences; listen
case $mode in
later)
    put ours; local_only; ours_opens 0 'first test vault'; ours_opens 1 'second test vault'; ours_opens 0 'first test vault'; sh_ "am force-stop $P; sync"; sleep 3; store files-0; theirs files-0; prefs prefs-0; keyrows keys-0
    say "ours has settled: $(wc -l < "$S/files-0") files, keys: $(cut -d' ' -f1 "$S/keys-0" | tr '\n' ' ')"
    # What a start and a save may write, of what lies there now; everything else has to stay, and nothing may go.
    may() { spoiled "$1" "$2" | grep -vE "^\./homes/[01]/(main\.log|activity\.bin|quick(-memo|-decoy)?\.bin|slots/[0-9a-f]+|ssh-root\.bin|vault\.copy|blobs/.*|inbox.*)$|^\./(front|items/.*|settings/.*|network.*|ssh-keys.*)$"
        comm -23 <(cut -c67- "$S/$1" | sort) <(cut -c67- "$S/$2" | sort) | sed 's/$/ (gone)/'; }
    for d in 0 0.05 0.15 0.3 0.6 1.2 2.5; do say "a reset $d s into an ordinary start"; under $d; compare "ordinary start" may; done
    ours_opens 0 'first test vault'; ours_opens 1 'second test vault'
    i=0; kept=; for d in 0 0.3 1 3 12; do i=$((i + 1)); say "a reset $d s after Save"
        keep=1 ours_opens 0 'first test vault'; owner_comes
        printf '%s\n' 'shell input swipe 360 500 360 1400 300' 'wait 2' 'at 634 1258' 'wait 1' 'tap Login' "field Site = save$i.example" 'field Username = zoe' 'field Password = Test-of-save' | walk > "$S/form" 2>&1 || { wrong "the form"; tail -12 "$S/form" | masked; }
        xy=$(place Save); [ -n "$xy" ] || { wrong "no Save: nothing is saved here"; tail -5 "$S/form"; sh_ "input keyevent HOME"; continue; }; seen=no; [ $d != 12 ] || seen="asked"
        timeout 40 "$ADB" shell "echo 1 > /proc/sys/kernel/sysrq; input tap $xy; sleep $d; echo b > /proc/sysrq-trigger" < /dev/null > /dev/null 2>&1; owner_goes; back_up; compare "under a save" may
        ours_opens 0 'first test vault'; say "  the login saved then: $(grep -c "save$i.example" "$S/open-0" | sed 's/^0$/not there/; s/^[1-9].*/there/')$([ $seen = no ] || echo ' (12 s: it has to be)'), those saved before: $(for j in $kept; do grep -q "save$j.example" "$S/open-0" && printf '%s ' $j || printf '%s-GONE ' $j; done)"
        ! grep -q "save$i.example" "$S/open-0" || kept="$kept $i"; [ $d != 12 ] || grep -q "save$i.example" "$S/open-0" || { red=$((red + 1)); say "  A SAVE OF 12 S AGO IS NOT THERE"; }; done
    ours_opens 1 'second test vault' ;;
saved) . "$here/saved.sh" ;;
count) . "$here/count.sh" ;;
first)
    put ours; local_only; sh_ "am force-stop $P; rm -rf $B; mkdir $B; cp -a $R/. $B/; sync"; store files-0; theirs files-0; prefs prefs-0; keyrows keys-0
    back() { sh_ "am force-stop $P; find $R -mindepth 1 -maxdepth 1 -exec rm -rf {} +; cp -a $B/. $R/; restorecon -R $R; sync"; sleep 4; store files-k; cmp -s "$S/files-0" "$S/files-k" || { echo "the copy is not whole"; exit 1; }; }
    for d in 0 0.05 0.1 0.15 0.2 0.3 0.45 0.7 1.2 2.5 5; do say "a reset $d s into the first start"; back; under $d; compare "first start" spoiled
        say "  main.roster: $(grep '/main.roster$' "$S/files-k" | while read -r h f; do grep -qx "$h  $f" "$S/files-0" && printf 'old ' || printf 'new '; done)"
        case $d in 0.1|0.3|1.2|5) ours_opens 0 'first test vault'; ours_opens 1 'second test vault' ;; esac; done ;;
copy)
    put ours; local_only; sh_ "am force-stop $P; rm -rf $B; mkdir $B; cp -a $R/. $B/; sync"; store files-0; theirs files-0; prefs prefs-0; keyrows keys-0
    for d in 0 0.2 1 3 8 mid; do say "a reset $d s after the copy, ours switched off"; sh_ "pm disable $P" > /dev/null; c="sleep $d"; l="cp -a $B/. $R/; restorecon -R $R"; [ $d != mid ] || { c=:; l=:; }
        timeout 40 "$ADB" shell "echo 1 > /proc/sys/kernel/sysrq; am force-stop $P; find $R -mindepth 1 -maxdepth 1 -exec rm -rf {} +; $l; $c; echo b > /proc/sysrq-trigger" < /dev/null > /dev/null 2>&1; back_up; cp "$S/files-k" "$S/files-after"; compare "a copy alone" spoiled
        sh_ "pm enable $P" > /dev/null; say "  ours switched on and started on what is there"; sh_ "am start -n $P/com.vulti.app.MainActivity" > /dev/null; sleep 12; sh_ "am force-stop $P"; keyrows keys-k; k=$(gone keys-0 keys-k); [ -z "$k" ] && say "  the keys are the same rows" || { say "  keys changed by that start:"; printf '%s\n' "was $k" "now $(gone keys-k keys-0)" | sed 's/^/      /'; ran; }
        sh_ "find $R -mindepth 1 -maxdepth 1 -exec rm -rf {} +; cp -a $B/. $R/; restorecon -R $R; sync"; sleep 3; keyrows keys-0; store files-k; say "  copied back once more: $(wc -l < "$S/files-k") files"; done; red=0 ;;   # what a copy loses is the test's own; it is told, not judged
esac
say "resets, $mode: $red different, $bad wrong"; [ $((red + bad)) = 0 ]
