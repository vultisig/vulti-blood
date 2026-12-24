#!/bin/sh
# Does each schema still say what its seam does? The golden vectors of the
# modules through their generated Swift, over a static library of them all.
#
#   check-vectors.sh <library.a> <its --rt-prefix> <vectors folder> <work folder> <module> ...
#
# `vbgen check` compares C signatures; a field added inside a frame does not
# show there. scripts/build-apple.sh runs this on every build.
set -eu
lib=$1 prefix=$2 vectors=$3 work=$4
shift 4
here=$(cd "$(dirname "$0")" && pwd)

# Cases with a result whose input the types cannot say, by function; -1: the
# function has no vectors.
#   usage's     use records that are not UTF-8, which the seam skips
#   ..._system  draws its own random bytes
known="vb_genpass_generate_password_system=-1"
for m in "$@"; do
    case $m in
        usage) known="$known vb_usage_entry=10 vb_usage_summary=5" ;;
    esac
done

rm -rf "$work"
mkdir -p "$work"
schemas= inc=
for m in "$@"; do
    schemas="$schemas $here/schema/$m.toml"
    "$here/vbgen" swift "$here/schema/$m.toml" -o "$work/swift" --codec all --link static --rt-prefix "$prefix" > /dev/null
done
for d in "$work"/swift/CVb*; do inc="$inc -I $d"; done
"$here/vbgen" answers $schemas -o "$work/swift/Answers.swift"
swiftc -O -swift-version 5 $inc "$work"/swift/*.swift "$here/tests/vectors/main.swift" "$lib" \
    -Xlinker -dead_strip -o "$work/vectors-test"
python3 "$here/tests/cases.py" --from "$vectors" "$@" > "$work/cases.tsv"
"$work/vectors-test" "$work/cases.tsv" $known
