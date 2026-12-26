#!/bin/sh
# What libvulti_net.a adds to a program that uses what the app uses: size.sh FOLDER_WITH_vulti_net.h LIBRARY.a SCRATCH
# Stripped, unused parts left out by the linker; Rust's standard library is in it. LDLIBS for more libraries (a Mac: see iroh-shim.md).
set -eu
here=$(cd "$(dirname "$0")" && pwd); h=$1 lib=$2 out=$3; mkdir -p "$out"
case $(uname) in Darwin) gc=-Wl,-dead_strip ;; *) gc=-Wl,--gc-sections ;; esac
size() { wc -c < "$1" | tr -d ' '; }
cc -Os -ffunction-sections "$here/size.c" $gc -o "$out/none"; strip "$out/none"
cc -Os -DWITH -I"$h" "$here/size.c" "$lib" $gc -pthread -lm ${LDLIBS:-} -o "$out/with"; strip "$out/with"
echo "archive $(size "$lib"); adds $(($(size "$out/with") - $(size "$out/none"))) bytes to a stripped program, compressed $(gzip -9c "$out/with" | wc -c | tr -d ' ')"
