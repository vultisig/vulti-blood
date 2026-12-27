#!/bin/sh
# Runs the Mac host's stacking of native views on Linux against stub classes. stack-stub.sh <blood checkout>
# Needs GNU's libobjc (part of gcc's Objective-C). Not a test of AppKit.
set -eu
src=${1:?blood checkout}; here=$(cd "$(dirname "$0")" && pwd); tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
sed -n '/^static bool sys_over_overlay(/,/^}/p;/^static uint32_t sys_rank(/,/^}/p;/^static void sys_stack(/,/^}/p' "$src/pkg/ui/mac/system_mac.inc" > "$tmp/stack_cut.inc"
grep -q sys_stack "$tmp/stack_cut.inc"
lib=$(ls /usr/lib/gcc/*/*/libobjc.so | tail -1)
${CC:-clang} -std=gnu2x -fobjc-runtime=gcc -fno-objc-arc -w -I"$tmp" "$here/stack-stub.m" -o "$tmp/run" "$lib"
"$tmp/run"
