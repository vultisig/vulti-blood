#!/bin/sh
# The Mac app's Blood library: the ports the first slice needs and mac.blood.
#
#   mac/blood-ffi/build.sh [--target T] [--clang] [--edit 'sed script' file | --patch file] [-o folder]
#   mac/blood-ffi/build.sh --is-fresh <folder> ...    no build: is each folder's library whole, and of the sources and the compiler of now? Else it
#                                                     says what differs, and fails. What tests a library it did not build itself asks this first.
#
#   <folder>/libvulti_blood.a   static library, runtime names under vulti_blood_
#   <folder>/vb_mac.h           the C header, from schema/*.toml, put together
#
# One package made of the ports' files side by side, as scripts/build-apple.sh
# does and says why. The ports' sources are taken from the last
# commit, not from the working tree, and never changed; their seams are left out. --edit changes a file of the copy
# (genpass/genpass.blood ...) and --patch, once or more, applies an offer: for the tests alone.
# --with, once or more, adds a folder's *.blood and *.toml: exports for a test alone (for-tests/).
# --dirty takes the ports from the working tree: for work on them, never for a result.
# On macOS: MACOSX_DEPLOYMENT_TARGET, 14.4 unless set: Blood takes no lower one and builds for 15.0 without a word. Never run there.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=${VB_ROOT:-$(cd "$here/../.." && pwd)}
# The caller's Blood first: the fork's env.sh puts it there.
export PATH="$PATH:$HOME/.blood/bin" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
export MACOSX_DEPLOYMENT_TARGET=${MACOSX_DEPLOYMENT_TARGET:-14.4}
modules="genpass totp usage health psl sites item idscan list_model password_import login_page
    shares seal unlock cosign emergency sshroot code_import csv picture_key vault sync actlog behind quick pairing passkey share device" out=$root/target/mac target= edit= file= patch= dirty= with= fresh=
while [ $# -gt 0 ]; do case $1 in
    --target) target=$2; shift 2 ;;
    --clang) export BLOOD_RELEASE_CC=clang; shift ;;
    --edit) edit=$2 file=$3; shift 3 ;;
    --patch) patch="$patch $(cd "$(dirname "$2")" && pwd)/$(basename "$2")"; shift 2 ;;
    --dirty) dirty=1; shift ;;
    --with) with="$with $(cd "$2" && pwd)"; shift 2 ;;
    -o) out=$2; shift 2 ;;
    --is-fresh) shift; fresh=$*; [ $# -gt 0 ] || exit 2; for f in "$@"; do case $f in *[!A-Za-z0-9_./+-]*) echo "build: no blanks in $f, please" >&2; exit 2 ;; esac; done; break ;;
    *) echo "build: what is $1?" >&2; exit 2 ;;
esac; done
files="blob/blob blob/cryp xchacha/xchacha
    vaults/vaults vaults/text vaults/tables vaults/cryp vaults/base32"
from=$(for m in $modules; do echo "blood/$m"; done; for f in $files; do echo "blood/$f.blood"; done)
# What a library is made of, a line each: the ports as committed, this folder's own files, each --with folder, the compiler. <folder>/made-of keeps it.
sum() { { sha256sum 2> /dev/null || shasum -a 256; } | cut -c1-64; }
files_of() { for f in "$@"; do [ ! -f "$f" ] || { echo "$(basename "$f") $(sum < "$f")"; }; done | sum; }
made_of() { # the --with folders
    echo "ports $(git -C "$root" ls-tree -r "${VB_REV:-HEAD}" -- $from | sum)"
    echo "own $(files_of "$here"/*.blood "$here"/schema/*.toml "$here/gather.py" "$here/dispatch.py" "$here/build.sh")"
    for w in "$@"; do case $w in "$here"/for-tests/*) n=for-tests/$(basename "$w") ;; *) n=$w ;; esac; echo "with $n $(files_of "$w"/*.blood "$w"/*.toml)"; done
}
if [ -n "$fresh" ]; then
    old=0; pin() { sed -n "s/^$1=//p" "$root/release/pins" | head -1; }
    for d in $fresh; do
        no() { echo "build: $d is NOT FRESH: $1" >&2; old=1; }
        [ -s "$d/libvulti_blood.a" ] || { no "it has no library"; continue; }
        [ -s "$d/made-of" ] || { no "nothing says what its library was made of (its build failed, or was before this was kept)"; continue; }
        [ "$(sed -n 's/^library //p' "$d/made-of")" = "$(sum < "$d/libvulti_blood.a")" ] || { no "its library is another than the one that was built there"; continue; }
        ! grep -q '^changed ' "$d/made-of" || { no "$(sed -n 's/^changed //p' "$d/made-of")"; continue; }
        made_of $(sed -n 's/^with \([^ ]*\) .*/\1/p' "$d/made-of" | sed "s#^for-tests/#$here/for-tests/#") > "$d/now"
        grep -E '^(ports|own|with) ' "$d/made-of" | cmp -s - "$d/now" || { no "made of other sources ($(grep -E '^(ports|own|with) ' "$d/made-of" | grep -vxFf "$d/now" | cut -d' ' -f1 | sort -u | tr '\n' ' '))"; continue; }
        have=$(sed -n 's/^compiler //p' "$d/made-of")
        case "$(uname -sm) $have" in "Linux x86_64 $(pin BLOOD_COMPILER_SHA256) "*) ;; "Linux x86_64 "*) c=other ;; *" blood $(pin BLOOD) ("*"store vintage #$(pin BLOOD_VINTAGE))") ;; *) c=other ;; esac
        if [ -n "${c:-}" ]; then c=; case "$have" in *" blood ${VB_BLOOD:-none} ("*) echo "build: $d is of another compiler, ${have#* }; VB_BLOOD says it is meant" >&2 ;; *) no "by another compiler, ${have#* }"; continue ;; esac; fi
    done
    exit $old
