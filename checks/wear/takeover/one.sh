# one.sh      Sourced by walk.sh for PART=one: one notice for one press on the phone, both halves ours and the watch's app closed; then each half with the one before it.
ms() { echo $((($(date +%s%N) - $1) / 1000000)); }
up() { has "$(w 'dumpsys notification --noredact')" 'asking to unlock'; }
gone() { for _ in $(seq "$1"); do up || return 0; sleep 0.25; done; return 1; }
times() { on $WA logcat -d -s Vulti | grep -E 'wake: |link: ' | cut -c7-19,31- | sed 's/Vulti *: /  /; s/^/        /' | tail -"${1:-14}"; }
asking() { # NAME: the phone opened anew, Unlock, the name, up to Android's own question; nothing shows on the watch meanwhile
    h "am force-stop $P"; open_ $PH; w 'am start -a android.intent.action.MAIN -c android.intent.category.HOME > /dev/null; sleep 1'; on $WA logcat -c; say "  $1: the watch's clock $(w date +%T.%3N)"
    phone open 'see Unlock 60' 'tap Unlock' 'see Vault name 30' "field Vault name = $V" 'tap Unlock' > "$S/o-$1" 2>&1 || { wrong "$1: the phone's first pages"; tail -25 "$S/o-$1"; return 1; }
    for _ in $(seq 120); do has "$(front)" Biometric && break; sleep 0.25; done; up && wrong "$1: a notice before the check" || right "$1: no notice before the check"; }
checked() { pin 90 || return 1; t=$(date +%s%N); notice || { wrong "$1: no notice"; times; return 1; }; right "$1: the notice $(ms $t) ms after the PIN"; }
press() { t=$(date +%s%N); tapped "$1" || { wrong "$1: not pressed"; times; return 1; }; opened "$1"; say "    $1: $(ms $t) ms from looking for the notice to open"; times 12; }
asked() { on $WA logcat -d -s Vulti | grep -c "wake: asked$"; }
for n in 1 2 3; do asking "one-$n" && checked "one-$n" && press "one-$n"; [ "$(asked)" = 1 ] && right "one-$n: shown once" || wrong "one-$n: shown $(asked) times"; done
say "the PIN after a minute"; asking late-pin && sleep 60 && checked late-pin && press late-pin
say "pressed after a minute"; asking late-press && checked late-press && { sleep 60; up && right "late-press: the notice still stands" || wrong "late-press: the notice went"; press late-press; say "    shown $(asked) times, asked anew $(on $WA logcat -d -s Vulti | grep -c 'asked anew') times"; }
say "cancelled on the phone"; asking cancelled && checked cancelled && { phone list > "$S/c" 2>&1; sed 's/^/        /' "$S/c" | head -20; t=$(date +%s%N); phone 'tap Cancel' > "$S/c" 2>&1 || { wrong "cancelled: no Cancel"; tail -12 "$S/c"; }
    gone 40 && right "cancelled: the notice is gone, $(ms $t) ms with the press itself" || wrong "cancelled: the notice stays"; times; }
say "swiped away"; asking swiped && checked swiped && { for i in 1 2 3 4; do at=$(seen); [ -n "$at" ] && w "input swipe ${at% *} ${at#* } 440 ${at#* } 120; sleep 1"; up || break; done; up && say "    it could not be wiped here" || { sleep 4; phone 'see Declined on your watch* 15' > "$S/w" 2>&1 && right "swiped: the phone says so" || { wrong "swiped: the phone does not say so"; tail -14 "$S/w"; }
    sleep 30; up && wrong "swiped: it comes again" || right "swiped: none again in half a minute"; }; times; }
if [ -f "$F/watch-prev.apk" ]; then
    say "the watch before, and this phone"; put $WA watch-prev -d && { watch open 'wait 3' > /dev/null; asking old-watch; checked old-watch && { press old-watch; sleep 6; }; say "    shown $(asked) times"; }
    say "this watch, and the phone before"; put $WA watch-ours; put $PH phone-prev -d && { watch open 'wait 3' > /dev/null; asking old-phone; checked old-phone && press old-phone; say "    shown $(asked) times"; }
fi
say "after a use the watch listens more often, and ten minutes later not, its process gone"; put $WA watch-ours; put $PH phone-ours; asking rest && checked rest && press rest; sleep 8; w "am kill $P"; sleep 2; say "    its process: $(w pidof $P) (empty: gone); sleep: $(w 'dumpsys deviceidle get deep; dumpsys deviceidle get light' | tr '\n' ' ')"
w "dumpsys alarm" | grep -A6 com.vulti.watch.REST | head -9 | sed 's/^/        /'; on $WA logcat -c; t=$(date +%s%N); for _ in $(seq 90); do has "$(on $WA logcat -d -s Vulti)" 'wake: at rest' && break; sleep 10; done
has "$(on $WA logcat -d -s Vulti)" 'wake: at rest' && right "at rest again after $(($(ms $t) / 1000)) s, by the alarm" || { wrong "it never went back to rest"; w "dumpsys alarm" | grep -A8 com.vulti.watch.REST | head -12; w 'dumpsys deviceidle get deep; dumpsys deviceidle get light'; }
