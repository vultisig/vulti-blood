#!/bin/sh
# ON A MAC, simulators alone: does the watch go on helping with nothing added again? Each step puts the pair into the state, then somebody unlocks once and says y or n.
#   stays-sim.sh PHONE-UDID WATCH-UDID APP-ID OLD-PHONE.app NEW-PHONE.app     (simulator builds, each with its watch app inside; made-up vault, the watch added in OLD)
# It installs over what is there and removes nothing. The last line counts.
set -eu
[ $# = 5 ] || { sed -n 2,5p "$0"; exit 2; }
p=$1 w=$2 id=$3 old=$4 new=$5; good=0 bad=0
case "$id" in org.vulti.app|org.vulti.app.*) echo "not under the released app's id" >&2; exit 1 ;; esac
for a in "$old" "$new"; do [ -d "$a" ] || { echo "no $a" >&2; exit 1; }; ls -d "$a"/Watch/*.app > /dev/null; done
up() { xcrun simctl bootstatus "$1" -b > /dev/null; }
look() { # what
    xcrun simctl launch "$w" "$id.watch" > /dev/null; xcrun simctl launch "$p" "$id" > /dev/null
    printf '%s: unlock on the iPhone. Did the WATCH open it, with nothing added again? [y/n] ' "$1"; read -r a
    if [ "$a" = y ]; then good=$((good + 1)); else bad=$((bad + 1)); fi
}
over() { xcrun simctl install "$p" "$1"; xcrun simctl install "$w" "$(ls -d "$1"/Watch/*.app)"; }
up "$p"; up "$w"
look "before"
xcrun simctl install "$p" "$new"; look "the iPhone's app updated"
over "$new"; look "both updated"
xcrun simctl shutdown "$p"; xcrun simctl boot "$p"; up "$p"; look "the iPhone restarted"
xcrun simctl shutdown "$w"; xcrun simctl boot "$w"; up "$w"; look "the watch restarted"
over "$old"; look "back to the older one"
over "$new"; look "and the newer one again"
echo "stays: $good yes, $bad no"; [ "$bad" = 0 ]
