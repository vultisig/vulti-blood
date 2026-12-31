#!/bin/sh
# broken.sh      parts.py on copies with one thing wrong: each has to be refused, and the right one taken. A made-up program; no build. Some seconds.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); d=$(mktemp -d "${TMPDIR:-/tmp}/notices.XXXXXXXX"); trap 'rm -rf "$d"' EXIT; bad=0 n=0; export PYTHONDONTWRITEBYTECODE=1
fresh() { rm -rf "$d/r"; mkdir -p "$d/r/checks"; cp -R "$here" "$d/r/checks/notices"; cp "$root/THIRD-PARTY-NOTICES.md" "$root/NOTICE" "$root/LICENSE" "$d/r/"; cp "$d/right" "$d/names" 2>/dev/null || :; }
q() { python3 "$d/r/checks/notices/parts.py" "$@" > "$d/said" 2>&1; }
ok() { n=$((n + 1)); what=$1; shift; "$@" || { echo "notices: NO: $what" >&2; sed 's/^/    /' "$d/said" >&2; bad=$((bad + 1)); }; }
no() { ! "$@"; }
f=$d/r/THIRD-PARTY-NOTICES.md t=$d/r/checks/notices/parts.txt; edit() { sed "$1" "$2" > "$d/x"; if cmp -s "$d/x" "$2"; then echo "notices: the edit changed nothing: $1" >&2; exit 1; fi; cp "$d/x" "$2"; }
for x in std.case_map std.compress.deflate.plan_longest std.compress.deflate.lazy_probe std.expm1_slow64 std.push_f64_ryu_mant image_image.webp ui_ui.View ui_ui.a ui_ui.b ui_ui.c ui_ui.d tls_tls.client bquic_bquic.Batch iroh_relay_iroh_relay.x \
    libtailcat_libtailcat.x wireguard_wireguard.x tcp6_tcp6.x nacl_nacl.x vulti_app_key_shares.p256.mul vulti_app_key_shares.frost.edwards.neg mlkem_mlkem.x zxing_zxing.qr vulti_app_app.main; do echo "blood\$$x\$00"; done > "$d/right"; echo "ISRG blogspot abandon" >> "$d/right"
fresh; ok "the right one" q linked mac "$d/names" --exact; ok "its table" q table; ok "its copy" q put mac "$d/to"; ok "three files" test -s "$d/to/LICENSE" -a -s "$d/to/NOTICE" -a -s "$d/to/THIRD-PARTY-NOTICES.md"
ok "no other system's rows in it" no grep -qE 'wayland|wgpu_native.so|NSIS\]|HPND-sell' "$d/to/THIRD-PARTY-NOTICES.md"; ok "ZXing in it" grep -q 'ZXing core' "$d/to/THIRD-PARTY-NOTICES.md"
q put watch "$d/w"; ok "no ZXing on the watch" no grep -q 'ZXing core' "$d/w/THIRD-PARTY-NOTICES.md"
echo 'blood$brotli_brotli.decode$00' >> "$d/names"; ok "a package that nobody told of" no q linked mac "$d/names"
fresh; echo 'blood$vulti_app_newport.go$00' >> "$d/names"; ok "a new part of the core that nobody told of" no q linked mac "$d/names"
fresh; echo 'blood$ui_ui.tokens.kitty_mark$00' >> "$d/names"; ok "a file of Blood's that was not linked before" no q linked mac "$d/names"
fresh; edit 's/^row mac ios wasm \(linux windows android | `blood\/pkg_zxing`\)/row ios wasm \1/' "$t"; ok "linked, and its row is not this app's" no q linked mac "$d/names"
fresh; grep -v wireguard "$d/right" > "$d/names"; ok "a row for what is not linked" no q linked mac "$d/names" --exact; ok "which without --exact is only said" q linked mac "$d/names"
fresh; tr -d '$' < "$d/right" > "$d/names"; ok "a program without names" no q linked mac "$d/names"
fresh; edit '/^| `blood\/pkg_zxing` /d' "$f"; ok "a row taken out" no q table
fresh; edit 's/^| `blood\/pkg_zxing` .*/&\n| `blood\/new` | Somebody | MIT |/' "$f"; ok "a row put in without a line" no q table; ok "of which no copy is made" no q put mac "$d/to"
fresh; edit '/^### BSD-3-Clause/,/^### BSD License/{/^### BSD License/!d;}' "$f"; ok "a licence without its words" no q table
fresh; edit 's/^file std\/unicode.blood.*//' "$t"; g=$d/g; git init -q "$g"; printf '`std/unicode.blood` and `pkg/image/`\n' > "$g/THIRD-PARTY-NOTICES.md"; git -C "$g" add . ; git -C "$g" -c user.name=x -c user.email=x@example.invalid commit -q -m x
ok "a file that Blood gives notice of" no q blood "$g" HEAD; fresh; ok "and with its line" q blood "$g" HEAD
echo "notices: checks=$n faults=$bad"; [ $bad = 0 ]
