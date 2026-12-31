#!/bin/sh
# The Windows, the Android and the iPhone app, looked at without their tools: push.sh asks. On 2026-12-30 main held for an hour a Windows app that did not
# compile, and for half a day an iPhone app that did not.
#   others.sh <a folder of its own; it is made anew>
# Windows: every function is checked, and the program is compiled up to the linker, to IR, for
# windows-x64: the IR alone compiles only what the program reaches. Android and the iPhone: every function is checked, for this system's target: Android's
# compiler wants its own tools even for IR, and what is for Apple's systems alone (`@target`) is not seen. None is linked or run; their tests are left out,
# for they are this system's. Three to four minutes on 4 cores.
# Wants the three toolkits' commits in BLOOD_SRC (windows/ and ios/ui_shell/workspace.sh and android/ui_shell/toolkit.sh name them): git fetch origin <commit>;
# and for the iPhone the 0.0.25 compiler and std that next.sh builds once.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); mkdir -p "$1"; to=$(cd "$1" && pwd); rm -rf "$to/windows" "$to/android" "$to/iphone"
trap 'rm -rf "$to/windows" "$to/android" "$to/iphone"' EXIT
R=${VB_NEXT:-$HOME/.cache/vulti-blood-0.0.25}
[ -x "$R/app-check-bin/blood" ] && [ -d "$R/app-check-std" ] || { echo "others: no 0.0.25 compiler in $R: next.sh builds it, once" >&2; exit 2; }
made() { "$root/$1/ui_shell/workspace.sh" "$to/$1" > "$to/$1.said" 2>&1 || { cat "$to/$1.said" >&2; echo "others: no workspace for $1" >&2; exit 1; }; rm -rf "$to/$1/app/tests"; }
end=0
red() { grep -v '^warning' "$to/$1.said" | head -40 >&2; echo "others: the $2 app does not compile" >&2; end=1; }
made windows; made android
db=$("$here/db.sh" push-windows "$to/windows")
(cd "$to/windows" && "$here/kept.sh" push-windows-types "$to/windows" blood check app && env ${db:+BLOOD_DB="$db"} "$here/kept.sh" push-windows "$to/windows" blood build app.main --target windows-x64 --emit ir -o "$to/windows/ir") > "$to/windows.said" 2>&1 || red windows Windows
rm -rf "$to/windows"
(cd "$to/android" && "$here/kept.sh" push-android "$to/android" blood check app shell/ui_shell shell/ui_keys) > "$to/android.said" 2>&1 || red android Android
env -u BLOOD_DB PATH="$R/app-check-bin:$PATH" BLOOD_STD_STORE="$R/app-check-std" BLOOD_CACHE_DIR="$R/use/iphone" sh "$root/ios/ui_shell/check/types.sh" "$to/iphone" > "$to/iphone.said" 2>&1 || red iphone iPhone
grep -h '^kept:' "$to/windows.said" "$to/android.said" "$to/iphone.said" 2> /dev/null || :
[ $end = 1 ] || echo "others: Windows: app type-checked without its tests, and compiled to IR (windows-x64, what the program reaches); Android: app, shell/ui_shell, shell/ui_keys type-checked; the iPhone: app type-checked. NOT checked: Windows' and the iPhone's shell/ui_shell, where a function nothing calls passes (refused as they stand: 2 and 8 definitions, reports/speed-of-work). None linked or run"
exit $end
