#!/bin/bash
# Whether the library gives back ANY 8 bytes of a password or a note, in whichever block: a piece that no wipe of a text reaches. Linux.
#   mac/blood-ffi/freed/pieces.sh <folder of build.sh -o> <new folder>
# run.sh looks for the whole beginning of a secret, with Blood's cache of blocks off; this looks for each piece, with the cache on, as in the app.
set -eu
here=$(cd "$(dirname "$0")" && pwd); lib=$(cd "$1" && pwd); "$here/../build.sh" --is-fresh "$lib"; mkdir "$2"; w=$(cd "$2" && pwd)
cc=$(for c in clang-23 clang-19 clang-18 clang; do command -v $c && break; done)
"$cc" -std=c2x -O2 -shared -fPIC "$here/freed.c" -o "$w/freed.so" -ldl
"$cc" -std=c2x -g -O1 -no-pie -Wl,-z,now -I"$lib" "$here/pieces.c" "$lib/libvulti_blood.a" -o "$w/pieces" -lm -lpthread -ldl
python3 - > "$w/words" <<'P'
for who in "BC":
    p = (b"a secret #@qW7" + who.encode()) * 2
    for i in range(15): print(f"{'password' if who == 'B' else 'notes'}{i},0 {p[i:i + 8].hex()}")
P
LD_PRELOAD=$w/freed.so FREED_TO=$w/out FREED_WORD=$w/words FREED_CACHE=1 "$w/pieces" > "$w/said" || { cat "$w/said"; echo "a call was refused: nothing was learned"; exit 1; }
grep -q '^30 ' "$w/out.watched" || { echo "NOT WATCHED"; exit 1; }
python3 "$here/places.py" "$w/out" | cut -c1-300
[ ! -s "$w/out" ] && echo "no piece of a secret in a block that is given back" || { echo "PIECES GIVEN BACK"; exit 1; }
