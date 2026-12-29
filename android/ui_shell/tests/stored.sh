#!/bin/sh
# Exercise exactly the file cases shared by the phone, AutoFill and test host.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
src=$here/../../../blood/ui_app/core/host.blood
tmp=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/stored.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
cd "$tmp"
echo 'Package { name: "app", src: ".", caps: [], test_caps: [.Fs], ffi: Ffi { symbols: [] } }' > package.blood
{
    echo 'namespace app.host'
    sed -n '/^pub enum Now {/,/^}/p; /^pub enum Said /p; /^pub fn Said.text(/p; /^pub fn stored(/,/^}/p' "$src"
} > host.blood
echo 'namespace ui_shell.camera
pub struct Running {}' > camera.blood
cp "$here/stored_tests.blood" .
blood test
