#!/bin/sh
# engine.sh VULTI WORK LIBRARY.so [PART]     the released app's own engine tests (android/engine-test), on a libvulti_ffi.so for this machine.
# PART: cosign (default) is the co-signer's tests and the watch's: phone and watch both in Kotlin, over a link in memory.
# Needs JNA (JNA=jna-5.17.0.jar), kotlinc and java.
set -eu
v=$(cd "$1" && pwd); mkdir -p "$2"; w=$(cd "$2" && pwd); lib=$(cd "$(dirname "$3")" && pwd)/$(basename "$3"); part=${4:-cosign}
e=$v/android/vault/src/main/java/com/vulti/engine
on=$(ls "$v"/android/vault/src/rust/on/*.kt 2>/dev/null || true)     # 26.9 has it no more
[ -f "$w/test.jar" ] || JAVA_OPTS="-Xmx3g" kotlinc -nowarn "$v/bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt" "$e"/*.kt $on "$v"/android/engine-test/*.kt \
    -cp "$JNA" -include-runtime -d "$w/test.jar" > "$w/kotlinc.log" 2>&1 || { tail -20 "$w/kotlinc.log"; exit 1; }
java -Duniffi.component.vulti_ffi.libraryOverride="$lib" -cp "$w/test.jar:$JNA:$v/i18n" LoopbackTestKt "$part"
