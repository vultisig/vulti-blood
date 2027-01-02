# rest.sh      Sourced by walk.sh for PART=rest: after a use the watch listens more often; its process gone and the watch asleep, the system's alarm ends that.
w 'am start -a android.intent.action.MAIN -c android.intent.category.HOME > /dev/null; sleep 1'; on $WA logcat -c; unlock rest && { notice || wrong "rest: no notice"; tapped rest && opened rest; }; sleep 8
on $WA logcat -d -s Vulti | grep -E 'wake: |link: ' | cut -c7-19,31- | tail -6 | sed 's/^/        /'
w 'svc power stayon false; input keyevent SLEEP'; sleep 5; w "am kill $P; dumpsys deviceidle enable > /dev/null; dumpsys deviceidle force-idle"; say "    process: $(w pidof $P) (empty: gone); sleep: $(w 'dumpsys deviceidle get deep' | tail -1); $(w 'dumpsys power' | grep -m1 mWakefulness=)"
scan() { w 'dumpsys bluetooth_manager' | grep -iE -A12 "org.vulti.app" | grep -iE "scan|mode|LOW_POWER|BALANCED" | head -6 | sed 's/^/        /'; }; scan
w "dumpsys alarm" | grep -A5 com.vulti.watch.REST | grep whenElapsed | sed 's/^/        /'; on $WA logcat -c; t=$(date +%s)
for _ in $(seq 126); do has "$(on $WA logcat -d -s Vulti)" 'wake: at rest' && break; sleep 10; done
has "$(on $WA logcat -d -s Vulti)" 'wake: at rest' && right "at rest again after $(($(date +%s) - t)) s, by the alarm; sleep: $(w 'dumpsys deviceidle get deep' | tail -1); $(w 'dumpsys power' | grep -m1 mWakefulness=)" || { wrong "it never went back to rest in $(($(date +%s) - t)) s"; w "dumpsys alarm" | grep -A8 com.vulti.watch.REST | head -12; }
on $WA logcat -d -s Vulti | tail -5 | sed 's/^/        /'; scan
