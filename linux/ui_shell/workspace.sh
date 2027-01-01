#!/bin/sh
# workspace.sh FOLDER      blood/ui_app's workspace, made the Linux app: the Linux files in the places where the Mac's go (blood/ui_app/on_mac), and the
# desktop's services beside them. blood/ui_app itself is not changed. Needs what blood/ui_app/workspace.sh needs: BLOOD_SRC, a clone of vultisig/blood with
# vulti/ui-linux (UI_REV names the commit; UI_TREE=1 takes the toolkit as it lies there), and BLOOD_STD_STORE, its own std.
# VB_LINUX_TPM=1 takes the TPM for this device's keys (keys_linux.blood): for tests alone until that has been read.
# Its TLS package remains the app's unaudited one. Keep it off outside test builds. No network is used during assembly.
set -eu
here=$(cd "$(dirname "$0")" && pwd) to=${1:?the folder to make}; root=$here/../..
# Select this host's services before gathering the shared toolkit dependencies.
: "${BLOOD_SRC:?a local copy of the fork}"
services=pkg/ui/linux/system_linux.inc
if [ -n "${UI_TREE:-}" ]; then
    UI_REV=HEAD
    test -f "$BLOOD_SRC/$services" || { echo "UI_TREE lacks linux services" >&2; exit 1; }
else
    if [ -z "${UI_REV:-}" ]; then
        # The .25 desktop backends use the split UI packages. Keep .23's
        # toolkit for the earlier compiler and honor explicit revisions.
        UI_REV=027f9d954aa46ae1d4b598279e7c45c3db557631
        case "$(BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 blood --version)" in
            'blood 0.0.25 '*) UI_REV=bb982646c28e786eddab15b2a7151a4b93958813 ;;
            'blood 0.0.27 '*) UI_REV=7877893dc797fd17790989e0188a7ae305290cde ;;
        esac
    fi
    UI_REV=$(git -C "$BLOOD_SRC" rev-parse --verify "$UI_REV^{commit}")
    git -C "$BLOOD_SRC" cat-file -e "$UI_REV:$services" 2>/dev/null || { echo "UI_REV $UI_REV lacks linux services" >&2; exit 1; }
fi
export UI_REV
if [ "${VB_LINUX_TPM:-0}" = 1 ] && [ "${VB_KIND:-test}" = release ]; then echo "VB_LINUX_TPM=1 is for a test build: nobody has read those keys yet (reports/linux/tpm.md)" >&2; exit 1; fi
VB_FOR=linux sh "$root/blood/ui_app/workspace.sh" "$to"; to=$(cd "$to" && pwd)
if [ -n "${UI_TREE:-}" ]; then
    rm -rf "$to/pkg/ui"
    cp -R "$BLOOD_SRC/pkg/ui" "$to/pkg/ui"
    if ! grep -q 'fn Cmds.tap_origin' "$to/pkg/ui/app.blood"; then
        patch -s -d "$to/pkg/ui" -p1 < "$root/blood/ui_app/origin.patch"
    fi
