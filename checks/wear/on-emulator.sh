#!/bin/sh
# on-emulator.sh PROGRAM [FILE or FOLDER ...]      runs a program of residue.sh on the Android that adb reaches (ANDROID_SERIAL), in a folder of its own that goes again; what it
# says and how it ends are the program's. For test vaults alone. QEMU=checks/wear/on-emulator.sh in residue.sh's environment.
set -eu
adb=${ADB:-adb} prog=$1; shift; d=/data/local/tmp/residue-$(basename "$prog").$$; words=
trap '"$adb" shell "rm -rf $d" > /dev/null 2>&1 < /dev/null' EXIT
"$adb" shell "mkdir -p $d" < /dev/null; "$adb" push "$prog" "$d/prog" > /dev/null 2>&1 < /dev/null; n=0
for a; do n=$((n + 1)); "$adb" push "$a" "$d/$n" > /dev/null 2>&1 < /dev/null; words="$words $d/$n"; done
# adb gives one stream for both where the shell is old: each goes into a file and comes back whole.
r=0; "$adb" shell "cd $d && chmod 755 prog && MANY=${MANY:-} ./prog$words > out 2> err; echo \$? > end" < /dev/null || r=99
"$adb" exec-out "cat $d/out" < /dev/null; "$adb" exec-out "cat $d/err" < /dev/null >&2; [ "$r" = 0 ] || exit "$r"
r=$("$adb" exec-out "cat $d/end" < /dev/null | tr -d '\r\n'); exit "${r:-98}"
