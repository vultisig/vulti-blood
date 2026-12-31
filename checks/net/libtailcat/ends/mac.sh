#!/bin/sh
# mac.sh OUT: on a Mac, whether the addresses told by the kernel's table are getifaddrs' (mac/main.blood). Needs `blood` alone, and no network. Prints no address.
set -eu
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"; out=$(cd "$1" && pwd)
"$here/../../tailcat/stage.sh" "$out/ws"
mkdir -p "$out/ws/checks/net/libtailcat/ends/mac"; cp "$here"/mac/*.blood "$out/ws/checks/net/libtailcat/ends/mac/"
cp "$here/inside.blood" "$out/ws/blood/net/libtailcat/"; sed -i.was 's/^shareable extern service AddressesC/pub &/' "$out/ws/blood/net/libtailcat/interfaces.blood"
sed -i.was 's#"blood/net/\*"#"blood/net/*", "checks/net/libtailcat/ends/mac"#' "$out/ws/workspace.blood"
rm "$out/ws/workspace.blood.was" "$out/ws/blood/net/libtailcat/interfaces.blood.was"
[ "${BLOOD_OFFLINE:-0}" = 1 ] || (cd "$out/ws" && blood pkg fetch)
cd "$out/ws" && BLOOD_CACHE_DIR=${BLOOD_CACHE_DIR:-$out/cache} blood --db "$out/db" build ends_mac.main --release ${TARGET:+--target $TARGET --emit ir} -o "$out/ends"
[ -n "${TARGET:-}" ] || "$out/ends"
