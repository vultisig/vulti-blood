#!/bin/sh
# Builds the fuzzer of the picture decoders of Linux and Windows: FZ_IMAGE=<pkg/image of the toolkit> checks/fuzz/img/build.sh [--asan] -> target/fuzz/img
# The toolkit's commit: UI_REV of linux/ui_shell/workspace.sh for Blood 0.0.25 (bb982646; Windows' 65f5328b has the same pkg/image, tree 5d8cb084). FZ_EDIT, FZ_FILE: a broken copy.
# A toolkit with reduce.blood (vulti/image-large-0.0.27) wants Blood 0.0.27 on the path and BLOOD_STD_STORE, the store of vulti/all-0.0.27, and has a target more, `rows`; one with jpeg/entropy/cut.blood (vulti/ui-0.0.27) also `cut`.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); out=${FZ_OUT:-$root/target/fuzz}; name=img san=
[ "${1:-}" != --asan ] || { name=img-asan; san=address,; }
export PATH="$PATH:$HOME/.blood/bin" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_CC="$here/../fzclang" BLOOD_CACHE_DIR=${BLOOD_CACHE_DIR:-$HOME/.cache/vb-fuzz-img}
stage=$out/$name-stage; rm -rf "${stage:?}"; mkdir -p "$stage"; cp -r "$FZ_IMAGE" "$stage/image"; find "$stage/image" -name '*_tests.blood' -delete; sed -i '/test_caps/d; /test_deps/d' "$stage/image/package.blood"
mkdir "$stage/img_fuzz"; cp "$here/package.blood" "$here/img_fuzz.blood" "$stage/img_fuzz/"; f=$stage/img_fuzz
part() { awk -v from="$2" 'index($0, from) == 1 { on = 1 } on { print } on && (/^}/ || /^[^ ].*}$/) { exit }' "$root/$1"; echo; }
pixels='struct Pixels { pub width: u64, pub height: u64, pub rgba: Vec<u8> }'
{ sed 's/^namespace .*/namespace img_fuzz.desktop/' "$root/desktop/ui_shell/decode_desktop.blood"; echo "pub $pixels"; grep -v '^namespace' "$root/desktop/ui_shell/turn_desktop.blood"; } | sed 's/ui_shell\.picture\.Pixels/Pixels/g; s/image\.Caps\.default()/img_fuzz.CAPS/' > "$f/desktop.blood"
S=blood/ui_shell/picture.blood; { echo "namespace img_fuzz.strip"; part $S "fn is_at("; part $S "pub fn plain_jpeg("; part $S "pub fn plain_png("; } > "$f/strip.blood"
W=windows/ui_shell/pictures_win.blood; { echo "namespace img_fuzz.board"; echo "struct Read { lines: Vec<str> }"; echo "fn Read.wipe(mut r: Read) { for l in mut r.lines { std.text.zeroize(mut l) } }"; grep '^const WORD_' "$root/$W"
  part $W "fn board_bitmap("; part $W "fn board_tiff("; part $W "fn word_lines(" | sed 's/ui_shell.picture.Read { lines: \[\], barcode: .None }/Read { lines: [] }/'; } > "$f/board.blood"
[ "${FZ_CAPS:-}" != app ] || sed -i 's/max_pixels: 1 << 20, max_chunks: 4096/max_pixels: image.DEFAULT_MAX_PIXELS, max_chunks: image.DEFAULT_MAX_CHUNKS/' "$f/img_fuzz.blood"   # bombs.py
sed -i 's/^fn image_turn/pub fn image_turn/' "$f/desktop.blood"
sed -i 's/^fn board_/pub fn board_/; s/^fn word_lines/pub fn word_lines/' "$f/board.blood"
large=; if [ -f "$stage/image/reduce.blood" ]; then cp "$here/reduce_door.blood" "$stage/image/"; large=-DLARGE; else sed -i '/LARGE\.$/,$d' "$f/img_fuzz.blood"; fi
broken=; if [ -f "$stage/image/jpeg/entropy/cut.blood" ]; then cp "$here/cut_door.blood" "$stage/image/"; broken=-DCUT; else sed -i '/ CUT\.$/,/^}$/d' "$f/img_fuzz.blood"; fi
echo 'Workspace { members: ["image", "img_fuzz"] }' > "$stage/workspace.blood"
[ -z "${FZ_EDIT:-}" ] || { cp "$stage/$FZ_FILE" "$stage/before"; sed -i "$FZ_EDIT" "$stage/$FZ_FILE"; ! cmp -s "$stage/before" "$stage/$FZ_FILE" || { echo "the edit changed nothing"; exit 1; }; }
(cd "$f" && blood build img_fuzz --release --emit staticlib ${san:+--asan} -o "$out/$name.a") > "$out/$name.log" 2>&1 || { head -60 "$out/$name.log"; exit 1; }
clang -O2 -g $large $broken -fsanitize=${san}fuzzer "$here/img.c" "$out/$name.a" -o "$out/$name" -lm -lpthread -ldl -lz
echo "built $out/$name"
