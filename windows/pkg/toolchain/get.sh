#!/bin/bash
# get.sh      fetches and builds in $WIN what the Windows build needs (reports/windows/tools.md). Each download is one of release/pins, by its URL and
# SHA-256 there and by nothing else (release/tools.sh: vb_fetch; kept in $WIN/dl). Linux x64; bash, curl, unzip, python3, a system clang. About 15 minutes
# and 3 GB; what is there already stays.
set -eu; here=$(cd "$(dirname "$0")" && pwd); W=${WIN:-/opt/win}; mkdir -p "$W"/{dl,seed,mingw,sdk,fork,crt}; cd "$W"
vb_root=$(cd "$here/../../.." && pwd); . "$vb_root/release/lib.sh"; VB_TOOLS=${VB_TOOLS:-$W}; . "$vb_root/release/tools.sh"
FORK=$VB_PIN_WIN_FORK UI=${UI_COMMIT:-$VB_PIN_WIN_UI}
# What lies here was fetched and built for the pins of that day: for others it goes, and comes anew. (The workflow keeps these folders by this file's hash.)
pins="$VB_PIN_WIN_SEED_SHA256 $VB_PIN_WIN_MINGW_SHA256 $VB_PIN_WIN_SDK_SHA256 $VB_PIN_WIN_SDK_X64_SHA256 $VB_PIN_WIN_SDK_ARM64_SHA256 $FORK $UI"
if [ -e seed/pins ] && [ "$(cat seed/pins)" != "$pins" ]; then echo "get.sh: release/pins has other tools than those in $W: they are fetched and built anew" >&2; rm -rf seed mingw sdk fork std-ui cache; mkdir -p seed mingw sdk fork; fi
[ -x seed/blood ] || tar xzf "$(vb_fetch WIN_SEED)" -C seed
echo "$pins" > seed/pins
[ -x mingw/bin/clang ] || tar xJf "$(vb_fetch WIN_MINGW)" -C mingw --strip-components=1
[ -d sdk/c/um/x64 ] || { unzip -q -o "$(vb_fetch WIN_SDK)" 'c/Include/*' -d sdk; unzip -q -o "$(vb_fetch WIN_SDK_X64)" 'c/*' -d sdk; }
[ -d sdk/c/um/arm64 ] || unzip -q -o "$(vb_fetch WIN_SDK_ARM64)" 'c/*' -d sdk
tree() { [ -d "$1/.git" ] || { git init -q "$1"; git -C "$1" remote add origin https://github.com/vultisig/blood; }; git -C "$1" cat-file -e "$2" 2>/dev/null || git -C "$1" fetch -q --depth 1 origin "$2"; git -C "$1" checkout -q --detach "$2"; }
tree src-fork $FORK; tree src-ui $UI
WIN=$W "$BASH" "$here/crt.sh"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_JOBS=${BLOOD_JOBS:-4}; unset BLOOD_STD_STORE BLOOD_CC
[ -e std-ui/sysroot.k2 ] || (cd src-ui && BLOOD_CACHE_DIR=$W/cache/stock ../seed/blood build --std-store "$W/std-ui")
[ -x fork/blood ] || (cd src-fork && BLOOD_CACHE_DIR=$W/cache/seed ../seed/blood build --dev blood.drive.main -o "$W/fork/blood")
[ -e fork/std-store/sysroot.k2 ] || (cd src-fork && BLOOD_CACHE_DIR=$W/cache/fork ../fork/blood build --std-store "$W/fork/std-store")
