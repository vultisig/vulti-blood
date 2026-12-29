#!/bin/sh
# Check the exact AutoFill panel bounds and scroll identities with synthetic
# keyboard, split-screen, phone and tablet viewports. No device required.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
d=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/sheet-layout.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
cd "$d"
echo 'Package { name: "app", src: ".", caps: [] }' >package.blood
{
    echo 'namespace app.fill'
    sed -n '/^@derive(Eq) pub enum Step /p; /^@derive(Copy) struct SheetPanel /p; /^fn SheetPanel.stack(/p; /^fn sheet_panel(/,/^}/p; /^fn Sheet.scroll_key(/,/^}/p' "$here/../sheet.blood"
    echo 'struct Sheet { step: Step }'
} >layout.blood
cat >layout_tests.blood <<'BLOOD'
namespace app.fill
test "AutoFill stays within the remaining area above the keyboard or split divider" {
    for w in [180.0f32, 240.0, 320.0, 360.0, 400.0, 768.0, 1024.0] {
        for h in [96.0f32, 160.0, 320.0, 600.0, 900.0] {
            let .Some(p) = sheet_panel(w, h) else { assert false; return }
            assert p.width <= 470.0 && p.width <= w && p.height < h
            assert p.room >= 120.0 && p.pad > 0.0
            if !p.stack(false) { assert p.room >= 248.0 }
            if !p.stack(true) { assert p.room >= 376.0 }
            if w <= 320.0 { assert p.stack(false) && p.stack(true) }
            if w >= 768.0 { assert p.width == 470.0 && !p.stack(true) }
        }
    }
    assert sheet_panel(320.0, 0.0).is_none()
    assert sheet_panel(-1.0, 720.0).is_none()
}

test "scroll offsets never carry from login results to a confirmation" {
    let search = Sheet { step: .Search }
    let confirm = Sheet { step: .Check { site: "test.example" } }
    let found = Sheet { step: .Found }
    assert search.scroll_key() != confirm.scroll_key()
    assert found.scroll_key() != confirm.scroll_key()
    assert confirm.scroll_key() == "check"
}
BLOOD
blood test
