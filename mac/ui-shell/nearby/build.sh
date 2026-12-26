#!/bin/sh
# blood/net/nearby_apple, the system's Bonjour behind `nearby.Nearby`: checks it, runs its tests, and
#   on a Mac builds <folder>/nearby-probe;
#   on Linux runs that program over dns_sd.c, a stand-in for Apple's library, and compiles it for macos-arm64.
#   mac/ui-shell/nearby/build.sh [output folder]        Blood 0.0.23 on PATH; nothing is downloaded
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../../.." && pwd); out=${1:-$root/target/ui-shell}
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
mkdir -p "$out"; out=$(cd "$out" && pwd); w=$(mktemp -d "$out/nearby.XXXXXX"); trap 'rm -rf "$w" "$w.cache"' EXIT
export BLOOD_CACHE_DIR="$w.cache"
cp -R "$root/blood/net/nearby" "$root/blood/net/nearby_apple" "$w/"
echo 'Workspace { members: ["nearby", "nearby_apple"] }' > "$w/workspace.blood"
cd "$w" && blood check nearby_apple && blood test nearby_apple | tail -1
if [ "$(uname -s)" = Darwin ]; then
    blood build nearby_apple.probe.main --release -o "$out/nearby-probe"
    echo "built $out/nearby-probe"
    exit 0
fi
blood build nearby_apple.probe.main --release --target macos-arm64 --emit ir -o "$w/ir"
for f in "$w"/ir/*.ll; do clang --target=arm64-apple-macos15.0 -w -c -x ir "$f" -o "$f.o"; done
echo "$(ls "$w"/ir/*.o | wc -l) objects for arm64 macOS. Of dns_sd.h they want:"
for f in "$w"/ir/*.o; do llvm-nm "$f"; done | awk '$1 == "U" && $2 ~ /DNSService/ { print $2 }' | sort -u | tr '\n' ' '; echo
# The same program with the callbacks run for real.
sed -i '/@target(os: "macos")/d' nearby_apple/*.blood
sed -i 's/    ffi: Ffi {/    ffi: Ffi { linux: Link { c_sources: ["dns_sd.c"] }, /' nearby_apple/package.blood
cp "$here/dns_sd.c" nearby_apple/
blood build nearby_apple.probe.main --release -o "$w/probe"
"$w/probe" "Blood é" 47823 1 _x._tcp > "$w/said"; cat "$w/said"
bad=0
want() { grep -qx -- "$1" "$w/said" || { echo "WRONG: not said: $1"; bad=1; }; }
want "up Blood é"; want "found Blood é txt 7 at 127.0.0.1:47823 \[fe80::1%7\]:47823"
! grep -q "still there\|no handle\|failed" "$w/said" || bad=1
"$w/probe" x 1 1 _denied._tcp | grep -qx "failed -65570" || { echo "WRONG: a refusal is not told"; bad=1; }
exit $bad