fi
mkdir -p "$out"; out=$(cd "$out" && pwd)
# First: what stops below leaves no library of before.
rm -f "$out/libvulti_blood.a" "$out/made-of"
# The compiler is release/pins'; VB_BLOOD=<version> for a trial with another, which is said.
"$root/scripts/compiler.sh" build
rm -rf "${out:?}/src/vulti_mac" "${out:?}/ports"
mkdir "$out/ports"; : > "$out/libvulti_blood.a"
if [ -n "$dirty" ]; then echo "build: from the working tree, NOT as committed"; (cd "$root" && tar -cf "$out/ports.tar" $from)
else git -C "$root" archive -o "$out/ports.tar" "${VB_REV:-HEAD}" $from; fi
tar -xf "$out/ports.tar" -C "$out/ports"
pkg=$out/src/vulti_mac
mkdir -p "$pkg/mac"
# Tests, packages and the ports' own C functions stay out.
find "$out/ports" \( -name '*_tests.blood' -o -name package.blood -o -name 'seam*.blood' -o -name '*_seam.blood' \) -exec rm {} +
python3 "$here/gather.py" "$out/ports/blood" "$pkg"
cp "$here"/*.blood "$pkg/mac/"
for w in $with; do cp "$w"/*.blood "$pkg/mac/"; done
if [ -n "$edit" ]; then
    cp "$pkg/$file" "$out/before"; sed "$edit" "$out/before" > "$pkg/$file"
    ! cmp -s "$out/before" "$pkg/$file" || { echo "build: the edit changed nothing" >&2; exit 1; }
fi
for p in $patch; do patch -s -d "$pkg" -p2 < "$p"; done
printf 'Package {\n    name: "vulti_mac"\n    version: "0.1.0"\n    caps: [.Random, .Scheduler]\n    ffi: Ffi { symbols: ["vb_mac_*", "vc_*", "getentropy", "sin", "cos", "pow", "exp", "expf", "cosf", "logf", "powf", "hypotf"] }\n}\n' > "$pkg/package.blood"
echo "namespace vulti_mac" > "$pkg/vulti_mac.blood"
(cd "$pkg" && blood check && blood build vulti_mac --release ${VB_PACKAGED:+--strip-blame} --emit staticlib ${target:+--target $target} \
    --rt-prefix vulti_blood --emit-header "$out/vulti_blood_raw.h" -o "$out/libvulti_blood.a")
cat "$here"/schema/*.toml $(for w in $with; do echo "$w"/*.toml; done) > "$out/mac.toml"
"$root/bindgen/vbgen" c "$out/mac.toml" -o "$out" > /dev/null
"$root/bindgen/vbgen" check "$out/mac.toml" "$out/vb_mac.h"
python3 "$here/dispatch.py" "$out/vb_mac.h" > "$out/dispatch.h"
# The library's functions are the header's, and no others.
names() { grep -oE 'vb_mac_[a-z0-9_]+' | sort -u; }
grep -oE 'vb_mac_[a-z0-9_]+\(' "$out/vb_mac.h" | names > "$out/declared"
nm "$out/libvulti_blood.a" 2>/dev/null | grep ' T ' | names > "$out/exported"
diff "$out/declared" "$out/exported"
{ made_of $with
    [ -z "$dirty$edit$patch" ] || echo "changed made with --dirty, --edit or --patch: not the sources as they are"
    echo "compiler $(sum < "$(command -v blood)") $(blood --version)"; echo "library $(sum < "$out/libvulti_blood.a")"; } > "$out/made-of"
echo "built $(wc -l < "$out/exported" | tr -d ' ') functions, $(wc -c < "$out/libvulti_blood.a" | tr -d ' ') bytes, sha256 $(cat "$out/libvulti_blood.a" | { sha256sum 2>/dev/null || shasum -a 256; } | cut -c1-16)"
