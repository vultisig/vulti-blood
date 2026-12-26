#!/bin/sh
# No global name may be defined in two of the app's libraries: same-names.sh LIBRARY.a LIBRARY.a ...
set -eu
bc=; [ "$(uname)" != Darwin ] || bc=--no-llvm-bc   # Xcode's nm is older than Rust's LLVM and stops at the bitcode beside the code
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
i=0
for a in "$@"; do
    i=$((i + 1))
    { nm -g $bc "$a" 2>/dev/null || true; } | awk 'NF == 3 && $2 !~ /[UuWwVv]/ { print $3 }' | sort -u > "$tmp/$i"
    n=$(wc -l < "$tmp/$i" | tr -d ' '); echo "$n names: $a"
    [ "$n" -gt 0 ] || { echo "same-names: nothing read from $a" >&2; exit 1; }
done
both=$(cat "$tmp"/[0-9]* | sort | uniq -d)
[ -z "$both" ] || { echo "IN MORE THAN ONE:"; echo "$both"; exit 1; }
echo "none in more than one"
