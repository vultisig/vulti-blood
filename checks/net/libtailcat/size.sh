#!/bin/sh
# What each static library adds to a program that uses what the app uses: size.sh FOLDER_OF_TAILCAT_H GO.a BLOOD.a SCRATCH
# Stripped, unused parts left out by the linker. LDLIBS for more libraries.
set -eu
here=$(cd "$(dirname "$0")" && pwd); h=$1; mkdir -p "$4"
case $(uname) in Darwin) gc=-Wl,-dead_strip ;; *) gc=-Wl,--gc-sections ;; esac
size() { wc -c < "$1" | tr -d ' '; }
cc -Os -ffunction-sections "$here/size.c" $gc -o "$4/none"; strip "$4/none"; base=$(size "$4/none")
for x in "Go $2" "Blood $3"; do
    set -- "${x%% *}" "${x#* }" "$1" "$2" "$3" "$4"; o=$6/$1
    cc -Os -DWITH -I"$h" "$here/size.c" "$2" $gc -pthread -lm ${LDLIBS:-} -o "$o"; strip "$o"
    # Apple's strip cannot take Go's archive.
    cp "$2" "$o.a"; bare=$(strip -S "$o.a" 2>/dev/null && size "$o.a") || bare="not possible"
    echo "$1: archive $(size "$2"), without debug symbols $bare; adds $(($(size "$o") - base)) bytes to a stripped program, compressed $(gzip -9c "$o" | wc -c | tr -d ' ')"
    shift 2
done
