#!/bin/sh
# The two helper programs for the Linux app, from blood/helpers: vulti-mcp and vulti-native-host that use the app's own sockets and no variable.
#   helpers.sh OUTPUT-FOLDER       checks and tests that copy, then builds both
#   ARCH=arm64: as in build.sh
#   HELPERS_CHECK=1 ... : stops after the tests
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$here/../..; out=${1:?the folder for the programs}
mkdir -p "$out"; out=$(cd "$out" && pwd); src=$(mktemp -d "$out/src.XXXXXX"); trap 'rm -rf "$src"' EXIT
cp -R "$root/blood/helpers/relay" "$root/blood/helpers/mcp" "$root/blood/helpers/native_host" "$src/"
echo 'Workspace { members: ["relay", "mcp", "native_host"] }' > "$src/workspace.blood"
sed 's/^const IN_THE_APP: bool = false$/const IN_THE_APP: bool = true/' "$here/helpers/place.blood" > "$src/relay/place.blood"
grep -qx 'const IN_THE_APP: bool = true' "$src/relay/place.blood" || { echo "helpers: place.blood is not as expected" >&2; exit 1; }
# Extend only the Linux copy of the helpers' existing single-thread process
# interface. No shell or external setsid command is needed to start the app.
sed -i '/^    priv fn dup2/a\    priv fn setsid() -> i32 = "setsid"\n    priv fn close(fd: i32) -> i32 = "close"' "$src/relay/plain.blood"
sed -i 's/"dup2"/"dup2", "setsid", "close"/' "$src/relay/package.blood"
# Their memory has the passwords that they pass on: no core dump of it, as of the app's.
cp "$here/no_dumps_linux.c" "$src/relay/"
# Nor what a trap says, which has values in it: whoever starts a helper may keep its standard error. That it was a trap its exit code says, 101.
echo '__attribute__((constructor)) static void quiet(void) { vulti_linux_no_journal(); }' >> "$src/relay/no_dumps_linux.c"
sed -i 's/ffi: Ffi { symbols: \[/ffi: Ffi { linux: Link { c_sources: ["no_dumps_linux.c"] }, symbols: [/' "$src/relay/package.blood"
grep -q 'no_dumps_linux.c' "$src/relay/package.blood" || { echo "helpers: relay/package.blood is not as expected" >&2; exit 1; }
# Where the app is: beside the helper (place.blood), not around it as in a Mac's bundle.
sed -i 's/^pub fn enclosing_app(/fn bundle_around(/; s/\benclosing_app(/bundle_around(/' "$src"/relay/app.blood "$src"/relay/*_tests.blood
grep -q '^fn bundle_around(' "$src/relay/app.blood" || { echo "helpers: app.blood is not as expected" >&2; exit 1; }
cd "$src"; (unset BLOOD_CC; blood check; blood test)     # On this machine, whatever it builds for.
[ -z "${HELPERS_CHECK:-}" ] || exit 0
target=; [ "${ARCH:-amd64}" != arm64 ] || target="--target linux-arm64"
vb_root=$root; . "$root/release/lib.sh"
if vb_release; then cat "$root/blood/ui_app/in_release/no_switches.c" >> "$src/relay/no_dumps_linux.c"; fi
# Small rather than fast: they pass messages on.
blood build mcp.main $target --release ${VB_PACKAGED:+--strip-blame} --opt z -o "$out/vulti-mcp"
blood build native_host.main $target --release ${VB_PACKAGED:+--strip-blame} --opt z -o "$out/vulti-native-host"
