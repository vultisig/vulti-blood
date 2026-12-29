#!/bin/sh
# Exercise the actual Android no-road provider with no filesystem or network grants.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
core=$here/../../../blood/ui_app/core
entry=$here/../entry.blood
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/android-offline.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
cd "$d"
if grep -F 'app.link.Shelf(' "$entry"; then echo 'Android must never open a fixture shelf' >&2; exit 1; fi
grep -Fq 'else { provide { app.link.Real(k.way[0],' "$entry"
echo 'Package { name: "app", src: ".", caps: [] }' >package.blood
{ echo 'namespace app.link'; sed -n '/^pub service Link {/,/^}/p' "$core/link.blood"; } >link.blood
cp "$core/offline.blood" "$core/offline_tests.blood" .
cat >phone_tests.blood <<'BLOOD'
namespace app

test "Android no-road branch cannot deliver a frame or become a peer" {
BLOOD
sed -n 's/^ *if k.way.is_empty() { \(provide { app.link.Offline(.*) }\) { hear(.*) } }$/    \1 {/p' "$entry" >>phone_tests.blood
grep -Fq 'provide { app.link.Offline(' phone_tests.blood
cat >>phone_tests.blood <<'BLOOD'
        assert app.link.Link.name().is_empty()
        assert !app.link.Link.send("synthetic", true, 0, [1])
        assert app.link.Link.next("synthetic", false, 0).is_none()
        assert app.link.Link.over("synthetic") && app.link.Link.not_found("synthetic")
        assert app.link.Link.met().is_none()
    }
}
BLOOD
blood test
