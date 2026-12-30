#!/bin/sh
# What must not compile. Each file of harness/keys/nocompile/ is a small
# function that mishandles a key; its first line names the refusal expected
# (`REFUSED` for any). Each is checked alone in a package of blood/keys's
# sources, assembled under target/m-keys/pkg-nocompile. 00_control is the
# function written rightly and must pass. Prints one line per case; fails if
# any case compiles that should not, or is refused for another reason.
set -eu
cd "$(dirname "$0")/../.."
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's
root=$(pwd)
pkg=$root/target/m-keys/pkg-nocompile
mkdir -p "$pkg"
for f in keys rng xchacha pbkdf2; do cp "blood/keys/$f.blood" "$pkg/$f.blood"; done
cp blood/keys/package.blood "$pkg/package.blood"
bad=0
for case in harness/keys/nocompile/*.blood; do
    name=$(basename "$case" .blood)
    want=$(sed -n '1s|^// expect: ||p' "$case")
    cp "$case" "$pkg/case.blood"
    if out=$(cd "$pkg" && blood check 2>&1); then got=ok; else got=$(printf '%s\n' "$out" | sed -n 's/^\[[a-z]*\] rejected \([a-z_]*\):.*/\1/p' | sort -u | paste -sd, -); [ -n "$got" ] || got="refused:$(printf '%s' "$out" | head -1)"; fi
    case "$want" in
        ok) [ "$got" = ok ] && verdict=PASS || verdict=FAIL ;;
        REFUSED) [ "$got" != ok ] && verdict=PASS || verdict=FAIL ;;
        *) [ "$got" = "$want" ] && verdict=PASS || verdict=FAIL ;;
    esac
    [ "$verdict" = PASS ] || bad=1
    printf '%s  %-28s want %-22s got %s\n' "$verdict" "$name" "$want" "$got"
done
exit $bad
