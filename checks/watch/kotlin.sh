#!/bin/sh
# kotlin.sh WORK ENGINE.jar JNA.jar LIBRARY.so      the phone's engine in Blood with the released Android watch's engine, on Linux: added, left out by a change of the
# keys, set up again under its own number with nothing asked. WORK: the OUT of phone.sh, built (WristRust). ENGINE.jar: 26.9's android/vault engine with its tests
# (android/engine-test), by kotlinc. LIBRARY.so: 26.9's libvulti_ffi for this machine. Needs kotlinc and java.
set -eu
here=$(cd "$(dirname "$0")" && pwd); b=$(cd "$1" && pwd); jars=$2:$3; std=$(dirname "$(dirname "$(readlink -f "$(command -v kotlinc)")")")/lib/kotlin-stdlib.jar
[ -f "$std" ] || { echo "kotlin.sh: no $std" >&2; exit 2; }
kotlinc -nowarn "$here/phone/KotlinWatch.kt" -cp "$jars" -d "$b/kotlin-watch.jar"
LD_LIBRARY_PATH="$b/lib/so" timeout 300 "$b/.build/release/WristRust" --other java "-Duniffi.component.vulti_ffi.libraryOverride=$4" -cp "$b/kotlin-watch.jar:$jars:$std" KotlinWatchKt
