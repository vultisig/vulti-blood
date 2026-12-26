#!/bin/sh
# The password row of reports/mac/ui-assessment.md: an AppKit screen written in Blood alone.
#   BLOOD_SRC=<clone of github.com/anomalyco/blood at v0.0.23> mac/ui-probes/build.sh [output folder]
# On a Mac (Apple silicon, macOS 15, Xcode's command line tools, Blood 0.0.23): builds <folder>/password-row.
# Elsewhere: checks it, compiles it for macos-arm64, and lists what a Mac would still have to link. It cannot run there.
# blood/genpass is taken from the last commit and not changed. Nothing is downloaded.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); out=${1:-$root/target/ui-probes}
: "${BLOOD_SRC:?a clone of upstream at v0.0.23}"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
case "$(blood --version)" in "blood 0.0.23 "*) ;; *) echo "build: needs blood 0.0.23" >&2; exit 1 ;; esac
mkdir -p "$out"; out=$(cd "$out" && pwd); src=$(mktemp -d "$out/src.XXXXXX")
mkdir -p "$src/pkg" "$src/uiprobe/genpass"
git -C "$BLOOD_SRC" archive v0.0.23 pkg/objc | tar -xf - -C "$src"
cp "$here"/password-row/*.blood "$src/uiprobe/"
for f in genpass rng bip39_english; do git -C "$root" show "HEAD:blood/genpass/$f.blood" > "$src/uiprobe/genpass/$f.blood"; done
echo 'Workspace { members: ["pkg/objc", "uiprobe"] }' > "$src/workspace.blood"
cd "$src" && blood check uiprobe
if [ "$(uname -s)" = Darwin ]; then
    blood build uiprobe.main --release -o "$out/password-row"
    echo "built $out/password-row. Run it with 'check' to have it work itself and say what it saw, or alone to use it."
    exit 0
fi
blood build uiprobe.main --release --target macos-arm64 --emit ir -o "$src/ir"
mkdir "$src/obj"
for f in "$src"/ir/*.ll; do clang --target=arm64-apple-macos15.0 -w -c -x ir "$f" -o "$src/obj/$(basename "$f").o"; done
for f in "$src"/obj/*.o; do llvm-nm "$f"; done > "$src/names"
awk '$1 == "U" { print $2 }' "$src/names" | sort -u > "$src/wanted"
awk 'NF == 3 { print $3 }' "$src/names" | sort -u > "$src/there"
echo "$(ls "$src/obj" | wc -l) objects for arm64 macOS. Left for Apple's linker:"
comm -23 "$src/wanted" "$src/there" | tr '\n' ' '; echo
