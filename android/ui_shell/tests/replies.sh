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
    sed -n '/^pub struct Desk /,/^fn frame_ticket(/{ /^fn frame_ticket(/!p; }; /^fn frame_ticket(/,/^}/p; /^fn ticket_reply(/,/^}/p; /^fn len4(/p; /^fn big(/p; /^fn big4(/p; /^fn lines_of(/p; /^fn reply_head(/,/^}/p; /^fn argb_over_white(/,/^}/p; /^fn pixel_reply(/,/^}/p; /^fn photo_reply(/,/^}/p; /^fn answered(/,/^}/p' "$here/../phone.blood"
    echo '@derive(Copy, Eq)'
    sed -n '/^pub struct PreviewSlot /,/^pub fn placement(/{ /^pub fn placement(/!p; }; /^pub fn placement(/,/^}/p' "$here/../phone.blood"
} > decode.blood
cat > geometry.blood <<'BLOOD'
namespace ui
@derive(Copy, Eq) pub struct Rect { x: f32, y: f32, w: f32, h: f32 }
@derive(Copy, Eq) pub struct CornerRadii { tl: f32 }
BLOOD
cat > surface.blood <<'BLOOD'
namespace ui.engine
@derive(Copy) pub struct SurfacePlacement {
    rect: ui.Rect, radii: ui.CornerRadii, visible: bool, leaving: bool
    clip: ui.Rect = ui.Rect { x: 0.0, y: 0.0, w: 0.0, h: 0.0 }
    alpha: f32 = 1.0
}
BLOOD
cat > picture.blood <<'BLOOD'
namespace ui_shell.picture
pub struct Pixels { width: u64, height: u64, rgba: Vec<u8>, pages: u64 = 0 }
BLOOD
cat > show.blood <<'BLOOD'
namespace ui_shell.show
pub struct Photos { files: Vec<Vec<u8>>, missed: u64 }
BLOOD
shell="$here/../../../blood/ui_shell"
sed -n '1,/^@repr(transparent) pub struct Ref /p; /^pub fn at_address(/p' "$shell/cf.blood" > cf.blood
sed -n '1,/^pub fn numbered(/p' "$shell/wait.blood" > wait.blood
{
    echo 'namespace ui_shell.camera'
    echo '@derive(Copy)'
    sed -n '/^pub struct Running { priv session:/p; /^pub fn Running.numbered(/,/^}/p; /^pub fn Running.number(/p' "$shell/camera.blood"
} > camera.blood
# What a photo is asked of Android by: the picker, a camera, its shutter, and a decoder whose picture a licence's barcode can be read in.
{
    echo 'namespace app'
    echo 'enum Asked { Photos { most: u64, camera: bool = false, shutter: u64 = 0 }, Read { image: Vec<u8>, barcodes: bool } }'
    echo 'fn begin(op: u64, a: [u8], move b: Vec<u8>) -> (u64, u64) { b.zeroize(); (op, if a.is_empty() { 0 } else { len4(a, 4) }) }'
    echo 'fn photo_asked(move j: Asked) -> (u64, u64) { match move j {'
    sed -n '/^        \.Photos { most, camera, shutter } => {/,/^        }/{ s/{ 0 }/{ (0, 0) }/; p; }; /^        \.Read { image, barcodes: true } => /p' "$here/../phone.blood"
    echo '        .Read { .. } => (0, 0)'
    echo '} }'
} > asked.blood
cat > jobs.blood <<'BLOOD'
namespace ui_shell.jobs
pub const BACKUP: str = ".vultibackup"
pub enum Answer {
    Yes
    No
    Cancelled
    Failed
    Taken
    TooLarge { path: str }
    Saved { path: str }
    CheckedSave { path: str, picture: bool, gone: Vec<str> = [] }
    File { path: str, bytes: Vec<u8> }
    Folder { path: str, bookmark: Vec<u8> }
    Text { text: str }
    Bytes { bytes: Vec<u8> }
    Pixels { pixels: ui_shell.picture.Pixels }
    Photos { photos: ui_shell.show.Photos }
    Camera { camera: ui_shell.camera.Running }
}
BLOOD
cp "$here/replies_tests.blood" .
blood test
