#!/bin/sh
# release/wasm.sh OUT      the wasm app (decision 75: the same app built for a browser) as the files a web server gives out, in one archive.
# Called by release/build.sh wasm. The full app (decision 79): its vaults stay in the browser, it installs, and opens without a network once it was opened.
# Tried from localhost only, never over https. An experiment, for test vaults only, and it says so. Where it is hosted is the owner's word.
# Needs the pinned blood on the path with BLOOD_SRC and BLOOD_STD_STORE, as blood/ui_app/workspace.sh does.
set -eu
here=$(cd "$(dirname "$0")" && pwd); vb_root=$here/..; . "$here/lib.sh"
mkdir -p "${1:?the folder for the archive}"; out=$(cd "$1" && pwd); w=$out/work; rm -rf "$w"; mkdir -p "$w"
SOURCE_DATE_EPOCH=$(vb_epoch); export SOURCE_DATE_EPOCH
git -C "$vb_root" archive HEAD web-demo/page | tar -xf - -C "$w"
VB_PAGE=$w/web-demo/page; export VB_PAGE
sh "$vb_root/web-demo/build.sh" "$w/ws" > "$w/build.log" 2>&1 || { tail -20 "$w/build.log" >&2; exit 1; }
python3 "$vb_root/web-demo/stamp.py" --check > /dev/null
# The page of the app alone, with the notices, a manifest and the worker that holds its files.
python3 "$vb_root/web-demo/out.py" --host "$w/host" > "$w/files.txt"
python3 "$here/zip.py" "$w/host" "$out/vulti-blood-wasm-$VB_VERSION.$VB_BUILD.zip"
