#!/bin/sh
# run.sh WORK PHONE-APP PHONE.so WATCH-APP FIRST.so SECOND.so     Moves.kt: a watch that already helps a vault gets a second watch app beside it, and
# lets the first go. PHONE-APP, WATCH-APP: checkouts of the released app (the engine and its harness come from there), each with its libvulti_ffi.so
# for this machine. SECOND.so may be the watch's trimmed library (wear/lib.sh ... host wear/calls.txt).
# Needs JNA (JNA=jna-5.17.0.jar), kotlinc and java. The jars are kept in WORK, by the app's commit.
set -eu
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"; w=$(cd "$1" && pwd); full() { echo "$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"; }
made() {    # APP: its engine, its harness and Moves.kt; prints the classpath
    v=$(cd "$1" && pwd); d=$w/$(git -C "$v" rev-parse --short HEAD); mkdir -p "$d"; e=$v/android/vault/src/main/java/com/vulti/engine
    on=$(ls "$v"/android/vault/src/rust/on/*.kt 2>/dev/null || true)
    [ -f "$d/test.jar" ] || JAVA_OPTS="-Xmx3g" kotlinc -nowarn "$v/bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt" "$e"/*.kt $on "$v"/android/engine-test/*.kt \
        -cp "$JNA" -include-runtime -d "$d/test.jar" > "$d/kotlinc.log" 2>&1 || { tail -20 "$d/kotlinc.log" >&2; exit 1; }
    [ "$d/moves.jar" -nt "$here/Moves.kt" ] || JAVA_OPTS="-Xmx3g" kotlinc -nowarn "$here/Moves.kt" -cp "$d/test.jar:$JNA" -Xfriend-paths="$d/test.jar" -d "$d/moves.jar" > "$d/moves.log" 2>&1 || { tail -20 "$d/moves.log" >&2; exit 1; }
    echo "$d/moves.jar:$d/test.jar:$JNA:$v/i18n"
}
p=$(made "$2"); a=$(made "$4"); : > "$w/watch.log"
WATCH_LOG=$w/watch.log java -Duniffi.component.vulti_ffi.libraryOverride="$(full "$3")" -cp "$p" MovesKt phone "$a" "$(full "$5")" "$(full "$6")"
