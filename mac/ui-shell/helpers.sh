#!/bin/sh
# The two helper programs for the app, from blood/helpers: vulti-mcp and vulti-native-host that use the app's own socket and
# no variable (blood/helpers/relay/place.blood). For mac/ui-shell/bundle.sh --helper.
#   mac/ui-shell/helpers.sh [--folder "Vulti Blood Probe"] [output folder]
# --folder: the app's folder in Application Support; it must begin with Vulti Blood, which is the default.
# Elsewhere than on a Mac: checks and tests that copy, and stops there.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); folder="Vulti Blood" out=$root/target/ui-shell/helpers
while [ $# -gt 0 ]; do
    case "$1" in --folder) folder=${2:?}; shift 2 ;; --*) echo "helpers: unknown option $1" >&2; exit 1 ;; *) out=$1; shift ;; esac
done
if [ "${VB_KIND:-test}" = release ]; then [ "$folder" = "$("$here/own-name.sh" NAME)" ] || { echo "helpers: a release build's folder is $("$here/own-name.sh" NAME)" >&2; exit 1; }
else case "$folder" in "Vulti Blood"|"Vulti Blood "*|"Vulti Upgrade Test") ;; *) echo "helpers: the folder must begin with Vulti Blood" >&2; exit 1 ;; esac; fi
case "$folder" in *[!A-Za-z0-9\ ]*) echo "helpers: only letters, digits and spaces" >&2; exit 1 ;; esac
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
"$root/scripts/compiler.sh" helpers
mkdir -p "$out"; out=$(cd "$out" && pwd); src=$(mktemp -d "$out/src.XXXXXX"); trap 'rm -rf "$src"' EXIT
cp -R "$root/blood/helpers/relay" "$root/blood/helpers/mcp" "$root/blood/helpers/native_host" "$src/"
echo 'Workspace { members: ["relay", "mcp", "native_host"] }' > "$src/workspace.blood"
p=$src/relay/place.blood
sed -e 's/^const IN_THE_APP: bool = false$/const IN_THE_APP: bool = true/' -e "s/^const APP_FOLDER: str = \"Vulti Blood\"\$/const APP_FOLDER: str = \"$folder\"/" \
    "$root/blood/helpers/relay/place.blood" > "$p"
grep -qx 'const IN_THE_APP: bool = true' "$p" && grep -qx "const APP_FOLDER: str = \"$folder\"" "$p" || { echo "helpers: place.blood is not as expected" >&2; exit 1; }
cd "$src" && blood check
[ "$folder" != "Vulti Blood" ] || blood test
if [ "$(uname -s)" != Darwin ] && [ -z "${HELPERS_HERE:-}" ]; then echo "checked for the folder $folder; the programs need a Mac"; exit 0; fi
vb_root=$root; . "$root/release/lib.sh"
# No crash file, and nothing of a trap on standard error (decision 63).
cp "$here/no_dumps_apple.c" "$src/relay/"; c='"no_dumps_apple.c"'
if vb_release; then
    cp "$root/blood/ui_app/in_release/no_switches.c" "$src/relay/"; c="$c, \"no_switches.c\""
fi
sed -i.was "s/ffi: Ffi { symbols: \[/ffi: Ffi { macos: Link { c_sources: [$c] }, symbols: [/" "$src/relay/package.blood"; rm "$src/relay/package.blood.was"
grep -q 'no_dumps_apple.c' "$src/relay/package.blood" || vb_die "relay/package.blood is not as expected"
# Small rather than fast: they pass messages on, and are in the bundle for that alone (reports/ui/shell-size-start.md).
# The last link is link/clang's; the compiler's own back end stays the usual one.
export BLOOD_RELEASE_CC=libllvm BLOOD_CC="$here/link/clang" BLOOD_DIRECT_LD=0
blood build mcp.main --release ${VB_PACKAGED:+--strip-blame} --opt z --lto full -o "$out/vulti-mcp"
blood build native_host.main --release ${VB_PACKAGED:+--strip-blame} --opt z --lto full -o "$out/vulti-native-host"
echo "built $out/vulti-mcp and $out/vulti-native-host for the folder $folder"
