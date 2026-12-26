#!/bin/sh
# The Mac app's Blood library: the ports the first slice needs and mac.blood.
#
#   mac/blood-ffi/build.sh [--target T] [--clang] [--edit 'sed script' file | --patch file] [-o folder]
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
    shares seal unlock cosign emergency sshroot code_import csv picture_key vault sync actlog behind quick pairing passkey share device" out=$root/target/mac target= edit= file= patch= dirty= with=
while [ $# -gt 0 ]; do case $1 in
    --target) target=$2; shift 2 ;;
    --clang) export BLOOD_RELEASE_CC=clang; shift ;;
    --edit) edit=$2 file=$3; shift 3 ;;
    --patch) patch="$patch $(cd "$(dirname "$2")" && pwd)/$(basename "$2")"; shift 2 ;;
    --dirty) dirty=1; shift ;;
    --with) with="$with $(cd "$2" && pwd)"; shift 2 ;;
    -o) out=$2; shift 2 ;;
    *) echo "build: what is $1?" >&2; exit 2 ;;
esac; done
# All results so far are of 0.0.22; the first Mac build uses the fork (vulti/all-0.0.23, reports/fork/build-macos.md), which calls itself 0.0.23
# as stock does: only the hash tells them apart, so it is printed. VB_BLOOD=<version> for another.
case "$(blood --version)" in "blood ${VB_BLOOD:-0.0.22}"[\ -]*|"blood ${VB_BLOOD:-0.0.23}"[\ -]*) echo "build: $(command -v blood), $(blood --version)" ;;
    *) echo "build: needs blood 0.0.22 or 0.0.23, or VB_BLOOD=<its version>; this is $(blood --version)" >&2; exit 1 ;; esac
files="blob/blob blob/cryp xchacha/xchacha
    vaults/vaults vaults/text vaults/tables vaults/cryp vaults/base32"
mkdir -p "$out"; out=$(cd "$out" && pwd)
rm -rf "${out:?}/src/vulti_mac" "${out:?}/ports"
mkdir "$out/ports"; : > "$out/libvulti_blood.a"
from=$(for m in $modules; do echo "blood/$m"; done; for f in $files; do echo "blood/$f.blood"; done)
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
(cd "$pkg" && blood check && blood build vulti_mac --release --emit staticlib ${target:+--target $target} \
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
echo "built $(wc -l < "$out/exported" | tr -d ' ') functions, $(wc -c < "$out/libvulti_blood.a" | tr -d ' ') bytes, sha256 $(cat "$out/libvulti_blood.a" | { sha256sum 2>/dev/null || shasum -a 256; } | cut -c1-16)"
