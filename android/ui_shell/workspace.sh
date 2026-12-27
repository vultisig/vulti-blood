#!/bin/sh
# workspace.sh FOLDER      blood/ui_app's workspace, made the Android app: another entry, and the toolkit's Android side.
# Needs what blood/ui_app/workspace.sh needs (BLOOD_SRC, BLOOD_STD_STORE). BLOOD_SRC must have vulti/ui-android's changes; UI_REV names the commit,
# or UI_TREE=1 takes the checkout as it lies there.
set -eu
here=$(cd "$(dirname "$0")" && pwd) to=${1:?the folder to make}; root=$here/../..
"$root/blood/ui_app/workspace.sh" "$to"; to=$(cd "$to" && pwd); ui=$to/pkg/ui
if [ -n "${UI_TREE:-}" ]; then rm -rf "$ui"; cp -R "$BLOOD_SRC/pkg/ui" "$ui"; fi
sed -i 's#"pkg/ui/app",#"pkg/ui/app", "pkg/ui/android",#' "$to/workspace.blood"
python3 - "$to/app/package.blood" "$here/package.blood" <<'P'
import re, sys
had = open(sys.argv[1]).read(); mine = open(sys.argv[2]).read()
deps = "\n".join(l for l in had.splitlines() if l.strip().startswith("Dep {"))
symbols = re.search(r"symbols: \[(.*?)\]", had, re.S).group(1)
open(sys.argv[1], "w").write(mine.replace("@DEPS@", deps).replace("@SYMBOLS@", symbols))
P
# The look of a phone: Material's sizes, bars and rows, as the Kotlin app has them. It fails here when the screens it changes are others.
patch -d "$to/app" -p1 -s < "$here/phone.patch"
cp "$here/entry.blood" "$to/app/main.blood"; cp "$here/sheet_host.blood" "$to/app/"; cp "$here/phone.blood" "$here/this_os.blood" "$here/sheet.blood" "$to/app/core/"; rm -f "$to/app/core/real_app.blood" "$to/app/core/watched.blood"     # what only the window's loop calls
# The reader of QR codes and PDF417 (reports/packages/zxing.md), without its door for C and its tests.
mkdir -p "$to/app/zxing"; for f in "$root"/blood/pkg_zxing/*.blood; do case $f in */package.blood|*/seam.blood|*_tests.blood) ;; *) cp "$f" "$to/app/zxing/" ;; esac; done
# The shell's name for a running camera holds what macOS gives. A phone has one camera at a time, and it needs no name.
(cd "$root/blood/ui_shell"; sed 's/no_camera/of_the_phone/; /^}/q' camera_tests.blood > "$to/shell/ui_shell/camera_phone.blood"
 sed -n '1,/^pub fn nothing/p' cf_tests.blood > "$to/shell/ui_shell/cf_phone.blood"
 sed -n '1,/^pub fn no_queue/p' wait_tests.blood > "$to/shell/ui_shell/wait_phone.blood")
mkdir -p "$to/app/android" "$to/app/mac"
cp "$ui/ui_host_abi.h" "$ui/ui_host_abi_gen.h" "$ui/ui_clips.h" "$ui/ui_icons.h" "$to/app/"; cp "$ui/mac/ui_types.h" "$to/app/mac/"
cp "$ui/android/AndroidApp.h" "$to/app/android/"; cp -R "$ui/android/host" "$to/app/android/"
cp "$here/uname.c" "$here/phone.c" "$to/app/android/"
# EMULATOR=1: also what an x86-64 emulator needs that translates arm64 code; emulator/f16.py puts it to use in the finished library.
if [ -n "${EMULATOR:-}" ]; then
    cp "$here/emulator/f16.c" "$here/emulator/f16.S" "$to/app/android/"
    sed -i 's#"android/phone.c"\]#"android/phone.c", "android/f16.c", "android/f16.S"]#' "$to/app/package.blood"
fi
