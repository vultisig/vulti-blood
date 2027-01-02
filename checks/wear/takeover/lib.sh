# Sourced by walk.sh: a watch ($WA) and a phone ($PH), two emulators that are up. F: the folder with the packages. What is wrong is said and counted in `bad`.
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd); root=$(cd "$here/../../.." && pwd); F=$(cd "${1:?the folder with the packages}" && pwd); S=$F/seen; mkdir -p "$S"; : "${ADB:?}"
WA=${WATCH:-emulator-5554} PH=${PHONE:-emulator-5556} P=org.vulti.app R=/data/data/org.vulti.app bad=0 good=0
has() { case $1 in *"$2"*) return 0 ;; esac; return 1; }      # not `| grep -q`: with pipefail the one before it then counts as failed
say() { echo "$(date -u +%T) $*"; }; wrong() { say "WRONG: $*"; bad=$((bad + 1)); shot wrong-$bad; }; right() { say "ok: $*"; good=$((good + 1)); }
on() { d=$1; shift; timeout "${T:-120}" "$ADB" -s "$d" "$@" < /dev/null; }; w() { on $WA shell "$@" | tr -d '\r'; }; h() { on $PH shell "$@" | tr -d '\r'; }
shot() { on $WA exec-out screencap -p > "$S/$1-watch.png"; on $PH exec-out screencap -p > "$S/$1-phone.png"; }
walk() { d=$1; a=$2; shift 2; printf '%s\n' "$@" | ADB=$ADB python3 "$root/android/ui_shell/emulator/walk.py" --online -p $P --activity "$a" --shots "$S" -d "$d" -v -; }
phone() { walk $PH com.vulti.app.MainActivity "$@"; }; watch() { walk $WA com.vulti.watch.WatchActivity "$@"; }
open_() { for _ in 1 2 3 4 5 6; do # past the lock screen of $1
    l=$(on $1 shell 'dumpsys trust'); has "$l" 'deviceLocked=1' || return 0
    on $1 shell 'input keyevent WAKEUP; sleep 1; wm dismiss-keyguard; sleep 2; input text 1234; input keyevent 66; sleep 3' > /dev/null; done; wrong "$1 stays locked"; return 1; }
ready() { # one of them: root, no network, a PIN, Bluetooth, no animations
    on $1 root > /dev/null; sleep 3; on $1 wait-for-device; [ "$(on $1 shell id -u | tr -d '\r')" = 0 ] || { echo "no root shell on $1"; exit 1; }
    on $1 shell 'svc wifi disable; svc data disable; svc power stayon true; settings put system screen_off_timeout 2147483000; for a in window_animation_scale transition_animation_scale animator_duration_scale; do settings put global $a 0; done; locksettings set-pin 1234; cmd bluetooth_manager enable' > /dev/null 2>&1
    for _ in $(seq 30); do has "$(on $1 shell dumpsys connectivity)" 'Active default network: none' && break; on $1 shell 'svc wifi disable; svc data disable' > /dev/null 2>&1; sleep 2; done; has "$(on $1 shell dumpsys connectivity)" 'Active default network: none' || { echo "$1 has a network"; exit 1; }
    open_ $1; }
front() { h 'dumpsys window' | grep mCurrentFocus | tail -1; }
pin() { # Android's own question on the phone, and its PIN
    for _ in $(seq "${1:-60}"); do has "$(front)" Biometric && break; sleep 0.5; done; has "$(front)" Biometric || { wrong "Android did not ask for the PIN"; return 1; }
    for _ in 1 2 3; do sleep 1; h 'input text 1234; input keyevent 66'; for _ in 1 2 3 4 5 6; do sleep 0.5; has "$(front)" Biometric || return 0; done; done; wrong "the PIN's question stays"; return 1; }
bond() { a=$(w settings get secure bluetooth_address) b=$(h settings get secure bluetooth_address); say "watch and phone: $([ -n "$a" ] && [ "$a" != "$b" ] && echo 'two addresses' || echo 'ONE ADDRESS')"
    for d in $WA $PH; do on $d push "$F/bond.jar" /data/local/tmp/bond.jar > /dev/null; on $d shell chmod 644 /data/local/tmp/bond.jar; done
    (T=200 w "su 1000 app_process -cp /data/local/tmp/bond.jar /system/bin Bond $b 180" > "$S/bond-watch" 2>&1 &) ; sleep 5; T=200 h "su 1000 app_process -cp /data/local/tmp/bond.jar /system/bin Bond $a 180 first" > "$S/bond-phone" 2>&1
    sleep 2; sed -E 's/([0-9A-F]{2}:){5}[0-9A-F]{2}/(an address)/g; s/^/    /' "$S/bond-watch" "$S/bond-phone" | head -40; grep -q '^bonded' "$S/bond-phone" && right "paired with each other" || { wrong "they were not paired"; return 1; }; }
put() { T=300 on $1 install -r ${3:-} "$F/$2.apk" > "$S/put" 2>&1; grep -q Success "$S/put" && right "$2 is installed on $([ $1 = $WA ] && echo the watch || echo the phone)" || { wrong "$2 does not install: $(tail -1 "$S/put")"; return 1; }; }
share() { w "cd $R/no_backup/cosigner 2> /dev/null && ls | sort | xargs sha256sum" > "$S/$1"; }
kept() { w "cd $R/no_backup 2> /dev/null && find . -type f | sort" | sed -E 's/[0-9a-f]{24,}/(a name)/' ; }
crashes() { for d in $WA $PH; do on $d logcat -d -b crash | grep -A12 "Process: $P" | head -40; done; }
