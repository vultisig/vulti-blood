# one.sh      Sourced by walk.sh for PART=one: one notice for one press on the phone, both halves ours and the watch's app closed; then each half with the one before it.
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
asked() { on $WA logcat -d -s Vulti | grep -c "wake: asked$"; }
say "the phone locked"; asking locked && checked locked && { h 'input keyevent SLEEP'; t=$(date +%s%N); gone 60 && right "locked: the notice is gone, $(ms $t) ms after the phone's key" || wrong "locked: the notice stays"; times; h 'input keyevent WAKEUP'; }
say "the phone's app left, by Home"; asking left && checked left && { h 'input keyevent HOME'; t=$(date +%s%N); gone 60 && right "left: the notice is gone, $(ms $t) ms after Home" || wrong "left: the notice stays"; times; }
asking yes-1 && checked yes-1 && press yes-1
say "cancelled on the phone"; asking cancelled && checked cancelled && { phone list > "$S/c" 2>&1; sed 's/^/        /' "$S/c" | head -20; t=$(date +%s%N); phone 'tap Cancel' > "$S/c" 2>&1 || { wrong "cancelled: no Cancel"; tail -12 "$S/c"; }
    gone 40 && right "cancelled: the notice is gone, $(ms $t) ms with the press itself" || wrong "cancelled: the notice stays"; times; }
say "the phone locked"; asking locked2 && checked locked2 && { h 'input keyevent SLEEP'; t=$(date +%s%N); gone 60 && right "locked2: the notice is gone, $(ms $t) ms after the phone's key" || wrong "locked2: the notice stays"; times; h 'input keyevent WAKEUP'; }
asking yes-2 && checked yes-2 && press yes-2
say "left, and back within a second"; asking back && { pin 90; notice; h 'input keyevent HOME; sleep 0.4; am start -n org.vulti.app/com.vulti.app.MainActivity > /dev/null'; sleep 3; h "input keyevent BACK"; sleep 2; on $WA logcat -c; phone list 2>&1 | head -8 | sed 's/^/        /'; phone 'tap Unlock' 'see Vault name 30' "field Vault name = $V" 'tap Unlock' > "$S/b" 2>&1 || tail -12 "$S/b"; checked back && press back; }
