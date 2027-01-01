#!/bin/sh
# run.sh WORK APP LIBRARY.so     Kept.kt with the released engine and with wear/kept.patch over it: what one writes the other reads, and both write the same
# bytes; then the released app's own co-signer tests with the patch. APP: a checkout of v26.9. LIBRARY.so: a libvulti_ffi.so for this machine.
# Needs JNA (JNA=jna-5.17.0.jar), kotlinc and java.
set -eu
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"; w=$(cd "$1" && pwd); v=$(cd "$2" && pwd); lib=$(cd "$(dirname "$3")" && pwd)/$(basename "$3")
rm -rf "$w/app"; git clone -q --no-hardlinks "$v" "$w/app"; git -C "$w/app" checkout -q "$(git -C "$v" rev-parse HEAD)"; git -C "$w/app" apply "$here/../../../wear/kept.patch"
made() { e=$2/android/vault/src/main/java/com/vulti/engine; JAVA_OPTS="-Xmx3g" kotlinc -nowarn "$2/bindings/kotlin/uniffi/vulti_ffi/vulti_ffi.kt" "$e"/*.kt "$2"/android/engine-test/*.kt "$here/Kept.kt" -cp "$JNA" -include-runtime -d "$w/$1.jar" > "$w/$1.log" 2>&1 || { grep -A3 "error" "$w/$1.log" | head -30 >&2; exit 1; }; }
[ -f "$w/was.jar" ] || made was "$v"; made now "$w/app"
run() { j=$1; shift; java -Duniffi.component.vulti_ffi.libraryOverride="$lib" -cp "$w/$j.jar:$JNA:$v/i18n" "$@" 2> "$w/err" || { cat "$w/err" >&2; exit 1; }; }
bad=0; n=0
for pieces in 0 1 2 7 40; do for by in was now; do f=$w/$by-$pieces; run $by KeptKt make "$f" $pieces
    a=$(run was KeptKt again "$f" "$f.was"); b=$(run now KeptKt again "$f" "$f.now"); n=$((n + 1))
    [ "$a" = "$b" ] && cmp -s "$f" "$f.was" && cmp -s "$f" "$f.now" || { echo "NOT THE SAME: $f: $a / $b"; bad=$((bad + 1)); }; done; done
run was KeptKt broken "$w/was-7" 4000 > "$w/broken.was"; run now KeptKt broken "$w/was-7" 4000 > "$w/broken.now"
echo "$n states, $bad not the same; damaged: $(grep -c read "$w/broken.was") read before, $(grep -c read "$w/broken.now") now, $(diff "$w/broken.was" "$w/broken.now" | grep -c '^>' || true) otherwise"
run now LoopbackTestKt cosign | tail -1; [ $bad = 0 ]
