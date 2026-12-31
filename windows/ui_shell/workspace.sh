#!/bin/bash
# workspace.sh FOLDER      blood/ui_app's workspace, made the Windows app's: the same screens and core, with what only Windows has in place of the stand-ins.
# Needs what blood/ui_app/workspace.sh needs (BLOOD_SRC, BLOOD_STD_STORE). UI_REV: the toolkit's commit; UI_TREE=1: the checkout as it lies there.
set -eu
here=$(cd "$(dirname "$0")" && pwd) to=${1:?the folder to make}; root=$(cd "$here/../.." && pwd)
# Select this host's services before gathering the shared toolkit dependencies.
: "${BLOOD_SRC:?a local copy of the fork}"
services=pkg/ui/win/system_win.inc
if [ -n "${UI_TREE:-}" ]; then
    UI_REV=HEAD
    test -f "$BLOOD_SRC/$services" || { echo "UI_TREE lacks windows services" >&2; exit 1; }
else
    if [ -z "${UI_REV:-}" ]; then
        # The .25 desktop backends use the split UI packages. Keep .23's
        # toolkit for the earlier compiler and honor explicit revisions.
        UI_REV=8dce7591522532dcca8d48fdf7be5f4c1a06170b
        case "$(BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 blood --version)" in
            'blood 0.0.25 '*) UI_REV=65f5328b18ca099d9223bd291f5f4a16e6881a64 ;;
            'blood 0.0.27 '*) UI_REV=$(sed -n 's/^BLOOD_UI=//p' "$root/release/pins") ;;
        esac
    fi
    UI_REV=$(git -C "$BLOOD_SRC" rev-parse --verify "$UI_REV^{commit}")
    git -C "$BLOOD_SRC" cat-file -e "$UI_REV:$services" 2>/dev/null || { echo "UI_REV $UI_REV lacks windows services" >&2; exit 1; }
fi
export UI_REV
VB_FOR=windows "$root/blood/ui_app/workspace.sh" "$to" >&2; to=$(cd "$to" && pwd)
if [ -n "${UI_TREE:-}" ]; then
    rm -rf "$to/pkg/ui"
    cp -R "$BLOOD_SRC/pkg/ui" "$to/pkg/ui"
    if ! grep -q 'fn Cmds.tap_origin' "$to/pkg/ui/app.blood"; then
        patch -s -d "$to/pkg/ui" -p1 < "$root/blood/ui_app/origin.patch"
    fi
