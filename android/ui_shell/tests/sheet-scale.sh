#!/bin/sh
# Use the staged toolkit's real sp conversion and the shared line metrics.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
ws=$(cd "${1:?folder produced by android/ui_shell/workspace.sh}" && pwd)
d=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/sheet-scale.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
cd "$d"
echo 'Package { name: "app", src: ".", caps: [] }' >package.blood
{
    echo 'namespace app.look'
    sed -n '/^pub const \(TITLE\|BODY\|CALLOUT\|SMALL\):/p; /^pub fn phone_point(/,/^}/p; /^pub fn line_of(/,/^}/p' "$ws/app/screens/look.blood"
} >look.blood
cp "$ws/app/core/this_os.blood" .
{ echo 'namespace app.os'; sed -n '/enum Os /p' "$ws/app/core/os.blood"; } >os.blood
{
    echo 'namespace app.android'
    sed -n '/^pub fn scaled_size(/,/^}/p' "$ws/pkg/ui/android/view.blood"
} >scale.blood
{
    echo 'namespace app.fill'
    echo 'struct Sheet { sizes: SheetSizes = SheetSizes {} }'
    sed -n '/^\/\/\/ Sp values/,/^\/\/\/ The width of the shared sheet/{ /^\/\/\/ The width/!p; }' "$here/../sheet.blood"
    sed -n '/^fn sheet_size(/,$p' "$here/../sheet_scale.blood" | sed 's/ui\.android\./app.android./g'
} >sheet.blood
cat >scale_tests.blood <<'BLOOD'
namespace app.fill

test "sheet uses Android nonlinear sizes and grows above the normal touch heights" {
    let s = Sheet {}
    let curve: [u8; 404] = [0u8; 404]
    assert s.sizes.field_height() == 56.0 && s.sizes.row_height(true) == 72.0 && s.sizes.value_height() == 52.0
    // 10, 12, 13, 15, 17 sp to 20, 24, 26, 28, 30 dp; the small words are 12 on Android
    std.bytes.store_u32_le_slice(mut curve, 40u64, 0x41a00000u32)
    std.bytes.store_u32_le_slice(mut curve, 48u64, 0x41c00000u32)
    std.bytes.store_u32_le_slice(mut curve, 52u64, 0x41d00000u32)
    std.bytes.store_u32_le_slice(mut curve, 60u64, 0x41e00000u32)
    std.bytes.store_u32_le_slice(mut curve, 68u64, 0x41f00000u32)
    assert s.scale_text(curve)
    assert s.sizes.title == 30.0 && s.sizes.action == 28.0 && s.sizes.callout == 24.0
    assert s.sizes.body == 26.0 && s.sizes.small == 24.0
    assert s.sizes.field_height() > 56.0 && s.sizes.row_height(true) > 72.0 && s.sizes.value_height() > 52.0
    assert !s.scale_text(curve)
    std.bytes.store_u32_le_slice(mut curve, 52u64, 0x7fc00000u32)
    assert !s.scale_text(curve) && s.sizes.body == 26.0
}

test "footer controls keep a full touch target at every sp size" {
    for pt in [8.0f32, 13.0, 15.0, 18.0, 28.0, 32.0] {
        let sizes = SheetSizes { action: pt }
        assert app.look.line_of(pt) + 2.0 * sizes.action_pad() >= 48.0
    }
}

test "partial or empty scale never resets the sheet" {
    let s = Sheet {}
    let curve: [u8; 404] = [0u8; 404]
    assert !s.scale_text(curve)
    assert !s.scale_text(curve[0..403])
    assert s.sizes == SheetSizes {}
    std.bytes.store_u32_le_slice(mut curve, 60u64, 0x41700001u32)
    assert sheet_size(curve, 15.0) == 15.0
}
BLOOD
blood test
