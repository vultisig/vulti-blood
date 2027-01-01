#!/bin/bash
# fuzz.sh [SECONDS]      fuzz.c on a real Windows (x64, in Git Bash) with the machine's own LLVM: each of its three for SECONDS (240), from the kept corpus and the files of pictures/. Then two
# copies with a guard taken out, the frame's longest length and the end of the stream: each must be found. What is shared with the other systems is fuzzed there (checks/fuzz).
set -u; here=$(cd "$(dirname "$0")" && pwd) root=$(cd "$(dirname "$0")/../.." && pwd) s=${1:-240} t=$(mktemp -d) good=0 bad=0; PATH="/c/Program Files/LLVM/bin:$PATH"; clang --version | head -2; c=$root/windows/ui_shell/c
rt=$(dirname "$(clang -print-resource-dir | tr '\\' '/' | xargs -I{} cygpath -u {})/x")/lib/windows; ls "$rt" 2> /dev/null | grep -i 'fuzzer-x86\|asan_dynamic' ; PATH="$rt:$PATH"
is() { if [ "$2" = yes ]; then echo "ok   $1"; good=$((good + 1)); else echo "FAIL $1"; bad=$((bad + 1)); fi; }
build() { clang -std=c23 -g -O1 -fms-runtime-lib=static -fsanitize=fuzzer,address -Wno-everything -D"$2" -I"$(cygpath -m "$3")" "$(cygpath -m "$here/fuzz.c")" -o "$(cygpath -m "$t/$1.exe")" -luser32 -lole32 -loleaut32 -lgdi32 -lws2_32 -lshell32 -ladvapi32 -lwindowscodecs -lwinhttp -lruntimeobject -lshcore -lpropsys -luuid -lntdll > "$t/$1.log" 2>&1 || { head -20 "$t/$1.log"; return 1; }; }
run() { mkdir -p "$t/$1.found"; (cd "$t/$1.found" && "$t/$1.exe" "$(cygpath -m "$2")" -max_total_time="$3" -max_len="$4" -timeout=90 -rss_limit_mb=6000 -print_final_stats=1 -seed=1) > "$t/$1.said" 2>&1; }
# The first byte says how large; the files of the kept corpus have a byte of their own there or not: either way they are seeds.
for k in picture pdf door; do mkdir "$t/$k.in"; done
for k in png jpeg gif webp image; do tar -xJf "$root/checks/fuzz/corpus/$k.tar.xz" -C "$t/picture.in"; done; find "$t/picture.in" -mindepth 2 -type f | while read -r f; do mv "$f" "$t/picture.in/$(echo "${f#"$t/picture.in/"}" | tr / -)"; done
for f in "$here"/pictures/*; do case $f in *.pdf) o=pdf;; *) o=picture;; esac; [ "$(wc -c < "$f")" -gt 300000 ] || { printf 'A'; cat "$f"; } > "$t/$o.in/own-$(basename "$f")"; done
python - "$(cygpath -m "$t/door.in")" <<'P'
import struct, sys
d = sys.argv[1]; f = lambda b: struct.pack("<I", len(b)) + b; cut = lambda b, k, h=0: b"".join(bytes([h << 6 | len(b[i:i + k])]) + b[i:i + k] for i in range(0, len(b), k))
for i, b in enumerate([cut(f(b'{"type":"query"}'), 63, 1), cut(f(b"a") * 9, 3, 1), cut(f(b"") + f(b"x" * 300), 50), cut(f(b"y" * 4096), 63), cut(f(b"z" * 4097), 63), cut(struct.pack("<I", 2**31) + b"q" * 90, 30), cut(struct.pack("<I", 2**32 - 1) + b"q" * 90, 30, 1), cut(f(b"\x07abc") * 3, 9, 1)]): open(f"{d}/s{i}", "wb").write(b)
P
for w in "picture PICTURE 65536" "pdf PDF_PAGE 65536" "door DOOR 6000"; do set -- $w
    if build $1 $2 "$c"; then run $1 "$t/$1.in" "$s" $3; r=$?; e=$(grep -oE 'stat::number_of_executed_units: *[0-9]+' "$t/$1.said" | grep -oE '[0-9]+$'); cov=$(grep -oE 'cov: [0-9]+ ft: [0-9]+' "$t/$1.said" | tail -1)
        is "$1: ${e:-0} inputs in $s seconds, $cov, nothing found" "$([ $r = 0 ] && [ "${e:-0}" -gt 100 ] && echo yes)"; [ $r = 0 ] || { grep -E 'ERROR|SUMMARY|^ *#[0-9]+ ' "$t/$1.said" | head -25; tail -5 "$t/$1.said"; ls "$t/$1.found"; for f in "$t/$1.found"/*; do [ -f "$f" ] && { base64 -w0 "$f" | head -c 3000; echo; }; done; }
    else is "$1 builds" no; fi; done
mkdir "$t/x" "$t/y"; cp "$c"/*.c "$t/x/"; cp "$c"/*.c "$t/y/"; sed -i 's/ if (n > g_most) break;//' "$t/x/door.c"; sed -i 's/min(m->n - m->at, n) : 0/n : 0/' "$t/y/pictures.c"
for w in "door-broken DOOR x door.c door.in 6000" "picture-broken PICTURE y pictures.c picture.in 65536"; do set -- $w; cmp -s "$c/$4" "$t/$3/$4" && { is "$1: the guard is where it was" no; continue; }
    if build $1 $2 "$t/$3"; then run $1 "$t/$5" 120 $6; r=$?; is "$1: a copy without its guard is found: $(grep -m1 -oE 'ERROR: [^ ]+ [a-z-]+' "$t/$1.said")" "$([ $r != 0 ] && grep -q 'AddressSanitizer\|libFuzzer: out-of-memory' "$t/$1.said" && echo yes)"; else is "$1 builds" no; fi; done
rm -rf "$t"; echo "$good good, $bad bad"; [ $bad = 0 ]
