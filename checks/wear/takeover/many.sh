# many.sh     Sourced by walk.sh for PART=many: the phone is left right after the notice, by the lock and by others with something else right behind it, fifteen times; each takes the notice away.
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
away() { case $1 in
    lock) h 'input keyevent SLEEP';;
    lock-wake) h 'input keyevent SLEEP; sleep 0.3; input keyevent WAKEUP';;
    home-lock) h 'input keyevent HOME; input keyevent SLEEP';;
    switch) h 'am start -a android.settings.SETTINGS > /dev/null';;
    switch-lock) h 'am start -a android.settings.SETTINGS > /dev/null; input keyevent SLEEP';; esac; }
good=0; all=0; for r in 1 2 3; do watch open 'wait 2' > /dev/null; for k in lock lock-wake home-lock switch switch-lock; do all=$((all + 1)); asking "$k-$r" && checked "$k-$r" || continue
    t=$(date +%s%N); away $k; gone 60 && { good=$((good + 1)); right "$k-$r: the notice is gone, $(ms $t) ms with the press itself"; } || wrong "$k-$r: the notice stays"; times 5; h 'input keyevent WAKEUP'; done; done; say "$good of $all gone"
