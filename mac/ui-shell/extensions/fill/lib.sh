#!/bin/sh
# The Blood library of the AutoFill extension: `app.fill` (blood/ui_app) behind C.
#   BLOOD_SRC=<clone of vultisig/blood> BLOOD_STD_STORE=<its std> lib.sh <a workspace of its own; it is made anew> mac|stock|arm|stand [script that breaks <workspace>/app ...]
#     mac     on a Mac: <workspace>/libvulti_fill.a and vulti_fill.h
#     stock   the same with two calls more, for stock.m alone: a vault of made-up logins, and its end
#     arm     elsewhere: the same for macos-arm64 as objects, and what a Mac would still have to link; it cannot run
#     stand   for this machine over stand-ins (fill_stand.blood), for fill_test.c
# Of the app it takes the core alone: no window, no toolkit's C and no network is in the library.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(git -C "$here" rev-parse --show-toplevel)
ws=${1:?the workspace to make}; for=${2:?mac, arm or stand}; shift 2
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
case "$(blood --version)" in "blood 0.0.23 "*) ;; *) echo "lib: needs blood 0.0.23" >&2; exit 1 ;; esac
rm -rf "$ws"; mkdir -p "$ws"; ws=$(cd "$ws" && pwd)
"$root/blood/ui_app/workspace.sh" "$ws" > /dev/null
cp "$here/fill_ext.blood" "$ws/app/"
case $for in
    stand) cp "$here/fill_stand.blood" "$here/fill_stock.blood" "$ws/app/" ;;
    mac) cp "$here/fill_mac.blood" "$ws/app/" ;;
    stock|arm) cp "$here/fill_mac.blood" "$here/fill_stock.blood" "$here/fill_stock_mac.blood" "$ws/app/" ;;
    *) echo "lib: $for is not one of the four" >&2; exit 1 ;;
esac
cp -R "$root/blood/ui_keys" "$ws/shell/"; rm -f "$ws/shell/ui_keys/main.blood"
python3 - "$ws" "$for" <<'P'
import re, sys
from pathlib import Path
ws = Path(sys.argv[1])
# What each call has of its system: in the source it is the one word SYSTEM.
system = "std.sys.Host, std.os.Libc, StandIn, ListStandIn" if sys.argv[2] == "stand" else """std.os.Libc, std.sys.SystemFs, std.sys.Random.Live, objc.Runtime, objc.ClassRuntime, objc.BlockSys, objc.DarwinBlockRuntime, objc.DarwinAutoreleasePool,
        ui_shell.cf.Sys, ui_shell.wait.Dispatch, ui_shell.app.Mac, ui_shell.auth.La, ui_shell.notice.Sys, ui_shell.keychain.Sec, ui_shell.keychain.Items.Live, ui_shell.listed.Kit, ui_shell.listed.List.Live,
        ui_keys.Swift, ui_keys.Keys.Live, Clock, Live"""
for f, n in [("fill_ext", 5), ("fill_stock_mac", 2)]:
    f = ws / "app" / (f + ".blood")
    if not f.exists(): continue
    t = f.read_text()
    if t.count("provide { SYSTEM }") != n: sys.exit(f"lib: the calls into the system in {f.name} are not the {n} there were")
    f.write_text(t.replace("provide { SYSTEM }", "provide { " + system + " }"))
# What macOS calls back in the shell's other parts (panels, jobs, the camera): none of it is used here, and it would bring its frameworks with it.
for f in (ws / "shell/ui_shell").glob("*.blood"):
    t = f.read_text(); n = re.sub(r'(?m)^@target\(os: "macos"\)\n@c_fn\(.*\)\n', "", t)
    if n != t: f.write_text(n)
p = ws / "app/package.blood"; t = p.read_text()
n = t.replace('symbols: ["vc_*"', 'symbols: ["vc_*", "vulti_fill_*"').replace('Dep { name: "ui_shell", allow_ffi: true }', 'Dep { name: "ui_shell", allow_ffi: true }\n        Dep { name: "ui_keys", allow_ffi: true, caps: [.Env, .Fs, .Random, .Stdio] }').replace('entry: "app.main"', 'entry: "app.fill_ext"')
if n.count("vulti_fill_*") != 1 or n.count('"ui_keys"') != 1 or n.count('"app.fill_ext"') != 1: sys.exit("lib: the app's package.blood is not as expected")
p.write_text(n)
k = ws / "shell/ui_keys/package.blood"; k.write_text(k.read_text().replace('    entry: "ui_keys.main"\n', ''))
w = ws / "workspace.blood"; w.write_text(w.read_text().replace('"shell/ui_shell"', '"shell/ui_shell", "shell/ui_keys"'))
# A static library carries nobody's frameworks or C: whoever links it names them (../build.sh).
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
for p in "$@"; do sh "$p" "$ws/app"; done
cd "$ws"
if [ "$for" != arm ]; then
    blood build app.fill_ext --release --emit staticlib --rt-prefix vulti_fill --emit-header "$ws/vulti_fill.h" -o "$ws/libvulti_fill.a"
    exit 0
fi
# Only Apple's linker can make the library of a Mac: here it is compiled as a program, and looked at.
python3 "$here/as_program.py"
blood build app.fill_ir.main --release --target macos-arm64 --emit ir -o "$ws/ir"
mkdir obj
for f in ir/*.ll; do clang --target=arm64-apple-macos15.0 -w -c -x ir "$f" -o "obj/$(basename "$f").o"; done
for f in obj/*.o; do llvm-nm "$f"; done > names
awk '$1 == "U" { print $2 }' names | sort -u > wanted; awk 'NF == 3 { print $3 }' names | sort -u > there
for n in vulti_keys_agree SecItemCopyMatching notify_post objc_msgSend; do grep -q "^_$n" wanted || { echo "lib: $n is not used" >&2; exit 1; }; done
echo "$(ls obj | wc -l) objects for arm64 macOS. Left for Apple's linker:"; comm -23 wanted there | tr '\n' ' '; echo
if comm -23 wanted there | grep -E '^_blood_mac_|^_vulti_app|^_ui_shell_|metal|Metal'; then echo "lib: the toolkit or another part of the shell is in it" >&2; exit 1; fi
