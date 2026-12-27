#!/bin/sh
# Builds the fuzzer of the app's own readers: checks/fuzz/app/build.sh -> target/fuzz/app. After ../build.sh, whose copy of the core it takes.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); out=${FZ_OUT:-$root/target/fuzz}
export PATH="$PATH:$HOME/.blood/bin" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_CC="$here/../fzclang" BLOOD_CACHE_DIR=${BLOOD_CACHE_DIR:-$HOME/.cache/vb-fuzz-app}
ui=$root/blood/ui_app p=$out/app-stage/vulti_mac; rm -rf "${out:?}/app-stage"; mkdir -p "$out/app-stage"
cp -r "$root/target/fuzz/core-lib/src/vulti_mac" "$p"; rm -rf "$p/.blood"; mkdir "$p/app"
python3 "$ui/direct.py" "$p/mac"
cp "$here/fuzz.blood" "$here/stand-ins.blood" "$ui/core/call.blood" "$p/app/"
# Without the one function that wants the app's translations.
awk '/^\/\/\/ The open vault.s cards/ { next } /^pub fn cards_of\(/ { off = 1 } !off { print } off && /^}/ { off = 0 }' "$ui/screens/d_browser.blood" > "$p/app/d_browser.blood"
{ cat "$here/code.blood"; echo; awk '/^pub fn code_now\(/ { on = 1 } on { print } on && /^}/ { exit }' "$ui/state.blood"; } > "$p/app/code.blood"
[ -z "${FZ_EDIT:-}" ] || { cp "$p/$FZ_FILE" "$out/before"; sed -i "$FZ_EDIT" "$p/$FZ_FILE"; ! cmp -s "$out/before" "$p/$FZ_FILE" || { echo "the edit changed nothing"; exit 1; }; }
sed -i 's/symbols: \[/symbols: ["fz_*", /' "$p/package.blood"
(cd "$p" && blood build vulti_mac --release --emit staticlib -o "$out/app.a") > "$out/app.log" 2>&1 || { head -80 "$out/app.log"; exit 1; }
clang -O2 -g -DAPP -fsanitize=fuzzer "$here/../net/net.c" "$out/app.a" -o "$out/app" -lm -lpthread -ldl
echo "built $out/app"
