#!/bin/sh
# The app and AutoFill's rules as one library, and the app's program over it.
#   BLOOD_SRC=… BLOOD_STD_STORE=… build.sh <new folder> mac|linux|ir
#     mac    on a Mac: libvulti_blood.dylib, vulti-app (needs it in ../Frameworks) and vulti_fill.h, for ../plugins.sh and bundle.sh
#     linux  the same over the stand-ins of mac/ui-shell/extensions/fill, and fill-test and walk-app: to be run by hand (reports/ext/report.md)
#     A library does not see its program's arguments, on neither: this app reads them from VULTI_ARGS, parted by tabs, where main.c lays them
#     ir     elsewhere than on a Mac: the Mac's sources compiled for arm64 up to Apple's linker
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(git -C "$here" rev-parse --show-toplevel); fill=$root/mac/ui-shell/extensions/fill
out=${1:?a new folder}; for=${2:?mac, linux or ir}
[ ! -e "$out" ] || { echo "one: $out is there already" >&2; exit 1; }
mkdir -p "$out"; out=$(cd "$out" && pwd); ws=$out/ws
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
vb_root=$root; . "$root/release/lib.sh"
if vb_release; then vb_compiler; else case "$(blood --version)" in "blood 0.0.23 "*) ;; *) echo "one: needs blood 0.0.23" >&2; exit 1 ;; esac; fi
case $for in linux) ;; *) export VB_FOR=macos ;; esac
"$root/blood/ui_app/workspace.sh" "$ws" > /dev/null
cp "$fill/fill_ext.blood" "$here/one.blood" "$ws/app/"
if [ $for = linux ]; then cp "$fill/fill_stand.blood" "$fill/fill_stock.blood" "$ws/app/"; else cp "$fill/fill_mac.blood" "$ws/app/"; fi
python3 -I - "$ws/app" "$fill/lib.sh" "$for" <<'P'
import re, sys
from pathlib import Path
kind = (Path(sys.argv[1]).parent / "kind").read_text().strip()
app, lib, which = Path(sys.argv[1]), Path(sys.argv[2]).read_text(), sys.argv[3]
# What each of AutoFill's calls has of its system, as lib.sh has it for its own library.
stand, mac = re.search(r'system = "(.*?)" if sys\.argv\[2\] == "stand" else """(.*?)"""', lib, re.S).groups()
f = app / "fill_ext.blood"; t = f.read_text()
if t.count("provide { SYSTEM }") != 5: sys.exit("one: the calls into the system are not the 5 there were")
f.write_text(t.replace("provide { SYSTEM }", "provide { " + (stand if which == "linux" else mac) + " }"))
f = app / "package.blood"; t = f.read_text(); n = t.replace('symbols: ["vc_*"', 'symbols: ["vc_*", "vulti_fill_*", "vulti_app_main"')
if n == t: sys.exit("one: the app's package.blood is not as expected")
f.write_text(n)
if which in ("linux", "mac"):
    f = app / "main.blood"; t = f.read_text(); old = "        let a = std.os.args()\n"
    if t.count(old) != 1: sys.exit("one: the app's main is not as expected")
    # A release build takes no words, and has no variable for them: main.c starts nothing when there are any.
    if kind == "release": f.write_text(t.replace(old, "        let a: Vec<str> = []\n"))
    else: f.write_text(t.replace(old, '        let a: Vec<str> = []\n        for x in (std.sys.Env.var("VULTI_ARGS") ?? "").split("\\t") { if !x.is_empty() { a.push(x.clone()) } }\n'))
P
cd "$ws"
case $for in
ir) blood build app.main --release --target macos-arm64 --emit ir -o "$out/ir"
    grep -lq 'vulti_fill_open' "$out"/ir/*.ll && grep -hq 'define.*vulti_app_main' "$out"/ir/*.ll && echo "one: compiled for arm64 macOS, the app's main and AutoFill's calls in it; not linked" ;;
mac) # What ships has no tests' driver (mac/ui-shell/keys/no_driver.c).
    # A release build's by_words.blood (in_release/) has no door to it.
    vb_release || python3 -I - app/core/by_words.blood <<'P'
import sys
p = sys.argv[1]; t = open(p).read(); mark = '\n@target(os: "macos")\n@c_fn("vulti_app_driver")\n'
if t.count(mark) != 1 or not t[t.index(mark):].count("\n}\n") == 1 or not t.endswith("\n}\n"): sys.exit("one: by_words.blood is not as expected")
open(p, "w").write(t[:t.index(mark)])
P
    # The object of app.sh, with the class that keeps the display on while two devices are paired: nothing calls it by name, so it is given to the linker itself.
    xcrun clang -Oz -target arm64-apple-macos15.0 -fobjc-arc $(vb_cflags) -c "$root/mac/ui-shell/keys/Awake.m" -o "$ws/no_driver.o"
    export BLOOD_CC="$root/mac/ui-shell/link/clang" BLOOD_DIRECT_LD=0 VB_LIBRARY_WITH="$ws/no_driver.o"
    blood build app.one --release --emit cdylib --rt-prefix vulti_fill --emit-header "$out/vulti_fill.h" -o "$out/libvulti_blood.dylib"
    install_name_tool -id @rpath/libvulti_blood.dylib "$out/libvulti_blood.dylib"
    xcrun clang -arch arm64 -mmacosx-version-min=15.0 -Oz $(vb_cflags) "$here/main.c" "$out/libvulti_blood.dylib" -Wl,-rpath,@executable_path/../Frameworks -Wl,-dead_strip -o "$out/vulti-app"
    ls -l "$out/libvulti_blood.dylib" "$out/vulti-app" ;;
linux) blood build app.one --release --emit cdylib --rt-prefix vulti_fill --emit-header "$out/vulti_fill.h" -o "$out/libvulti_blood.so"
    # Each with the path it was linked by, beside it.
    clang -Oz "$here/main.c" "$out/libvulti_blood.so" -Wl,-rpath,'$ORIGIN' -Wl,-s -o "$out/walk-app-program"
    printf '#!/bin/sh\n# The arguments, for a library.\nIFS="$(printf "\\t")"; VULTI_ARGS="$*" exec "$(dirname "$0")/walk-app-program"\n' > "$out/walk-app"; chmod +x "$out/walk-app"
    clang -Wall -Wextra -Werror -O1 -I "$out" "$fill/fill_test.c" "$out/libvulti_blood.so" -Wl,-rpath,'$ORIGIN' -lm -lpthread -ldl -o "$out/fill-test"
    ls -l "$out/libvulti_blood.so" "$out/walk-app-program" ;;
*) echo "one: $for is not one of the three" >&2; exit 1 ;;
esac
