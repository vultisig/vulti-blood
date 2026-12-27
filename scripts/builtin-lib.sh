#!/bin/sh
# A module as a shared library compiled by Blood's built-in LLVM.
#   scripts/builtin-lib.sh <package folder> <module> <out.so>
# On Linux `--emit cdylib` is always compiled by clang, with thin LTO, whatever
# BLOOD_RELEASE_CC says; only `--emit staticlib` uses the built-in LLVM. So this
# builds the archive and links that, with the exports a cdylib has.
#   VB_LINK=target/crypto/libvulti_crypto.so      for the modules over the crypto seam
#   VB_BLOOD_LIB_<MODULE>=<out.so>      the harness then loads it
set -eu
out=$(cd "$(dirname "$3")" && pwd)/$(basename "$3")
PATH="$PATH:$HOME/.blood/bin"
export PATH
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's
unset BLOOD_RELEASE_CC BLOOD_CC
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# An archive takes no `-l` of its package and no library named to link: this
# links with -lm itself, and with VB_LINK.
mkdir "$tmp/$2" && cp -R "$1/." "$tmp/$2/" && rm -rf "$tmp/$2/.blood"
sed -i.old -e 's/, libs: \["m"\]//' "$tmp/$2/package.blood"
[ -z "${VB_LINK:-}" ] || sed -i.old '/^ *\(macos\|linux\): Link /d' "$tmp/$2/package.blood"
(cd "$tmp/$2" && blood build "$2" --release --emit staticlib -o "$tmp/lib.a")
echo '{ global: vb_*; vbb_*; blood_*; local: *; };' > "$tmp/exports"
cc -shared -fuse-ld=lld -Wl,--whole-archive "$tmp/lib.a" -Wl,--no-whole-archive -Wl,--gc-sections \
    -Wl,--version-script="$tmp/exports" ${VB_SYMBOLS:+-g} ${VB_LINK:-} -lm -lpthread -ldl -o "$out"
