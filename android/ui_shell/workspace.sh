#!/bin/sh
# workspace.sh FOLDER      blood/ui_app's workspace, made the Android app: another entry, and the toolkit's Android side.
# Needs what blood/ui_app/workspace.sh needs (BLOOD_SRC, BLOOD_STD_STORE). BLOOD_SRC must have vulti/ui-android's changes; UI_REV names the commit,
# or UI_TREE=1 takes the checkout as it lies there.
set -eu
here=$(cd "$(dirname "$0")" && pwd) to=${1:?the folder to make}; root=$here/../..
vb_root=$root; . "$root/release/lib.sh"
# A release build is of commits alone, and for phones alone.
if vb_release; then for v in UI_TREE EMULATOR TEST_KEYS TEST_BROWSER; do eval "[ -z \"\${$v:-}\" ]" || vb_die "$v is a test's: a release build takes none"; done; fi
. "$here/toolkit.sh"
# BSD sed requires a suffix. BSD patch rejects some exact hunks that
# have context only at the end. Apply these overlays with Git on macOS.
edit() { sed -i.was "$1" "$2" && rm "$2.was"; }
overlay() {
    if [ "$(uname -s)" = Darwin ]; then
        (cd "$1" && GIT_CEILING_DIRECTORIES="$(dirname "$PWD")" git apply --unidiff-zero -p1 "$2")
    else
        patch -d "$1" -p1 -s -F0 < "$2"
    fi
}
VB_FOR=android "$root/blood/ui_app/workspace.sh" "$to"; to=$(cd "$to" && pwd); ui=$to/pkg/ui
if [ -n "${UI_TREE:-}" ]; then
    rm -rf "$ui"
    cp -R "$BLOOD_SRC/pkg/ui" "$ui"
    if ! grep -q 'fn Cmds.tap_origin' "$ui/app.blood"; then
        patch -s -d "$ui" -p1 < "$root/blood/ui_app/origin.patch"
    fi
fi
edit 's#"pkg/ui/app",#"pkg/ui/app", "pkg/ui/android",#' "$to/workspace.blood"
# From 0.0.27 on the Android toolkit's tests read XML.
if grep -Fq 'Dep { name: "xml" }' "$ui/android/package.blood"; then
    git -C "$BLOOD_SRC" archive "$UI_REV" pkg/xml | tar -xf - -C "$to"
    edit 's#"pkg/ui/android",#"pkg/ui/android", "pkg/xml",#' "$to/workspace.blood"
