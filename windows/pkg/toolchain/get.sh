#!/bin/bash
# get.sh      fetches and builds in $WIN what the Windows build needs (reports/windows/tools.md). Each download is one of release/pins, by its URL and
# SHA-256 there and by nothing else (release/tools.sh: vb_fetch; kept in $WIN/dl). Linux x64; bash, curl, unzip, python3, a system clang. About 15 minutes
# and 3 GB; what is there already stays.
set -eu; here=$(cd "$(dirname "$0")" && pwd); W=${WIN:-/opt/win}; mkdir -p "$W"/{dl,seed,mingw,sdk,fork,crt}; cd "$W"
vb_root=$(cd "$here/../../.." && pwd); . "$vb_root/release/lib.sh"; VB_TOOLS=${VB_TOOLS:-$W}; . "$vb_root/release/tools.sh"
FORK=$VB_PIN_BLOOD_COMPILER UI=${UI_COMMIT:-$VB_PIN_BLOOD_UI}
# Without the pinned linker the compiler is linked by whatever `ld` is there: it works, and is not the pinned one's bytes, which release/build.sh says only an hour later.
[ -e "$VB_PIN_COMPILER_LD_FILE" ] || vb_die "$VB_PIN_COMPILER_LD_FILE is not there: apt-get install lld-18 (release/pins)"
# What lies here was fetched and built for the pins of that day: for others it goes, and comes anew. (The workflow keeps these folders by this file's hash.)
pins="$VB_PIN_BLOOD_SEED_SHA256 $VB_PIN_WIN_MINGW_SHA256 $VB_PIN_WIN_SDK_SHA256 $VB_PIN_WIN_SDK_X64_SHA256 $VB_PIN_WIN_SDK_ARM64_SHA256 $FORK $UI $VB_PIN_LIBLLVM_SHA256"
if [ -e seed/pins ] && [ "$(cat seed/pins)" != "$pins" ]; then echo "get.sh: release/pins has other tools than those in $W: they are fetched and built anew" >&2; rm -rf seed mingw sdk fork cache; mkdir -p seed mingw sdk fork; fi
[ -x seed/blood ] || tar xzf "$(vb_fetch BLOOD_SEED)" -C seed
echo "$pins" > seed/pins
[ -x mingw/bin/clang ] || tar xJf "$(vb_fetch WIN_MINGW)" -C mingw --strip-components=1
[ -d sdk/c/um/x64 ] || { unzip -q -o "$(vb_fetch WIN_SDK)" 'c/Include/*' -d sdk; unzip -q -o "$(vb_fetch WIN_SDK_X64)" 'c/*' -d sdk; }
[ -d sdk/c/um/arm64 ] || unzip -q -o "$(vb_fetch WIN_SDK_ARM64)" 'c/*' -d sdk
tree() { [ -d "$1/.git" ] || { git init -q "$1"; git -C "$1" remote add origin https://github.com/vultisig/blood; }; git -C "$1" cat-file -e "$2" 2>/dev/null || git -C "$1" fetch -q --depth 1 origin "$2"; git -C "$1" checkout -q --detach "$2"; }
tree src-fork $FORK; tree src-ui $UI
# The notices (checks/notices, asked by release/build.sh) read the compiler's own beside the toolkit's, in the one clone that BLOOD_SRC names.
git -C src-ui cat-file -e "$FORK^{commit}" 2> /dev/null || git -C src-ui fetch -q --depth 1 origin $FORK
WIN=$W "$BASH" "$here/crt.sh"
# Blood's back end is the libLLVM it loads: the pinned one, as in a release build (release/lib.sh, vb_llvm); the compiler's own C by the pinned clang.
[ "$(sha256sum < "$VB_PIN_LIBLLVM" | cut -c1-64)" = "$VB_PIN_LIBLLVM_SHA256" ] || vb_die "$VB_PIN_LIBLLVM is not the library of release/pins ($VB_PIN_LIBLLVM_PACKAGE)"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_JOBS=${BLOOD_JOBS:-4} BLOOD_RELEASE_CC=libllvm BLOOD_LIBLLVM=$VB_PIN_LIBLLVM BLOOD_CC=$VB_PIN_COMPILER_CC; unset BLOOD_STD_STORE
[ -x fork/blood ] || (cd src-fork && BLOOD_CACHE_DIR=$W/cache/seed ../seed/blood build blood.drive.main -o "$W/fork/blood")
[ -e fork/std-store/sysroot.k2 ] || (cd src-fork && BLOOD_CACHE_DIR=$W/cache/fork ../fork/blood build --std-store "$W/fork/std-store")
