#!/bin/sh
# lib.sh NEWFOLDER sim|device|stand|ir      the iPhone's Blood library: the app's (ios/ui_shell) and its two extensions', AutoFill's (mac/ui-shell/extensions/fill) and
# sheet.blood, behind C, in one, so that the core is in the app once. `stand` and `ir` are the extensions' calls alone.
#   BLOOD_SRC=<clone of vultisig/blood> BLOOD_STD_STORE=<std of the pinned compiler>
#     sim, device   NEWFOLDER/libvulti_fill.a and its calls in vulti_fill.h (BloodApp.h is the same), for build.sh. NEWFOLDER/ws: the phone's own workspace, with the extensions' calls beside
#     stand         for this machine over fill_stand.blood, for the tests of check/
#     ir            anywhere: compiled for the iPhone up to Apple's linker, and which names are left for it
# The app's name and ids are those of ios/ui_shell/workspace.sh, by the same patches: VB_APP_PATCHES=<a folder of N-app-*.patch> for others, as there. No window, no toolkit's C, no network is in it.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); fill=$root/mac/ui-shell/extensions/fill
out=${1:?a new folder}; for=${2:?sim, device, stand or ir}; shift 2
[ ! -e "$out" ] || { echo "lib: $out is there already" >&2; exit 1; }
mkdir -p "$out"; out=$(cd "$out" && pwd); ws=$out/ws
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
# The host and extensions share release/names.py. Extra patches are optional.
set -- "$@" --
for p in ${VB_APP_PATCHES:+"$VB_APP_PATCHES"/[0-9]*-app-*.patch}; do
    [ -f "$p" ] || continue
    sed 's#\([ab]\)/blood/ui_app/#\1/#g' "$p" > "$out/$(basename "$p")"; set -- "$@" "$out/$(basename "$p")"
done
# The breaking scripts stand before the --, the patches after it.
breaks=; while [ "$1" != -- ]; do breaks="$breaks $1"; shift; done; shift
one=; case $for in sim|device) one=yes ;; esac
if [ -n "$one" ]; then
    # The app's workspace, with its own patches (VB_APP_PATCHES) and, for a device, Apple's keys.
    [ "$for" = device ] && VB_ENCLAVE=1 || VB_ENCLAVE=0
    export VB_ENCLAVE; "$root/ios/ui_shell/workspace.sh" "$ws" > /dev/null
else
    VB_FOR=ios "$root/blood/ui_app/workspace.sh" "$ws" "$@" > /dev/null
    cp "$root/ios/ui_shell/this_os.blood" "$ws/app/core/"
fi
cp "$fill/fill_ext.blood" "$here/sheet.blood" "$here/sheet_ext.blood" "$ws/app/"
if [ "$for" = stand ]; then cp "$fill/fill_stand.blood" "$fill/fill_stock.blood" "$ws/app/"; else cp "$fill/fill_mac.blood" "$ws/app/"; fi
rm -rf "$ws/app/tests"
python3 -I - "$ws" "$fill/lib.sh" "$for" <<'P'
import re, sys
from pathlib import Path
ws, lib, which = Path(sys.argv[1]), Path(sys.argv[2]).read_text(), sys.argv[3]
def change(f, was, now, n=1):
    t = f.read_text()
    if t.count(was) != n: sys.exit(f"lib: {was!r} is not {n} times in {f.name}")
    f.write_text(t.replace(was, now))
stand, apple = re.search(r'system = "(.*?)" if sys\.argv\[2\] == "stand" else """(.*?)"""', lib, re.S).groups()
for f, n in [("fill_ext", 7), ("sheet_ext", 6)]: change(ws / f"app/{f}.blood", "provide { SYSTEM }", "provide { " + (stand if which == "stand" else apple) + " }", n)
# The iPhone's words and order.
change(ws / "app/fill_ext.blood", "app.fill.panel(p.flow)", "app.fill.phone_panel(p.flow)")
if which in ("sim", "device"):
    # Beside the app: its constants stay as they are, and the extensions' calls take the phone's shared service, where the Mac's take the Mac's.
    change(ws / "app/fill_mac.blood", "app.own_name.SHARED.clone()", "app.own_name.PHONE_SHARED.clone()")
    if not re.search(r'(?m)^pub const PHONE_SHARED: str = ".+"$', (ws / "app/core/own_name.blood").read_text()): sys.exit("lib: no PHONE_SHARED in own_name.blood")
    change(ws / "app/package.blood", 'symbols: ["vc_*"', 'symbols: ["vc_*", "vulti_fill_*", "vulti_sheet_*"')
    if (ws / "app/package.blood").read_text().count('"ui_keys"') != 1: sys.exit("lib: the app has no ui_keys")
    sys.exit(0)
