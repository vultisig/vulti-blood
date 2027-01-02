#!/bin/sh
# own-link.sh      A pair built with VB_TRIAL=try has a link and an ask of its own, the same on the phone and on the watch, and no other build has (wear/own-link.sh).
# The watch's BluetoothLink.kt is the released app's and not here: a line as it stands there takes its place; Wake.kt is wear/wake.patch's.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); d=$(mktemp -d)
marks() { cat "$@" | grep -oE '6f0b6c0e-3d0a-4f39-9a55-[0-9a-f]{12}' | sort -u | tr '\n' ' '; }
fresh() { mkdir -p "$d/$1"; cp "$root/android/ui_shell/java/com/vulti/blood/Wrist.java" "$d/$1/"; sed -n '/^diff .*\/Wake.kt$/,/^diff .*WatchActivity/s/^+//p' "$root/wear/wake.patch" > "$d/$1/Wake.kt"
    echo '        val SERVICE: UUID = UUID.fromString("6f0b6c0e-3d0a-4f39-9a55-7c1f6a2f9e41")' > "$d/$1/BluetoothLink.kt"; }
fresh a; was=$(marks "$d/a/Wrist.java"); [ "$was" = "$(marks "$d/a/BluetoothLink.kt" "$d/a/Wake.kt")" ] || { echo "own-link: phone and watch have other marks: $was" >&2; exit 1; }
if VB_TRIAL='' sh "$root/wear/own-link.sh" "$d/a/Wrist.java" 2> /dev/null; then echo "own-link: done for a build that is no trial" >&2; exit 1; fi
if VB_TRIAL=screens sh "$root/wear/own-link.sh" "$d/a/Wrist.java" 2> /dev/null; then echo "own-link: done for another trial" >&2; exit 1; fi
cmp "$d/a/Wrist.java" "$root/android/ui_shell/java/com/vulti/blood/Wrist.java"
VB_TRIAL=try sh "$root/wear/own-link.sh" "$d/a/Wrist.java"; VB_TRIAL=try sh "$root/wear/own-link.sh" "$d/a/BluetoothLink.kt" "$d/a/Wake.kt"
now=$(marks "$d/a/Wrist.java"); [ "$now" = "$(marks "$d/a/BluetoothLink.kt" "$d/a/Wake.kt")" ] || { echo "own-link: the two halves would not meet" >&2; exit 1; }
for m in $now; do case " $was " in *" $m "*) echo "own-link: $m is every Vulti's" >&2; exit 1 ;; esac; done; [ "$(echo $now | wc -w)" = 2 ]
# Nothing else is changed, and a half where a mark is missing stops the build.
[ "$(diff "$d/a/Wrist.java" "$root/android/ui_shell/java/com/vulti/blood/Wrist.java" | grep -c '^<')" = 2 ] && [ "$(wc -l < "$d/a/Wrist.java")" = "$(wc -l < "$root/android/ui_shell/java/com/vulti/blood/Wrist.java")" ]
if VB_TRIAL=try sh "$root/wear/own-link.sh" "$d/a/Wrist.java" 2> /dev/null; then echo "own-link: a file without the marks is taken" >&2; exit 1; fi
echo "own-link: the trial pair has a link and an ask of its own, every other build the common ones"
