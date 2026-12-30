#!/bin/sh
# Two copies of the notes' Markdown (blood/ui_app/core/note_text.blood) beside one another, as it was at OLD and as it is here: checks/fuzz/note/build.sh [OLD] -> target/fuzz/note
#   target/fuzz/note [libFuzzer's options] CORPUS (that of `notetext`): the same look, cursor and edits of any text, or it stops. `speed.py` after it: how long a line of 200 KB takes.
# FZ_EDIT: a broken copy of the new one.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); out=${FZ_OUT:-$root/target/fuzz}; old=${1:-b156039d6}
export PATH="$PATH:$HOME/.blood/bin" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_CACHE_DIR=${BLOOD_CACHE_DIR:-$HOME/.cache/vb-fuzz-note}
F=blood/ui_app/core/note_text.blood; mkdir -p "$out"
one() { # NAME SOURCE: a library of that text, its functions named NAME_*
    d=$out/note-$1; rm -rf "${d:?}"; mkdir -p "$d"
    { sed "s/^namespace app.note_text/namespace $1/; s/app\\.note_text\\.//g; s/sites\\.trim(paste)/paste.trim()/" "$2"; sed "s/@N/$1/g" "$here/door.blood"; } > "$d/$1.blood"
    printf 'Package {\n    name: "%s"\n    caps: []\n    ffi: Ffi { symbols: ["%s_*"] }\n}\n' "$1" "$1" > "$d/package.blood"
    [ "$1" != nb ] || [ -z "${FZ_EDIT:-}" ] || { cp "$d/nb.blood" "$d/before"; sed -i "$FZ_EDIT" "$d/nb.blood"; ! cmp -s "$d/before" "$d/nb.blood" || { echo "the edit changed nothing"; exit 1; }; rm "$d/before"; }
    (cd "$d" && BLOOD_CC="$here/../fzclang" blood build "$1" --release --emit staticlib --rt-prefix "rt_$1" -o "$out/note-$1.a" && blood build "$1" --release --emit cdylib -o "$out/note-$1.so") > "$out/note-$1.log" 2>&1 || { head -40 "$out/note-$1.log"; exit 1; }
}
git -C "$root" show "$old:$F" > "$out/note-old.blood"
one na "$out/note-old.blood"; one nb "$root/$F"
clang -O2 -g -fsanitize=fuzzer "$here/note.c" "$out/note-na.a" "$out/note-nb.a" -o "$out/note" -lm -lpthread -ldl
echo "built $out/note"
