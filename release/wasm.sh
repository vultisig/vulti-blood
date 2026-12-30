#!/bin/sh
# release/wasm.sh OUT      the wasm app (decision 75: the same app built for a browser) as the files a web server gives out, in one archive.
# Called by release/build.sh wasm. It keeps nothing in the browser. It is not published (decision 52): web-demo/publish.sh --push is nobody's step here.
# Needs the pinned blood on the path with BLOOD_SRC and BLOOD_STD_STORE, as blood/ui_app/workspace.sh does.
set -eu
here=$(cd "$(dirname "$0")" && pwd); vb_root=$here/..; . "$here/lib.sh"
mkdir -p "${1:?the folder for the archive}"; out=$(cd "$1" && pwd); w=$out/work; rm -rf "$w"; mkdir -p "$w"
SOURCE_DATE_EPOCH=$(vb_epoch); export SOURCE_DATE_EPOCH
git -C "$vb_root" archive HEAD web-demo/page | tar -xf - -C "$w"
VB_PAGE=$w/web-demo/page; export VB_PAGE
cp "$vb_root/NOTICE" "$vb_root/THIRD-PARTY-NOTICES.md" "$VB_PAGE/"
sh "$vb_root/web-demo/build.sh" "$w/ws" > "$w/build.log" 2>&1 || { tail -20 "$w/build.log" >&2; exit 1; }
python3 "$vb_root/web-demo/stamp.py" --check > /dev/null
python3 "$here/zip.py" "$VB_PAGE" "$out/vulti-blood-wasm-$VB_VERSION.$VB_BUILD.zip"
