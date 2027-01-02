# pieces.sh   Sourced by walk.sh for PART=pieces: after an unlock by the notice the codes' pieces reach the watch before its app goes to the back, six times.
ms() { echo $((($(date +%s%N) - $1) / 1000000)); }
up() { has "$(w 'dumpsys notification --noredact')" 'asking to unlock'; }
gone() { for _ in $(seq "$1"); do up || return 0; sleep 0.25; done; return 1; }
times() { on $WA logcat -d -s Vulti | grep -E 'wake: |link: ' | cut -c7-19,31- | sed 's/Vulti *: /  /; s/^/        /' | tail -"${1:-14}"; }
asking() { # NAME: the phone opened anew, Unlock, the name, up to Android's own question; nothing shows on the watch meanwhile
    h "am force-stop $P"; open_ $PH; w 'am start -a android.intent.action.MAIN -c android.intent.category.HOME > /dev/null; sleep 1'; on $WA logcat -c; say "  $1: the watch's clock $(w date +%T.%3N)"
    phone open 'see Unlock 60' 'tap Unlock' 'see Vault name 30' "field Vault name = $V" 'tap Unlock' > "$S/o-$1" 2>&1 || { wrong "$1: the phone's first pages"; tail -25 "$S/o-$1"; return 1; }
    for _ in $(seq 120); do has "$(front)" Biometric && break; sleep 0.25; done; up && wrong "$1: a notice before the check" || right "$1: no notice before the check"; }
checked() { pin 90 || return 1; t=$(date +%s%N); notice || { wrong "$1: no notice"; times; phone list 2>&1 | head -12; return 1; }; right "$1: the notice $(ms $t) ms after the PIN"; }
press() { t=$(date +%s%N); tapped "$1" || { wrong "$1: not pressed"; times; return 1; }; opened "$1"; say "    $1: $(ms $t) ms from looking for the notice to open"; times 12; }
good6=0; for n in 1 2 3 4 5 6; do asking "p-$n" && checked "p-$n" || continue
    # On the watch itself: when its app comes to the front, when what it keeps is written anew, and when the app goes.
    (T=60 w 'cd /data/data/org.vulti.app/no_backup/cosigner; now() { date +%s%3N; }; was=$(stat -c %y *); f=0; s=0; e=$(($(now) + 45000)); while [ $(now) -lt $e ]; do r=$(dumpsys activity activities | grep -m1 ResumedActivity); t=$(now); case $r in *com.vulti.watch*) [ $f = 0 ] && f=$t;; *) [ $f != 0 ] && { echo "left after $((t - f)) ms"; break; };; esac; [ $s = 0 ] && [ "$(stat -c %y *)" != "$was" ] && { s=$(now); echo "kept $((s - f)) ms after the front"; }; done' > "$S/pieces") &
    press "p-$n"; wait; sed 's/^/        /' "$S/pieces"; has "$(cat "$S/pieces")" kept && { good6=$((good6 + 1)); right "p-$n: the pieces are on the watch"; } || wrong "p-$n: no pieces"; done; say "$good6 of 6 with their pieces"
