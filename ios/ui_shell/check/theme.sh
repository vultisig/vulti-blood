#!/bin/sh
# Exercise the production iOS appearance transition on a recording surface.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d "${1:-$PWD}/ios-theme.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
# A native event must reach the matching Blood branch. A collision
# with another host event would turn a preference into an input action.
python3 - "$here/.." <<'PYTHON'
import pathlib, re, sys
root = pathlib.Path(sys.argv[1])
main = (root / 'main.m').read_text()
entry = (root / 'entry.blood').read_text()
events = re.search(r'enum \{ (Dark = [^}]+) \};', main).group(1)
pairs = re.findall(r'(\w+) = (\d+)', events)
assert len({value for _, value in pairs}) == len(pairs), 'duplicate iOS event'
for name in ['Dark', 'Light', 'Transparency']:
    assert f'const {name.upper()}: i32 = {dict(pairs)[name]}\n' in entry, name
assert 'DARK | LIGHT | TRANSPARENCY =>' in entry
assert 'UIAccessibilityReduceTransparencyStatusDidChangeNotification' in main
assert 'post:Transparency bytes:nil' in main
PYTHON
cd "$tmp"
echo 'Package { name: "app", src: ".", caps: [] }' >package.blood
{
    echo 'namespace app'
    sed -n '/^fn phone_theme</,/^}/p; /^const DARK:/p; /^const LIGHT:/p; /^const TRANSPARENCY:/p' "$here/../entry.blood"
} >theme.blood
{
    echo 'namespace app.look'
    sed -n '/^pub fn theme(/p' "$here/../../../blood/ui_app/screens/look.blood"
} >look.blood
echo 'namespace ui.tokens
@derive(Copy, Eq) pub enum Theme { Light, Dark }' >tokens.blood
cat >ios.blood <<'BLOOD'
namespace ui.ios
pub struct Core { theme: ui.tokens.Theme = .Light }
pub struct Shell { core: Core = Core {} }
pub struct Window { changes: u64 = 0 }
pub fn Window.invalidate(mut w: Window) { w.changes += 1 }
pub struct Surface<M> { shell: Shell = Shell {}, window: Window = Window {}, marker: M }
BLOOD
cat >theme_tests.blood <<'BLOOD'
namespace app
test "iOS appearance updates the existing view once per change" {
    let s = ui.ios.Surface<u64> { marker: 43 }
    assert phone_theme(mut s, false, DARK)
    assert s.shell.core.theme == .Dark && s.window.changes == 1
    assert !phone_theme(mut s, true, DARK)
    assert phone_theme(mut s, true, LIGHT)
    assert s.shell.core.theme == .Light && s.window.changes == 2 && s.marker == 43
}
test "iOS transparency changes refresh a resting toolbar without a palette change" {
    for dark in [false, true] {
        let s = ui.ios.Surface<u64> { marker: 43 }
        s.shell.core.theme = app.look.theme(dark)
        for i in 1u64..3u64 {
            assert !phone_theme(mut s, dark, TRANSPARENCY)
            assert s.window.changes == i
            assert s.shell.core.theme == app.look.theme(dark) && s.marker == 43
        }
    }
}
BLOOD
blood test
blood test --release
