#!/bin/sh
# ON A MAC, headless: the watch app's screens in every language, from two builds that differ only in their word lists.
#
#   watch/shots-words-local.sh <simulator udid> <out folder> <whole .app> <cut .app> [states...]
#
# For each language (en and the ten of i18n/words) and each state: <out>/whole/<language>-<state>.png and
# <out>/cut/<language>-<state>.png. Both apps are org.vulti.blood.watch, so one is installed over the other, language by
# language, to keep the two pictures of a pair near in time (the clock still moves: watch/same-screens-local.py leaves it out).
# A state is the value of VULTI_SHOT that the demo build reads (the shot script's own, scripts/shots/watch.sh, with more
# states); the state `launch` sets nothing: an app without the demo patch, as it starts.
# A picture is taken when two shots a second apart are the same file, so a slow start on a busy Mac is waited for.
# The simulator is booted if it is not; it is not shut down here. Simulator.app is never opened.
set -u
U=$1; out=$2; whole=$3; cut=$4; shift 4
[ $# -gt 0 ] || set -- add ask ready unlocked code open other passcode done failed-denied failed-save failed-again far epoch locked stop
id=org.vulti.blood.watch
for a in "$whole" "$cut"; do
    [ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$a/Info.plist")" = $id ] || { echo "shots: $a is not $id" >&2; exit 2; }
done
xcrun simctl boot "$U" 2>/dev/null; xcrun simctl bootstatus "$U" -b >/dev/null || exit 2
mkdir -p "$out/whole" "$out/cut"
n=0; bad=0
for lang in en de es fr it ja ko nl pl pt-BR zh-Hans; do
    for v in whole cut; do
        [ $v = whole ] && app=$whole || app=$cut
        xcrun simctl install "$U" "$app" || { echo "shots: install failed" >&2; exit 2; }
        for st in "$@"; do
            f="$out/$v/$lang-$st.png"; rm -f "$f"
            if [ "$st" = launch ]; then xcrun simctl launch --terminate-running-process "$U" $id -AppleLanguages "($lang)" >/dev/null
            else SIMCTL_CHILD_VULTI_SHOT=$st xcrun simctl launch --terminate-running-process "$U" $id -AppleLanguages "($lang)" >/dev/null; fi
            sleep 3
            xcrun simctl io "$U" screenshot "$f" >/dev/null 2>&1
            i=0; ok=0
            while [ $i -lt 10 ]; do
                sleep 1; xcrun simctl io "$U" screenshot "$f.next" >/dev/null 2>&1
                if cmp -s "$f" "$f.next"; then ok=1; rm -f "$f.next"; break; fi
                mv "$f.next" "$f"; i=$((i + 1))
            done
            [ $ok = 1 ] || { echo "shots: $v $lang $st never stood still"; bad=$((bad + 1)); }
            xcrun simctl spawn "$U" launchctl list 2>/dev/null | grep -q "UIKitApplication:$id" || { echo "shots: $v $lang $st: the app is not running"; bad=$((bad + 1)); }
            n=$((n + 1))
        done
    done
    echo "shots: $lang done ($n pictures so far)"
done
xcrun simctl terminate "$U" $id 2>/dev/null
echo "shots: $n pictures, $bad not as wanted"
[ $bad = 0 ]
