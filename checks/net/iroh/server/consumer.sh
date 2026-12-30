#!/bin/bash
# Called from stream/run.sh in its isolated test directory. Compile
# only the app declarations used by the open-frame test.
set -eu
root=$1
if [ "${2:-}" != --packages ]; then test -f server/qr_tests.blood; fi
mkdir app key_shares
sed -n '
/^namespace app.link$/p
/^pub service Link {/,/^}/p
/^fn bad(/,/^pub fn Out.text(/p
/^pub struct In {/,/^pub fn read(/ { /^pub fn read(/!p; }
/^pub fn read(/,/^}/p
/^fn In.at(/p
/^pub fn In.t(/p
/^pub fn In.maybe(/,/^}/p
/^pub struct Channel /p
/^pub fn Channel.send_open(/,/^}/p
/^fn closed(/p
/^fn Channel.lost(/p
/^pub fn Channel.turned(/p
' "$root/blood/ui_app/core/link.blood" >app/link.blood
sed -n '/^namespace app.call$/p; /^pub struct Fault /p; /^pub const MALFORMED:/p; /^pub const OTHER:/p' "$root/blood/ui_app/core/call.blood" >app/call.blood
if grep -E 'mac[.]|secure_session|app[.]call[.]bytes' app/*.blood; then exit 1; fi
sed 's/^namespace shares.sjson$/namespace key_shares.sjson/' "$root/blood/shares/sjson.blood" >key_shares/sjson.blood
echo 'Package { name: "key_shares", caps: [] }' >key_shares/package.blood
echo 'Package { name: "app", caps: [], deps: [Dep { name: "key_shares", source: .Path { path: "../key_shares" }, caps: [] }] }' >app/package.blood
if [ "${2:-}" = --packages ]; then exit 0; fi
bash "$root/checks/net/iroh/server/inbox.sh" "$root"
cp "$root/checks/net/iroh/server/consumer_tests.blood" server/
sed -i '/^    deps:/i\    test_deps: [Dep { name: "app", source: .Path { path: "../app" }, caps: [] }]' server/package.blood
sed -i 's/"server"/"server", "app", "key_shares"/' workspace.blood