fi
# Join, Paste, Take Photo and the desktop shortcuts now come from the shared workspace.
cp "$here"/*.blood "$to/app/core/"
# The build switch (release/lib.sh, blood/ui_app/workspace.sh): a release build has in_release's files in the place of this folder's of the same name.
vb_root=$root; . "$root/release/lib.sh"
if vb_release; then for f in "$here"/in_release/*.blood; do test -f "$to/app/core/$(basename "$f")" || vb_die "$f stands in no file's place"; cp "$f" "$to/app/core/"; done; fi
cp "$root"/desktop/ui_shell/*.blood "$to/app/core/"
# The toolkit for 0.0.23 reads no picture smaller than it is: there one of 50 megapixels and more stays shut, as it did. From 0.0.27 on all have it.
if ! grep -rq 'fn decode_reduced_secret' "$to/pkg/image"; then
    sed -i -e 's/image\.decode_reduced_secret(bytes, .*, true)?/image.decode(bytes, image.Caps.default())?/' -e 's/image\.resize_secret(/image.resize(/' "$to/app/core/decode_desktop.blood"
    if grep -q '_secret(' "$to/app/core/decode_desktop.blood"; then echo "decode_desktop.blood calls what this toolkit has not" >&2; exit 1; fi
fi
# Three calls of POSIX in core/ that std has not on Windows (win.blood says what stands in; reports/windows/plan.md asks core/'s owner for a seam).
sed -i 's/std\.os\.save_atomic(/app.win.save_atomic(/g; s/std\.os\.rmdir(/app.win.rmdir(/g; s/if mode != 384 { std\.os\.fchmod(fd\.borrow()\.raw_fd(), mode)? }; /let _ = mode; /' "$to"/app/core/*.blood
# app.win's writes by the files' own service, which this one caller does not hold.
sed -i '/^pub fn write_in(/s/needs { std\.os\.Libc }/needs { std.sys.Fs, std.os.Libc }/' "$to/app/core/filer.blood"
# A file's time of creation is evened out with its others: it is the moment of its last save here.
python3 - "$to/app/core/device.blood" <<'P'
import sys
p = sys.argv[1]; t = open(p).read()
for a, b in [('        let at = std.sys.FileTime.At { value: std.time.Timestamp { ns: newest } }\n', ''), ('let _ = try std.sys.Fs.set_times("$root/$n", at, at)', 'app.win.one_time("$root/$n", newest)')]:
    if t.count(a) != 1: sys.exit("core/device.blood's one_time is not as it was")
    t = t.replace(a, b)
open(p, "w").write(t)
P
if grep -nE 'std\.os\.(save_atomic|rmdir|fchmod)\(' "$to"/app/core/*.blood | grep -v '//' >&2; then echo "a call that Windows has not is left" >&2; exit 1; fi
cp "$here"/shell/*.blood "$to/shell/ui_shell/"
# Not here: the shared test of the bell, which asks a pipe by poll (ours is an event of the kernel's), and the root of Apple's probe, which is no program of Windows'.
rm "$to/shell/ui_shell/bell_tests.blood"
python3 - "$to/shell/ui_shell" <<'P'
import re, sys
for f, what in [("main.blood", r"(?ms)^pub fn main\(\).*?^}\n"), ("package.blood", r"(?m)^    entry: \"ui_shell\.main\"\n")]:
    p = f"{sys.argv[1]}/{f}"; t = open(p).read(); t, n = re.subn(what, "", t)
    if n != 1: sys.exit(f"{f}: the root of Apple's probe is not there as it was")
    open(p, "w").write(t)
P
# Only Windows supplies indexed PDF rendering for the desktop inline preview.
patch -s -F0 -d "$to" -p1 < "$here/patches/pdf.patch"
# A camera is a number here (camera_win.blood); the Mac's is made of handles whose parts no other file may make.
cat >> "$to/shell/ui_shell/wait.blood" <<'E'
pub fn numbered(n: u64) -> (Semaphore, Queue) { (Semaphore { raw: n }, Queue { raw: n }) }
E
cat >> "$to/shell/ui_shell/camera.blood" <<'E'
/// `n` is not 0.
pub fn Running.numbered(n: u64) -> Option<Running> { let r = ui_shell.cf.at_address(n)?; let (s, q) = ui_shell.wait.numbered(n); .Some(Running { session: r, output: r, delegate: r, box: n, frames: q, came: s, noted: s }) }
pub fn Running.number(r: Running) -> u64 { r.box }
E
# The names of Windows that these files call.
for p in "$to/app/package.blood" "$to/shell/ui_shell/package.blood"; do sed -i '0,/symbols: \[/s//symbols: ["vw_*", "vd_*", "vs_*", "vp_*", "vk_*", "GetLastError", "ShowWindow", "SetForegroundWindow", "IsIconic", "CreateEventW", "SetEvent", "ResetEvent", "WaitForSingleObject", /' "$p"; done
# A bell is an event of the kernel's here, which Blood's code reaches by a service of its own; on the other systems it is a file of std.os.Libc's. So whoever
# holds that one is given this one beside it.
python3 - "$to" <<'P'
import re, sys
from pathlib import Path
for d in ["app", "shell/ui_shell"]:
    for f in Path(sys.argv[1], d).rglob("*.blood"):
        t = f.read_text()
        # Where it is given out, its layer over Windows' own calls; where it is asked for, its name.
        n = re.sub(r"(\bprovide \{[^{}]*?)\bstd\.os\.Libc\b(?!\.|, ui_shell\.bell)", r"\1std.os.Libc, ui_shell.bell.Kernel, ui_shell.bell.Live", t)
        # std.sys.Host gives that one out with all the rest, and says no name of it.
        n = re.sub(r"(\bprovide \{(?![^{}]*ui_shell\.bell)[^{}]*?)\bstd\.sys\.Host\b", r"\1std.sys.Host, ui_shell.bell.Kernel, ui_shell.bell.Live", n)
        n = re.sub(r"\bstd\.os\.Libc\b(?!\.|, ui_shell\.bell)", "std.os.Libc, ui_shell.bell.Events", n)
        if n != t: f.write_text(n)
P
# C beside it: two names of the core's.
mkdir -p "$to/app/win"; cp "$here"/c/*.c "$to/app/win/"
python3 - "$to/app/package.blood" <<'P'
import sys
p = sys.argv[1]; t = open(p).read(); at = t.rindex("] }")
open(p, "w").write(t[:at] + '], windows: Link { c_sources: ["win/posix.c", "win/hypotf.c", "win/system.c", "win/times.c", "win/no_dumps.c", "win/keys.c", "win/door.c", "win/shared.c", "win/pictures.c", "win/camera.c", "win/wifi.c"], libs: ["bcryptprimitives", "user32", "ole32", "shell32", "shlwapi", "secur32", "wtsapi32", "uuid", "ncrypt", "bcrypt", "crypt32", "runtimeobject", "ws2_32", "netapi32", "windowscodecs", "propsys", "winhttp", "shcore", "mfuuid"], ld_flags: ["-Wl,/SUBSYSTEM:WINDOWS"] } }' + t[at + 3:])
P