fi
python3 - "$to/app/package.blood" "$here/package.blood" <<'P'
import re, sys
had = open(sys.argv[1]).read(); mine = open(sys.argv[2]).read()
deps = "\n".join(l for l in had.splitlines() if l.strip().startswith("Dep {"))
symbols = re.search(r"symbols: \[(.*?)\]", had, re.S).group(1)
open(sys.argv[1], "w").write(mine.replace("@DEPS@", deps).replace("@SYMBOLS@", symbols))
P
# Shared screens with Android layout, touch targets and Back (decision 61).
patch -d "$to/app" -p1 -s < "$here/phone.patch"
overlay "$to/app" "$here/preview.patch"
overlay "$to/app" "$here/preview-crawl.patch"
overlay "$to/app" "$here/scan-paste.patch"
overlay "$to/app" "$here/licence.patch"
cp "$here/preview.blood" "$here/paste.blood" "$here/licence.blood" "$to/app/screens/"
# Keep the desktop menu and bundle language tests when replacing main. Their
# declarations stay in a test file, outside Android's library.
{ echo 'namespace app'
  sed -n '/^@derive.*pub enum Win /p; /^const LEAST_[WH]: /p; /^fn main_window_kind(/,/^}/p; /^fn words()/,/^}/p; /^fn menus(/,/^}/p' "$to/app/main.blood"
} > "$to/app/tests/desktop_main_tests.blood"
cp "$here/entry.blood" "$to/app/main.blood"; cp "$here/sheet_host.blood" "$here/reader.blood" "$to/app/"; cp "$here/phone.blood" "$here/tests_road.blood" "$here/this_os.blood" "$here/sheet.blood" "$here/sheet_scale.blood" "$here/passkeys.blood" "$to/app/core/"; rm -f "$to/app/core/real_app.blood" "$to/app/core/by_words.blood" "$to/app/core/watched.blood"     # what only the window's loop calls
# The phone opens its way itself (phone.blood), without iroh.
grep -q '^pub const HAS_IROH: bool = true$' "$to/app/core/open_road.blood"
edit 's/^pub const HAS_IROH: bool = true$/pub const HAS_IROH: bool = false/' "$to/app/core/open_road.blood"
# The scaled sheet controls apply after the other shared screen overlays.
overlay "$to/app" "$here/sheet-actions.patch"
# Android carries its own request ticket, never a macOS address.
overlay "$to" "$here/page.patch"
overlay "$to" "$here/photo.patch"
overlay "$to/app" "$here/file-actions.patch"
overlay "$to/app" "$here/file-menu.patch"
overlay "$to/app" "$here/folder-actions.patch"
overlay "$to/app" "$here/item-camera.patch"
cp "$here/item_camera.blood" "$here/photo.blood" "$here/file_actions.blood" "$to/app/screens/"
cp "$here/tests/phone_actions_tests.blood" "$to/app/tests/"
shell=$to/shell/ui_shell
edit '/^pub struct Running { priv session:/s/ }$/, priv phone_ticket: u64 = 0 }/' "$shell/camera.blood"
grep -q 'priv phone_ticket: u64' "$shell/camera.blood"
cp "$here/camera_phone.blood" "$shell/"
# These files contain only the inert handles used by the camera. Give them
# ordinary names in this workspace so builds and checks see one copy each.
mv "$shell/cf_tests.blood" "$shell/cf_phone.blood"
mv "$shell/wait_tests.blood" "$shell/wait_phone.blood"
mkdir -p "$to/app/android" "$to/app/mac"
cp "$ui/ui_host_abi.h" "$ui/ui_host_abi_gen.h" "$ui/ui_clips.h" "$ui/ui_icons.h" "$to/app/"; cp "$ui/mac/ui_types.h" "$to/app/mac/"
cp "$ui/android/AndroidApp.h" "$to/app/android/"; cp -R "$ui/android/host" "$to/app/android/"
cp "$here/phone.c" "$to/app/android/"
if [ "${VB_KIND:-test}" = release ]; then cat "$to/app/no_switches.c" >> "$to/app/android/phone.c"; fi
# EMULATOR=1: also what an x86-64 emulator needs that translates arm64 code; emulator/f16.py puts it to use in the finished library.
if [ "${EMULATOR:-0}" = 1 ]; then
    cp "$here/uname.c" "$here/emulator/f16.c" "$here/emulator/f16.S" "$to/app/android/"
    edit 's#"android/phone.c"\]#"android/phone.c", "android/uname.c", "android/f16.c", "android/f16.S"]#' "$to/app/package.blood"
fi
# The build switch (release/lib.sh), as blood/ui_app/workspace.sh has it: in a release build this folder's in_release files lie over the phone's of the same
# name, with no test's door behind them, and the C beside them is compiled with VB_RELEASE.
if vb_release; then
    for f in "$here"/in_release/*.blood; do test -f "$to/app/core/$(basename "$f")"; cp "$f" "$to/app/core/"; done
    edit 's#c_flags: \["-std=c23", "-DBLOOD_ANDROID_VIEW"\]#c_flags: ["-std=c23", "-DBLOOD_ANDROID_VIEW", "-DVB_RELEASE"]#' "$to/app/package.blood"
    grep -q '"-DVB_RELEASE"' "$to/app/package.blood"
fi
