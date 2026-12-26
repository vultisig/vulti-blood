#!/bin/sh
# What a trap in a callback does: to a program that is all Blood, and to a host over a Blood library. Linux or macOS, Blood 0.0.23.
#   run.sh [output folder]
set -eu
here=$(cd "$(dirname "$0")" && pwd); out=${1:-$(mktemp -d)}
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
mkdir -p "$out/src" && cp "$here/package.blood" "$here/trap.blood" "$here/loop.c" "$out/src/"
cd "$out/src" && blood check
blood build uitrap.main --release -o "$out/exe"
blood build uitrap --release --emit staticlib -o "$out/libuitrap.a"
clang "$here/host.c" "$out/libuitrap.a" -lm -o "$out/host"
echo "== a program that is all Blood"; "$out/exe" 2>&1 | head -2 || true
"$out/exe" > /dev/null 2>&1 || echo "exit code $?"
echo "== a host with its own loop"; "$out/host"; echo "exit code $?"
echo "== a host that starts a loop inside the library"; "$out/host" x; echo "exit code $?"
