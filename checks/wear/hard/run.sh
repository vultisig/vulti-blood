#!/bin/sh
# run.sh WORK APP PHONE.so WATCH.so PART N [SEED]     Hard.kt: a watch app treated badly. PART: fields link cut slow disk kill saves.
# APP: a checkout of the released app (v26.9). PHONE.so: its own library for this machine. WATCH.so: the one under test (or the released one, to compare).
# Needs JNA (JNA=jna-5.17.0.jar), kotlinc and java; `disk` a folder that is a small file system of its own (DISK=, root: a tmpfs is mounted there).
set -eu
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"; w=$(cd "$1" && pwd); full() { echo "$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"; }
v=$(cd "$2" && pwd); d=$w/$(git -C "$v" rev-parse --short HEAD); mkdir -p "$d"; e=$v/android/vault/src/main/java/com/vulti/engine
[ -f "$d/test.jar" ] || JAVA_OPTS="-Xmx3g" kotlinc -nowarn "$v/bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt" "$e"/*.kt "$v"/android/engine-test/*.kt -cp "$JNA" -include-runtime -d "$d/test.jar" > "$d/kotlinc.log" 2>&1 || { tail -20 "$d/kotlinc.log" >&2; exit 1; }
[ "$d/hard.jar" -nt "$here/Hard.kt" ] || JAVA_OPTS="-Xmx3g" kotlinc -nowarn "$here/Hard.kt" -cp "$d/test.jar:$JNA" -Xfriend-paths="$d/test.jar" -d "$d/hard.jar" > "$d/hard.log" 2>&1 || { grep -A3 error "$d/hard.log" | head -40 >&2; exit 1; }
cp="$d/hard.jar:$d/test.jar:$JNA:$v/i18n"; x=$(mktemp -d "$w/run.XXXX"); : > "$x/watch.log"
if [ "$5" = disk ]; then mkdir "$x/disk"; mount -t tmpfs -o size=256k tmpfs "$x/disk"; trap 'umount "$x/disk"' EXIT; y=$x/disk; else y=$x; fi
WATCH_LOG=$x/watch.log java -Duniffi.component.vulti_ffi.libraryOverride="$(full "$3")" -cp "$cp" HardKt phone "$cp" "$(full "$4")" "$y" "${7:-1}" "$5" "$6"
