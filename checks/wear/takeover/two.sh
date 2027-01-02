# two.sh      Sourced by walk.sh for PART=two: ten unlocks one after the other with the watch's app closed; the way back to rest with the watch asleep; three notices nobody presses, and the silence after them.
ms() { echo $((($(date +%s%N) - $1) / 1000000)); }
up() { has "$(w 'dumpsys notification --noredact')" 'asking to unlock'; }
times() { on $WA logcat -d -s Vulti | grep -E 'wake: |link: ' | cut -c7-19,31- | sed 's/^/        /' | tail -"${1:-14}"; }
ask() { h "am force-stop $P"; open_ $PH; w 'am start -a android.intent.action.MAIN -c android.intent.category.HOME > /dev/null; sleep 1'; on $WA logcat -c; phone open 'see Unlock 60' 'tap Unlock' 'see Vault name 30' "field Vault name = $V" 'tap Unlock' > "$S/o-$1" 2>&1 || { wrong "$1: the phone's first pages"; tail -20 "$S/o-$1"; return 1; }; pin 90; }
ten=0; for n in $(seq 10); do ask "ten-$n" && { t=$(date +%s%N); notice || { wrong "ten-$n: no notice"; times; continue; }; tapped "ten-$n" > "$S/t" || { cat "$S/t"; wrong "ten-$n: not pressed"; times; continue; }; opened "ten-$n" && ten=$((ten + 1)); sleep 6; }; done; say "$ten of 10 in a row"
say "after a use, asleep and its process gone"; w 'svc power stayon false; input keyevent SLEEP'; sleep 5; w "am kill $P; dumpsys deviceidle enable > /dev/null; dumpsys deviceidle force-idle"; say "    process: $(w pidof $P) (empty: gone); sleep: $(w 'dumpsys deviceidle get deep' | tail -1); $(w 'dumpsys power' | grep -m1 mWakefulness=)"
w "dumpsys alarm" | grep -A6 com.vulti.watch.REST | head -8 | sed 's/^/        /'; on $WA logcat -c; t=$(date +%s%N); for _ in $(seq 90); do has "$(on $WA logcat -d -s Vulti)" 'wake: at rest' && break; sleep 10; done
has "$(on $WA logcat -d -s Vulti)" 'wake: at rest' && right "at rest again after $(($(ms $t) / 1000)) s; sleep: $(w 'dumpsys deviceidle get deep' | tail -1)" || { wrong "it never went back to rest"; w "dumpsys alarm" | grep -A8 com.vulti.watch.REST | head -12; w 'dumpsys deviceidle get deep'; }
w 'dumpsys deviceidle unforce > /dev/null; dumpsys deviceidle disable > /dev/null; svc power stayon true; input keyevent WAKEUP'; open_ $WA
say "three that nobody presses"; for n in 1 2 3; do ask "none-$n" && { notice && right "none-$n: shown" || { wrong "none-$n: no notice"; times; }; h "am force-stop $P"; sleep 5; }; done
ask hush && { notice && wrong "hush: a fourth notice" || right "hush: no fourth notice"; times; phone list 2>&1 | head -14 | sed 's/^/        /'; }
say "opened by hand it shows again"; watch open 'wait 3' > /dev/null; ask after && { notice && right "after: shown" || { wrong "after: no notice"; times; }; }