fi
# A release has none of the switches of the toolkit's tests and measurements; build.sh looks for them in the program.
if [ "${VB_KIND:-test}" = release ]; then sh "$to/pkg/ui/release.sh" set "$to/pkg/ui"; fi
# What the shared files still lack, sent to those who own them; one that is there already is left out.
apply() { # PATCH FOLDER STRIP
    if patch -s -f --dry-run -d "$2" "-p$3" < "$1" > /dev/null 2>&1; then patch -s -d "$2" "-p$3" < "$1"
    elif patch -s -f -R --dry-run -d "$2" "-p$3" < "$1" > /dev/null 2>&1; then echo "$1 is there already"
    else echo "$1 does not fit" >&2; exit 1; fi
}
for p in "$here"/patches/ui_shell-*.patch; do apply "$p" "$to/shell/ui_shell" 3; done
apply "$here/patches/app-camera-preview.patch" "$to/app" 3
rm -rf "$to/linux"; mkdir "$to/linux"; cp -R "$here/dbus" "$to/linux/dbus"; cp -R "$here/shell" "$to/linux/linux_shell"
sed -i 's#"app"\] }#"linux/dbus", "linux/linux_shell", "app"] }#' "$to/workspace.blood"
cp "$here"/on_linux/*.blood "$to/app/core/"
cp "$root"/desktop/ui_shell/*.blood "$to/app/core/"
cp "$here/camera_linux.c" "$here/ending_linux.c" "$here/no_dumps_linux.c" "$here/pdf_linux.c" "$to/app/"
# Older Linux toolkits label Wayland windows from their titles only.
if ! grep -q '^uint64_t blood_linux_set_app_id(' "$to/pkg/ui/linux/wayland_linux.c"; then
    sed -i '/priv fn set_app_id(.*blood_linux_set_app_id/d; /Look.set_app_id(/d' "$to/app/core/watched.blood"
fi
# Older ones can't start Firefox with a page of its own.
if ! grep -q '^uint64_t blood_linux_open_in_firefox(' "$to/pkg/ui/linux/shell_linux.c"; then
    sed -i '/priv fn firefox(.*blood_linux_open_in_firefox/d; s/ && Opener.firefox(std.bytes.of_str(url)) == 1/ \&\& false/' "$to/app/core/host_linux.blood"
fi
# Older ones do not tell that nobody sees the window.
if ! grep -q '^uint64_t blood_linux_out_of_sight(' "$to/pkg/ui/linux/system_linux.inc"; then
    sed -i '/priv fn out_of_sight(.*blood_linux_out_of_sight/d; s/yes(Opener.out_of_sight() == 1)/.No/' "$to/app/core/host_linux.blood"
fi
# Older ones ask for less motion of any kind where the processor draws, and have no word of their own for it.
if ! grep -q '^uint64_t blood_linux_drawn_by_cpu(' "$to/pkg/ui/linux/system_linux.inc"; then
    sed -i '/priv fn drawn_by_cpu(.*blood_linux_drawn_by_cpu/d; s/yes(Opener.drawn_by_cpu() == 1)/.No/' "$to/app/core/host_linux.blood"
fi
# Earlier Linux hosts support text alone. Keep their paste path without linking a missing function.
if grep -q '^uint64_t blood_linux_clipboard_image(' "$to/pkg/ui/linux/shell_linux.c"; then
    cp "$here/clipboard_linux.blood" "$to/app/core/"
elif grep -q '^uint64_t blood_linux_clipboard_png(' "$to/pkg/ui/linux/shell_linux.c"; then
    cp "$here/clipboard_linux.blood" "$to/app/core/"
    sed -i 's/blood_linux_clipboard_image/blood_linux_clipboard_png/' "$to/app/core/host_linux.blood"
else
    sed -i '/priv fn pasted_image(.*blood_linux_clipboard_image/d' "$to/app/core/host_linux.blood"
    printf '%s\n' 'namespace app.host_linux' 'fn pasted_picture(_window: u64) -> app.host.Said { .No }' > "$to/app/core/clipboard_linux.blood"
fi
# The app's own package and permission to ask for a thread and start a program.
python3 - "$to/app/package.blood" "$to/app/main.blood" <<'P'
import sys
p = sys.argv[1]; t = open(p).read()
def put(a, b):
    global t
    assert t.count(a) == 1, a
    t = t.replace(a, b)
put('caps: [.Random, .Clock, .Stdio, .Fs, .Env, .Scheduler, .Net]', 'caps: [.Random, .Clock, .Stdio, .Fs, .Env, .Scheduler, .Net, .Process]')
put('        Dep { name: "ui_shell", allow_ffi: true }\n', '        Dep { name: "ui_shell", allow_ffi: true }\n        Dep { name: "dbus", caps: [.Net, .Clock, .Env, .Scheduler], allow_ffi: true }\n'
    '        Dep { name: "linux_shell", caps: [.Net, .Clock, .Env, .Fs, .Scheduler, .Process, .Stdio, .Random], allow_ffi: true }\n')
put('symbols: ["vc_*", ', 'linux: Link { c_sources: ["camera_linux.c", "ending_linux.c", "no_dumps_linux.c", "pdf_linux.c"] }, symbols: ["vc_*", "vulti_camera_*", "vulti_pdf_*", "vulti_linux_no_journal", "vulti_linux_hear_ending", "vulti_linux_ending", "vulti_linux_end_by", "blood_linux_set_look", "blood_linux_set_app_id", "blood_linux_out_of_sight", "blood_linux_drawn_by_cpu", "blood_linux_set_symbols", "blood_linux_open_with_desktop", "blood_linux_open_in_firefox", "blood_linux_clipboard_image", "blood_linux_clipboard_png", "blood_linux_started_again", "open", "read", "write", "close", "getsockopt", "socket", "bind", "getuid", "statx", "renameat2", ')
open(p, "w").write(t)
# The desktop is asked over a socket: the two functions on the way from `main` to the window hand the network on.
import re
p = sys.argv[2]; t = open(p).read()
for f in ("beside", "go"):
    t, n = re.subn(r"(?m)^(fn " + f + r"\(.*needs \{ )", r"\1std.sys.Net, std.sys.Dns, std.sys.TlsRoots, ", t); assert n == 1, f
# The layer of this system's answers calls the toolkit's opener, a function in C, and the keys' the kernel's: Blood 0.0.27 wants such handed on from `main`, beside the other that is.
C, O = "app.leave.C, ", "app.leave.C, app.host_linux.Opener, app.tpm_linux.Device, app.pdf_linux.Tool, "
for q in (p, p.replace("main.blood", "core/by_words.blood"), p.replace("main.blood", "core/real_app.blood")):
    # A release build has no driver for the tests, and nothing to hand on there (blood/ui_app/in_release).
    if q.endswith("by_words.blood") and open(q.replace("app/core/by_words.blood", "kind")).read().strip() == "release": assert C not in open(q).read(); continue
    w = t if q == p else open(q).read(); assert C in w, q
    if q == p: t = w.replace(C, O)
    else: open(q, "w").write(w.replace(C, O))
put('if a.is_empty() { return provide', 'if a.is_empty() || (a.len() == 1 && (a[0] == "--remind" || a[0].lower().starts_with("otpauth:"))) { return provide')
open(p, "w").write(t)
P
if [ "${VB_LINUX_TPM:-0}" = 1 ]; then
    grep -q '^pub const TPM: bool = false$' "$to/app/core/keys_linux.blood" || { echo "keys_linux.blood is not as expected" >&2; exit 1; }
    sed -i 's/^pub const TPM: bool = false$/pub const TPM: bool = true/' "$to/app/core/keys_linux.blood"
fi
# The web by the relays' own TLS (web_linux.blood).
sed -i 's#^        Dep { name: "dbus", #        Dep { name: "secure", caps: [.Fs], allow_ffi: true }\n        Dep { name: "tls", caps: [.Fs], allow_ffi: true }\n        Dep { name: "relaymap", allow_ffi: true }\n&#' "$to/app/package.blood"
grep -q 'name: "secure"' "$to/app/package.blood" || { echo "app/package.blood is not as expected" >&2; exit 1; }
