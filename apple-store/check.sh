#!/bin/sh
# check.sh [VULTI]      the privacy manifest against the calls in this repository; with VULTI, the usage strings against the released app's.
# One manifest for the iPhone app and its extensions (ios/), one for the Mac's (mac/). A required-reason category whose API
# is named in that platform's sources must be in its manifest; one that is declared must still be called (the three always are, through Blood's std and
# toolkit, which are not in this repository: those are counted as called). Reads only. It does not see a built app.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/.." && pwd); cd "$root"; bad=0
called() { grep -rIlE --include='*.m' --include='*.h' --include='*.swift' --include='*.blood' --include='*.c' -- "$1" $where 2>/dev/null | grep -v '_tests\.blood$' | head -1; }
row() { # category, pattern, called by std or the toolkit too (yes/no)
    f=$(called "$2" || true); declared=no; grep -q "NSPrivacyAccessedAPICategory$1<" "$m" && declared=yes
    if [ -n "$f" ] || [ "$3" = yes ]; then is=yes; else is=no; fi
    echo "apple-store: $os $1 called=$is${f:+ ($f)} declared=$declared"
    [ "$is" = "$declared" ] || { echo "apple-store: $os $1: called=$is but declared=$declared" >&2; bad=$((bad + 1)); }
}
# The iPhone app compiles ios/ and TestGroup.h. blood/ui_shell/settings.blood (CFPreferences) is not counted for it: its
# `@target(os: "macos")` is true on iOS as well and proves nothing, but the iPhone library built from
# vulti-wip/watch-phone-ios has no CFPreferences and no NSUserDefaults symbol (the shell session's search, not rerun here).
# A source search cannot see what a build drops: on a Mac, `nm` on the built app is the answer.
for os in ios mac; do
    m=$here/$os/PrivacyInfo.xcprivacy
    python3 -c 'import plistlib,sys; plistlib.load(open(sys.argv[1],"rb"))' "$m" || { echo "apple-store: $os: the manifest is not a property list" >&2; exit 1; }
    if [ $os = ios ]; then where="ios mac/ui-shell/keys/TestGroup.h"; else where="mac/ui-shell mac/ext blood/ui_shell blood/ui_app blood/apple_glass"; fi
    row UserDefaults 'NSUserDefaults|UserDefaults\.|CFPreferences' no
    row FileTimestamp 'attributesOfItemAtPath|NSFileModificationDate|ContentModificationDate|\.modified|"f?stat"|"lstat"' yes
    row SystemBootTime 'mach_absolute_time|systemUptime|clock_gettime' yes
    row DiskSpace 'statfs|statvfs|VolumeAvailableCapacity|NSFileSystemFreeSize' no
    row ActiveKeyboards 'activeInputModes' no
    for k in NSPrivacyTracking NSPrivacyTrackingDomains NSPrivacyCollectedDataTypes; do grep -q "<key>$k</key>" "$m" || { echo "apple-store: $os: no $k" >&2; bad=$((bad + 1)); }; done
done
[ -z "${1:-}" ] || python3 "$here/make.py" "$1" --check || bad=$((bad + 1))
echo "apple-store: faults=$bad"; [ "$bad" -eq 0 ]
