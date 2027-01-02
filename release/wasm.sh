#!/bin/sh
# release/wasm.sh OUT      the wasm app (decision 75: the same app built for a browser) as the files a web server gives out, in one archive.
# Called by release/build.sh wasm. The full app (decision 79): its vaults stay in the browser, it installs, and opens without a network once it was opened.
# Tried from localhost only, never over https. An experiment, for test vaults only, and it says so. Where it is hosted is the owner's word.
# Needs the pinned blood on the path with BLOOD_SRC and BLOOD_STD_STORE, as blood/ui_app/workspace.sh does.
set -eu
here=$(cd "$(dirname "$0")" && pwd); vb_root=$here/..; . "$here/lib.sh"
# 27.8 alone: the web app keeps the crash text, as nothing was held against the code without it on wasm32. It goes as release/wear.sh's does (and KEEPS of check.py).
unset VB_PACKAGED
mkdir -p "${1:?the folder for the archive}"; out=$(cd "$1" && pwd); w=$out/work; rm -rf "$w"; mkdir -p "$w"
# The module's machine code is made by clang and wasm-ld, whatever BLOOD_RELEASE_CC says, and Blood takes the newest wasm-ld on the path: so both are named
# here, and they and the libraries they load are the bytes of release/pins, or nothing is built. No C goes into the module.
vb_tool() { # NAME: the real path of the tool that VB_PIN_<NAME> names, if its bytes are the pinned ones
    eval "p=\${VB_PIN_$1:-} h=\${VB_PIN_$1_SHA256:-}"
    if [ -z "$p" ] || [ -z "$h" ]; then
        [ -n "${VB_REHEARSAL:-}" ] || ! vb_release || vb_die "release/pins names no $1 yet: only a rehearsal can be built (VB_REHEARSAL=1)"
        echo "release: $1 is not pinned" >&2; return 0
    fi
    [ -f "$p" ] || vb_die "$p is not there (release/pins: $1)"
    [ "$(sha256sum < "$p" | cut -c1-64)" = "$h" ] || vb_die "$p is not the pinned file's bytes (release/pins: $1)"
    readlink -f "$p"
}
vb_loads() { # PROGRAM NAME LIBRARY: what it loads under that name is that very file
    got=$(ldd "$1" | sed -n "s/^[[:space:]]*$2[^ ]* => \([^ ]*\) .*/\1/p")
    [ -n "$got" ] && [ "$(readlink -f "$got")" = "$3" ] || vb_die "$1 loads ${got:-no $2}, not $3 (release/pins)"
}
cc=$(vb_tool WASM_CC); ld=$(vb_tool WASM_LD); llvm=$(vb_tool WASM_LIBLLVM); front=$(vb_tool WASM_LIBCLANG)
if [ -n "$cc" ]; then BLOOD_CC=$cc; export BLOOD_CC; fi
# lld is told by its name what it is to be: wasm-ld lies beside it.
if [ -n "$ld" ]; then
    BLOOD_WASM_LD=${ld%/*}/wasm-ld; export BLOOD_WASM_LD
    [ "$(readlink -f "$BLOOD_WASM_LD")" = "$ld" ] || vb_die "$BLOOD_WASM_LD is not the pinned linker (release/pins: WASM_LD)"
fi
[ -z "$cc" ] || [ -z "$llvm" ] || vb_loads "$cc" libLLVM "$llvm"
[ -z "$ld" ] || [ -z "$llvm" ] || vb_loads "$ld" libLLVM "$llvm"
[ -z "$cc" ] || [ -z "$front" ] || vb_loads "$cc" libclang-cpp "$front"
# For BUILT-WITH, where lib.sh writes one.
if command -v vb_made_by > /dev/null; then
    [ -z "$cc" ] || vb_made_by "$w" cc "$cc"
    [ -z "$ld" ] || vb_made_by "$w" ld "$ld"
fi
SOURCE_DATE_EPOCH=$(vb_epoch); export SOURCE_DATE_EPOCH
git -C "$vb_root" archive HEAD web-demo/page | tar -xf - -C "$w"
VB_PAGE=$w/web-demo/page; export VB_PAGE
sh "$vb_root/web-demo/build.sh" "$w/ws" > "$w/build.log" 2>&1 || { tail -20 "$w/build.log" >&2; exit 1; }
python3 "$vb_root/web-demo/stamp.py" --check > /dev/null
# The page of the app alone, with the notices, a manifest and the worker that holds its files.
python3 "$vb_root/web-demo/out.py" --host "$w/host" > "$w/files.txt"
python3 "$here/zip.py" "$w/host" "$out/vulti-blood-wasm-$VB_VERSION.zip"
