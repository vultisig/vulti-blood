#!/bin/sh
# Builds the system probe: build.sh <checkout of vultisig/blood at vulti/ui-system> <output folder>
# On a Mac: <output>/sysprobe. Elsewhere: checks it, and compiles it for macos-arm64 up to Apple's linker.
# Needs blood 0.0.23 in PATH. Downloads nothing. Copies files; the checkout is not changed.
set -eu
src=$(cd "${1:?blood checkout}" && pwd); here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "${2:?output folder}"; out=$(cd "$2" && pwd)
# The toolkit uses what the fork adds to std, so std comes from the checkout, not from the installed store.
export BLOOD_STD_STORE=0 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_CACHE_DIR="${BLOOD_CACHE_DIR:-$out/cache}"
case "$(blood --version)" in "blood 0.0.23 "*) ;; *) echo "build: needs blood 0.0.23" >&2; exit 1 ;; esac
w=$out/work; rm -rf "$w"; mkdir -p "$w/pkg" "$w/sysprobe"
git -C "$src" archive HEAD std pkg/abi pkg/ui pkg/verify | tar -xf - -C "$w"
rm -rf "$w/pkg/ui/examples" "$w/pkg/ui/android" "$w/pkg/ui/web" "$w/pkg/ui/terminal" "$w/pkg/ui/inbox"
cp "$here/main.blood" "$here/package.blood" "$here/probe.m" "$here/gputrace.h" "$here/probe_linux.c" "$src/pkg/ui/mac/shaders.metallib" "$w/sysprobe/"
echo 'Workspace { members: ["std", "pkg/**", "sysprobe"] }' > "$w/workspace.blood"
cd "$w" && blood check sysprobe
if [ "$(uname -s)" = Darwin ]; then
    blood build sysprobe.main --release -o "$out/sysprobe"
    echo "built $out/sysprobe"
    exit 0
fi
blood build sysprobe.main --release -o "$out/sysprobe-linux" && echo "built $out/sysprobe-linux (frames without a window)"
blood build sysprobe.main --release --target macos-arm64 --emit ir -o "$w/ir"
mkdir -p "$w/obj"; n=0
for f in "$w"/ir/*.ll; do clang --target=arm64-apple-macos15.0 -w -c -x ir "$f" -o "$w/obj/$(basename "$f").o"; n=$((n + 1)); done
echo "$n objects for arm64 macOS; probe.m and Blood's own .m files need Apple's SDK and were not compiled"
