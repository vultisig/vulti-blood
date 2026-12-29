#!/bin/sh
# Exercise the production iOS appearance transition on a recording surface.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d "${1:-$PWD}/ios-theme.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
cd "$tmp"
echo 'Package { name: "app", src: ".", caps: [] }' >package.blood
{
    echo 'namespace app'
    sed -n '/^fn phone_theme</,/^}/p' "$here/../entry.blood"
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
    assert phone_theme(mut s, false, true)
    assert s.shell.core.theme == .Dark && s.window.changes == 1
    assert !phone_theme(mut s, true, true)
    assert phone_theme(mut s, true, false)
    assert s.shell.core.theme == .Light && s.window.changes == 2 && s.marker == 43
}
BLOOD
blood test