own = ws / "app/core/own_name.blood"; t = own.read_text()
if m := re.search(r'^pub const PHONE_SHARED: str = "(.*)"$', t, re.M): own.write_text(re.sub(r'(?m)^pub const SHARED: str = ".*"$', f'pub const SHARED: str = "{m[1]}"', t))
# What Apple calls back in the shell's other parts, and those that name what iOS has not.
for f in (ws / "shell/ui_shell").glob("*.blood"):
    t = f.read_text(); n = re.sub(r'(?m)^@target\(os: "macos"\)\n@c_fn\(.*\)\n', "", t)
    if n != t: f.write_text(n)
p = ws / "app/package.blood"
change(p, 'symbols: ["vc_*"', 'symbols: ["vc_*", "vulti_fill_*", "vulti_sheet_*"')
change(p, 'entry: "app.main"', 'entry: "app.fill_ext"')
if p.read_text().count('"ui_keys"') != 1: change(p, 'Dep { name: "ui_shell"', 'Dep { name: "ui_keys", allow_ffi: true }\n        Dep { name: "ui_shell"')
for f in ws.rglob("package.blood"):
    t = n = f.read_text()
    while m := re.search(r"\n[ \t]*(macos|linux|windows|ios|android)\s*:\s*Link\s*\{", n):
        depth, i = 0, m.end() - 1
        while True:
            depth += {"{": 1, "}": -1}.get(n[i], 0)
            if depth == 0: break
            i += 1
        n = n[:m.start()] + n[i + 1:]
    if n != t: f.write_text(n)
P
for p in $breaks; do sh "$p" "$ws/app"; done
cd "$ws"
case $for in
    sim) t=ios-sim-arm64 ;; device) t=ios-arm64 ;; stand) t= ;;
    ir) t=ios-arm64 ;;
    *) echo "lib: $for is not one of the four" >&2; exit 1 ;;
esac
if [ -n "$one" ]; then
    # What the host in Objective-C asks of the runtime it asks by Blood's own names (BloodView.m), so there is no --rt-prefix.
    blood build app --release --target $t --emit staticlib --emit-header "$out/BloodApp.h" -o "$out/libvulti_fill.a"
    cp "$out/BloodApp.h" "$out/vulti_fill.h"; exit 0
fi
if [ "$for" = stand ]; then
    blood build app.fill_ext --release ${OPT:+--opt "$OPT"} --emit staticlib --rt-prefix vulti_fill --emit-header "$out/vulti_fill.h" -o "$out/libvulti_fill.a"
    exit 0
fi
# Only Apple's linker can make the library: here its parts are compiled, and looked at. It is asked where Apple's SDK is, and takes nothing out of it.
mkdir "$out/no-sdk"; BLOOD_IOS_SDK=$out/no-sdk blood build app.fill_ext --release --target $t --emit staticlib,ir -o "$out/ir"
n=0; for f in "$out"/ir/*.ll; do clang --target=arm64-apple-ios17.4 -w -c -x ir "$f" -o "$f.o"; n=$((n + 1)); done
for f in "$out"/ir/*.o; do llvm-nm "$f"; done > "$out/names"
for c in $(sed -n 's/^@export("\(.*\)").*/\1/p' "$ws/app/fill_ext.blood" "$ws/app/sheet_ext.blood"); do grep -q " T _$c\$" "$out/names" || { echo "lib: $c is not in it" >&2; exit 1; }; done
awk '$1 == "U" { print $2 }' "$out/names" | sort -u > "$out/wanted"; awk 'NF == 3 { print $3 }' "$out/names" | sort -u > "$out/there"
echo "$n objects for arm64 iOS, with all of the calls in them; not linked. Left for Apple's linker:"; comm -23 "$out/wanted" "$out/there" | tr '\n' ' '; echo
if comm -23 "$out/wanted" "$out/there" | grep -E '_(SecCode|SecStaticCode|SecRequirement|IOPM|IOService|proc_pid|NSApplication|NSWorkspace)|^_blood_mac_|^_ui_shell_|[mM]etal'; then echo "lib: that is macOS's, the toolkit's or another part of the shell" >&2; exit 1; fi
