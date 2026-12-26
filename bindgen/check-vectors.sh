#!/bin/sh
# Does each schema still say what its seam does? The golden vectors of the
# modules through their generated Swift, over a static library of them all, or
# through their generated Kotlin (JNA, Java 17), over a shared one.
#
#   check-vectors.sh <library.a> <its --rt-prefix> <vectors folder> <work folder> <module> ...
#   check-vectors.sh <library.dylib or .so> <its name> <vectors folder> <work folder> <module> ...
#
# `vbgen check` compares C signatures; a field added inside a frame does not
# show there. scripts/build-apple.sh and build-desktop.sh run this on every build.
set -eu
lib=$1 prefix=$2 vectors=$3 work=$4
shift 4
here=$(cd "$(dirname "$0")" && pwd)

# Cases with a result whose input the types cannot say, by function; -1: the
# function has no vectors.
#   usage's     use records that are not UTF-8, which the seam skips
#   ..._system  draws its own random bytes
#   password_import   its vectors are whole imports (tests/cases.py)
known="vb_genpass_generate_password_system=-1"
for m in "$@"; do
    case $m in
        usage) known="$known vb_usage_entry=10 vb_usage_summary=5" ;;
        password_import) known="$known vb_password_import_ask=-1 vb_password_import_plan=-1 vb_password_import_not_in=-1 vb_password_import_new_login=-1" ;;
    esac
done

rm -rf "$work"
mkdir -p "$work"
schemas=
for m in "$@"; do schemas="$schemas $here/schema/$m.toml"; done
python3 "$here/tests/cases.py" --from "$vectors" "$@" > "$work/cases.tsv"

case $lib in
*.a) ;;
*)
    java=${VB_JAVA_HOME:-/opt/homebrew/opt/openjdk@17}/bin/java
    jna=${JNA:-$(ls "$HOME"/.gradle/caches/modules-2/files-2.1/net.java.dev.jna/jna/5.17.0/*/jna-5.17.0.jar)}
    for m in "$@"; do
        "$here/vbgen" kotlin "$here/schema/$m.toml" -o "$work/kotlin" --codec all --native jna --library "$prefix" > /dev/null
    done
    "$here/vbgen" answers $schemas --lang kotlin -o "$work/kotlin/Answers.kt"
    kotlinc -nowarn -jvm-target 17 -cp "$jna" "$work"/kotlin/*.kt "$here/tests/vectors/Main.kt" -include-runtime -d "$work/vectors-test.jar"
    exec "$java" "-Dvb.library.$prefix=$lib" -cp "$work/vectors-test.jar:$jna" com.vulti.blood.MainKt "$work/cases.tsv" $known
    ;;
esac

inc=
for m in "$@"; do
    "$here/vbgen" swift "$here/schema/$m.toml" -o "$work/swift" --codec all --link static --rt-prefix "$prefix" > /dev/null
done
for d in "$work"/swift/CVb*; do inc="$inc -I $d"; done
"$here/vbgen" answers $schemas -o "$work/swift/Answers.swift"
swiftc -O -swift-version 5 $inc "$work"/swift/*.swift "$here/tests/vectors/main.swift" "$lib" \
    -Xlinker -dead_strip -o "$work/vectors-test"
"$work/vectors-test" "$work/cases.tsv" $known
