#!/bin/sh
# The probe of the app's device keys and disk (probe.blood), in the app's own workspace: it links the one Swift file as the app does.
#   BLOOD_SRC=<clone of vultisig/blood> BLOOD_STD_STORE=<std of the pinned compiler> mac/ui-shell/device/build.sh [output folder]
# On a Mac builds <folder>/device-probe. Elsewhere compiles it for macos-arm64 and lists what a Mac would still have to link; it cannot run there.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(git -C "$here" rev-parse --show-toplevel); out=${1:-$root/target/ui-shell}
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
case "$(blood --version)" in "blood 0.0.27 "*) ;; *) echo "build: needs blood 0.0.27" >&2; exit 1 ;; esac
mkdir -p "$out"; out=$(cd "$out" && pwd); ws=$(mktemp -d "$out/src.XXXXXX"); trap 'rm -rf "$ws"' EXIT
VB_FOR=macos "$root/blood/ui_app/workspace.sh" "$ws" > /dev/null
cp "$here/probe.blood" "$ws/app/"
# One main: the app's own asks for what only a program's main may have.
python3 - "$ws/app" <<'P'
import sys
d = sys.argv[1]
t = open(d + "/main.blood").read(); a = t.index("pub fn main() -> u8 {"); open(d + "/main.blood", "w").write(t[:a] + t[t.index("\n}\n", a) + 3:])
t = open(d + "/package.blood").read(); open(d + "/package.blood", "w").write(t.replace('entry: "app.main"', 'entry: "app.device_probe.main"'))
P
cd "$ws"
if [ "$(uname -s)" = Darwin ]; then blood build app.device_probe.main --release -o "$out/device-probe"; echo "built $out/device-probe"; exit 0; fi
blood build app.device_probe.main --release --target macos-arm64 --emit ir -o "$ws/ir"
mkdir obj
for f in ir/*.ll; do clang --target=arm64-apple-macos15.0 -w -c -x ir "$f" -o "obj/$(basename "$f").o"; done
for f in obj/*.o; do llvm-nm "$f"; done > names
awk '$1 == "U" { print $2 }' names | sort -u > wanted; awk 'NF == 3 { print $3 }' names | sort -u > there
for n in setattrlist vulti_keys_agree vulti_keys_sign SecItemAdd dispatch_async_f; do grep -q "^_$n$" wanted || { echo "build: $n is not used" >&2; exit 1; }; done
echo "$(ls obj | wc -l) objects for arm64 macOS. Left for Apple's linker:"; comm -23 wanted there | tr '\n' ' '; echo
