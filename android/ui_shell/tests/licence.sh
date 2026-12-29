#!/bin/sh
# Use the handset's scan callbacks, worker arms and Blood ZXing with synthetic pixels.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
ws=${1:?assembled Android workspace}
ws=$(cd "$ws" && pwd)
tmp=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/licence.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
cd "$tmp"
mkdir app
cp -R "$ws/blood/pkg_zxing" zxing
echo 'Workspace { members: ["zxing", "app"] }' > workspace.blood
echo 'Package { name: "app", src: ".", deps: [Dep { name: "zxing", allow_ffi: true }] }' > app/package.blood
cp "$ws/app/screens/licence.blood" "$here/licence_tests.blood" app/
sed '/^pub enum Photo /,$d' "$ws/shell/ui_shell/picture.blood" > app/picture.blood
{
    echo 'namespace app'
    sed -n '/^const QR:/,/^test /{ /^test /!p; }' zxing/zxing_tests.blood
    sed -n '/^@derive(Copy, Eq) pub enum Scan /p; /^fn App.scan_wanted(/p; /^fn scanned(/,/^}/p' "$ws/app/screens/scan.blood" | sed 's/ needs { app.host.Host }//'
    echo 'fn decoder(move j: Request) -> u64 { match move j {'
    sed -n '/^        \.Read { image, barcodes: true } => /p' "$ws/app/core/phone.blood"
    echo '        .Read { image, .. } => { let b = move image; b.zeroize(); 0 }'
    echo '} }'
} > app/scanned.blood
{
    echo 'namespace app.items'
    echo 'pub enum Job {'
    sed -n '/^    ReadLicence {/p' "$ws/app/groups/items.blood"
    echo '}'
    echo 'pub enum Answer {'
    sed -n '/^    LicenceRead {/p' "$ws/app/groups/items.blood"
    echo '}'
    echo 'pub fn run(move j: Job) -> Answer { match move j {'
    sed -n '/^        \.ReadLicence {/p' "$ws/app/groups/items.blood"
    echo '} }'
    echo 'pub fn done(mut s: app.App, move a: Answer) { match move a {'
    sed -n '/^        \.LicenceRead { turn, read } =>/p' "$ws/app/groups/items.blood"
    echo '} }'
    echo 'pub fn drop_answer(move a: Answer) { match move a {'
    sed -n '/^        \.LicenceRead { read, .. } =>/p' "$ws/app/groups/items.blood"
    echo '} }'
} > app/worker.blood
cat >app/jobs.blood <<'BLOOD'
namespace ui_shell.jobs
pub enum Answer {
    Pixels { pixels: ui_shell.picture.Pixels }
    Read { read: ui_shell.picture.Read }
    Bytes { bytes: Vec<u8> }
    No
}
BLOOD
cat >app/host.blood <<'BLOOD'
namespace app.host
pub fn wipe(move a: ui_shell.jobs.Answer) {
    match move a {
        .Pixels { pixels } => { let p = move pixels; p.wipe() }
        .Read { read } => { let r = move read; r.wipe() }
        .Bytes { bytes } => { let b = move bytes; b.zeroize() }
        .No => ()
    }
}
BLOOD
echo 'namespace vault.text
pub fn of_bytes(b: [u8]) -> Option<str> { .None }' >app/vault.blood
blood test app
