#!/bin/sh
# Check the actual Android reply decoder with synthetic payloads.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
tmp=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/reply.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
echo 'Package { name: "app", src: ".", caps: [] }' > package.blood
{
    echo 'namespace app'
    sed -n '/^fn len4(/p; /^fn reply_head(/,/^}/p; /^fn argb_over_white(/,/^}/p; /^fn pixel_reply(/,/^}/p; /^fn photo_reply(/,/^}/p; /^fn answered(/,/^}/p' "$here/../phone.blood"
} > decode.blood
cat > picture.blood <<'BLOOD'
namespace ui_shell.picture
pub struct Pixels { width: u64, height: u64, rgba: Vec<u8> }
BLOOD
cat > show.blood <<'BLOOD'
namespace ui_shell.show
pub struct Photos { files: Vec<Vec<u8>>, missed: u64 }
BLOOD
cat > camera.blood <<'BLOOD'
namespace ui_shell.camera
pub fn of_the_phone() -> u64 { 7 }
BLOOD
cat > jobs.blood <<'BLOOD'
namespace ui_shell.jobs
pub enum Answer {
    Yes
    No
    Cancelled
    Failed
    TooLarge { path: str }
    Saved { path: str }
    File { path: str, bytes: Vec<u8> }
    Folder { path: str, bookmark: Vec<u8> }
    Text { text: str }
    Bytes { bytes: Vec<u8> }
    Pixels { pixels: ui_shell.picture.Pixels }
    Photos { photos: ui_shell.show.Photos }
    Camera { camera: u64 }
}
BLOOD
cp "$here/replies_tests.blood" .
blood test
