#!/bin/sh
# The app's program for bundle.sh --exe, as small as its link can make it: blood/ui_app/workspace.sh, then a release build. It is the one that ships: the tests'
# driver (walks, a window over a test folder) is not in it.
#   BLOOD_SRC=<the toolkit> BLOOD_STD_STORE=<std of the pinned compiler> mac/ui-shell/app.sh [--driver] <new folder> [flag of `blood build` ...]
# makes <folder>/ws and <folder>/vulti-ui. VB_MAP=<file> writes the linker's map there too.
# --driver: <folder>/vulti-ui-driver too, the program for walk.sh and all the other tests, linked a second time from the same objects, which stay in
# <folder>/objects with the maps beside them; same.py then has to find every function of the first the same in the second.
# The compiler's own back end stays the usual one.
set -eu
here=$(cd "$(dirname "$0")" && pwd); driver=
if [ "${1:-}" = --driver ]; then driver=1; shift; fi
to=${1:?a folder}; shift
mkdir -p "$to"; to=$(cd "$to" && pwd)
"$here/../../blood/ui_app/workspace.sh" "$to/ws"
rm -f "$to/vulti-ui" "$to/vulti-ui-driver"
/usr/bin/clang -Oz -target arm64-apple-macos15.0 -c "$here/keys/no_driver.c" -o "$to/ws/no_driver.o"
/usr/bin/clang -Oz -target arm64-apple-macos15.0 -fobjc-arc -c "$here/keys/Awake.m" -o "$to/ws/awake.o"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_RELEASE_CC=libllvm BLOOD_CC="$here/link/clang" BLOOD_DIRECT_LD=0 VB_SHIP="$to/ws/no_driver.o" VB_BOTH="$to/ws/awake.o"
if [ -n "$driver" ]; then rm -rf "$to/objects"; export VB_DRIVER="$to/vulti-ui-driver" VB_MAP="$to/map" VB_OBJECTS="$to/objects"; else unset VB_DRIVER VB_OBJECTS; fi
export VB_MAP="${VB_MAP:-$to/map}"
cd "$to/ws" && blood check app && blood build app.main --release ${VB_PACKAGED:+--strip-blame} "$@" -o "$to/vulti-ui"
[ -z "$driver" ] || [ -f "$to/vulti-ui-driver" ] || { echo "app: the program with the driver was not linked" >&2; exit 1; }
# What the linker took in, and whose work it is: held to the notices.
python3 "$here/../../checks/notices/parts.py" linked mac "$VB_MAP" "$to/vulti-ui"
for f in "$to/vulti-ui" ${driver:+"$to/vulti-ui-driver"}; do echo "$f: $(wc -c < "$f") bytes"; done
[ -z "$driver" ] || python3 "$here/same-test.py"
[ -z "$driver" ] || python3 "$here/same.py" "$to" "$to/driver.tsv"
