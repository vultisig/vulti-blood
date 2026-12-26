#!/bin/sh
# Builds blood/net/derp with nacl (release) as the static library the harness
# links, and derp.tool as a program: build-blood.sh OUT BACK_END [blood/net].
# BACK_END is libllvm or clang; each needs an OUT of its own, which holds the
# --db and the BLOOD_CACHE_DIR too: a shared one hands clang the other's
# objects. The library is put in a folder named after its hash, since `go
# build` does not see that one changed; its path is the last line printed.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1"; out=$(cd "$1" && pwd)
export BLOOD_RELEASE_CC=$2 BLOOD_CACHE_DIR="$out/cache"
"$here/stage.sh" "$out/w" ${3:+"$3"}
cd "$out/w"
blood --db "$out/db" build derp --release --emit staticlib -o "$out/libvd_derp.a" >"$out/log" 2>&1 || { cat "$out/log" >&2; exit 1; }
[ -n "${VN_NO_TOOL:-}" ] || blood --db "$out/db" build derp.tool.main --release -o "$out/derp-tool" >>"$out/log" 2>&1 || { cat "$out/log" >&2; exit 1; }
lib=$out/$(sha256sum "$out/libvd_derp.a" | cut -c1-16)
mkdir -p "$lib"; cp "$out/libvd_derp.a" "$lib/"
echo "$lib"
