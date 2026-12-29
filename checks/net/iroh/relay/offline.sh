#!/bin/bash
# Exercise existing iroh 1.7.0 vectors without a relay, login or signer.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../../.." && pwd)
dir=$(mktemp -d "${TMPDIR:-/tmp}/iroh-relay-vectors.XXXXXXXX")
printf 'Offline relay workspace %s\n' "$dir"
src="$root/blood/net/iroh/relay"
cd "$dir"
cp "$src"/{package,frames,url}.blood .
# Select frame/URL tests verbatim. Read the published fixture's 32
# opaque bytes from its existing hex literal instead of deriving them.
sed -n -e '/^namespace /p' -e '/^priv const KEY_42:/p' -e '/^priv const HELLO:/p' \
    -e '/^priv fn unhex(/p' -e '/^priv fn canonical(/p' \
    -e '/^test "relay URLs get /,/^}/p' \
    -e '/^test "frames are the bytes /,/^}/p' \
    -e '/^test "cut-off and unknown frames /,/^}/p' \
    "$src/relay_tests.blood" > vectors_tests.blood
test "$(grep -c '^test ' vectors_tests.blood)" = 3
grep -Fxq '    let id = id_42()' vectors_tests.blood
sed -i 's/^    let id = id_42()$/    let id: [u8; 32] = [0; 32]\n    let _ = std.slice.copy_bytes(mut id, unhex(KEY_42))/' vectors_tests.blood
if grep -Eq 'std\.crypto|id_42|push_login|login_text|std\.sys' vectors_tests.blood; then exit 1; fi
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0 BLOOD_JOBS=1
blood test "$@" </dev/null
