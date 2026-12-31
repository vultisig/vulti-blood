#!/bin/bash
# What the library frees with a secret still in it: every block is looked at as it is freed (freed.c), on Linux.
#
#   mac/blood-ffi/freed/run.sh <folder of build.sh -o, with the tests' exports> <folder for the work> [part ...]
#
# 1. Every case of every part, with the passwords, notes, item fields, setup keys, passkeys and passphrases marked (marks.patch, marks.txt).
# 2. The memory search's own programs, for keys, shares and QR codes, after residue.sh has made its inputs (target/mac-residue).
# Fails when a place of the library frees a secret. Names, sites and folders (`names.`, `note.folder`) are no secret and only counted; so are the
# C programs' own copies. BLOOD_RT_NOCACHE is set, or Blood would keep small blocks for itself.
set -eu
here=$(cd "$(dirname "$0")" && pwd); ffi=$here/..; root=$(cd "$here/../../.." && pwd); lib=$(cd "$1" && pwd); "$ffi/build.sh" --is-fresh "$lib"; mkdir -p "$2"; w=$(cd "$2" && pwd); shift 2
clang -std=c2x -O2 -shared -fPIC "$here/freed.c" -o "$w/freed.so" -ldl
# The marked generator is built from a copy; it reads vectors/ beside mac/.
if [ ! -x "$w/cases" ]; then
    rm -rf "$w/tree"; mkdir -p "$w/tree/mac"; cp -r "$root/mac/differential" "$w/tree/mac/"; rm -rf "$w/tree/mac/differential/target"; ln -s "$root/vectors" "$w/tree/vectors"
    patch -s -d "$w/tree" -p1 < "$here/marks.patch"
    (cd "$w/tree/mac/differential" && CARGO_TARGET_DIR=${CARGO_TARGET_DIR:-$w/target} cargo build --release --locked && cp "${CARGO_TARGET_DIR:-$w/target}/release/vb-mac-cases" "$w/cases")
fi
# -z now, as Blood links a program: else the first call of each C function has the dynamic linker put the registers on the stack, a secret among them.
cc -g -O1 -no-pie -Wl,-z,now -I"$lib" "$ffi/test.c" "$lib/libvulti_blood.a" -o "$w/test" -lm -lpthread -ldl
bad=0
watch() { # name, patterns, program, arguments: its places, without the C program's own and names
    n=$1 p=$2; shift 2; for f in "$w/$n.out" "$w/$n.out.watched" "$w/$n.out.program"; do [ ! -e "$f" ] || rm "$f"; done
    LD_PRELOAD=$w/freed.so FREED_TO=$w/$n.out FREED_WORD=$p MANY=1 "$@" > "$w/$n.run" 2>&1 || { echo "$n: the program failed"; bad=1; }
    grep -q '^[1-9]' "$w/$n.out.watched" || { echo "$n: NOT WATCHED"; bad=1; }
    python3 "$here/places.py" "$w/$n.out" | grep -vE ' places$' | grep -vE '^(on_small_stack|main) < ~' > "$w/$n.all" || true
    grep -vE '\| ((names\.|note\.folder)[^ ]* ?)+$' "$w/$n.all" > "$w/$n.places" || true
    echo "$n: $(wc -l < "$w/$n.places") places free a secret, $(($(wc -l < "$w/$n.all") - $(wc -l < "$w/$n.places"))) a name"
    if [ -s "$w/$n.places" ]; then sed 's/^/    /' "$w/$n.places" | cut -c1-400; bad=1; fi
}
[ $# -gt 0 ] || set -- slice entries files items folders imports key codes ssh sessions emergency cosign pictures opening pairing slots passkeys quick sharing list hold log reconcile activity
for part in "$@"; do "$w/cases" "${SEED:-3}" 1 "$part" > "$w/in" 2> /dev/null; watch "$part" "$here/marks.txt" bash -c '"$1" < "$2"' _ "$w/test" "$w/in"; grep -hE 'wrong$' "$w/$part.run" | sed 's/^/    /'; done
t=$root/target/mac-residue
if [ -d "$t/key" ]; then for s in key ssh emergency cosign opening pairing quick sharing activity log list short; do
    cc -g -O1 -no-pie -Wl,-z,now -I"$lib" "$ffi/residue_$s.c" "$lib/libvulti_blood.a" -o "$w/residue_$s" -lm -lpthread -ldl
    case $s in key) watch residue_key "$t/key/patterns" "$w/residue_key" "$t/key/share.json" "$t/key/patterns" ;; ssh) watch residue_ssh "$t/ssh/patterns" "$w/residue_ssh" "$t/ssh" ;; *) watch residue_$s "$t/$s.in" "$w/residue_$s" "$t/$s.in" ;; esac
done; else echo "no inputs of residue.sh in $t: its programs were NOT watched"; fi
[ $bad = 0 ] && echo "no secret freed as it is" || { echo "SECRETS FREED, or not all was watched"; exit 1; }
