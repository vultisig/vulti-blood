#!/bin/sh
# Check attachment and the two effect factories with synthetic selector lookup and allocation.
# No platform library, window, renderer or real user data is involved.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
out=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/apple-glass.XXXXXXXX")
trap 'rm -rf "$out"' EXIT
mkdir "$out/mock"
cd "$out/mock"
echo 'Package { name: "mock", src: ".", caps: [] }' > package.blood
cp "$here/material_tests.blood" "$here/pages_tests.blood" .
# Use the actual page variants without importing the app or platform services.
ui="$here/../../blood/ui_app"
{
    echo 'namespace mock.system'
    sed -n '/^@derive(Eq) pub enum Paper /p' "$ui/screens/d_docs.blood"
    sed -n '/^@derive(Eq) pub enum Page /p' "$ui/groups/system.blood"
    for group in sharing items; do
        echo "namespace mock.$group"
        sed -n '/^@derive(Eq) pub enum Page /,/^}/p' "$ui/groups/$group.blood"
    done
    echo 'namespace mock'
    sed -n '/^@derive(Eq) pub enum Page /,/^}/p' "$ui/state.blood" | sed 's/app\./mock./g'
    sed -n '/^fn has_page_bar(/,/^}/p' "$ui/on_mac/native_bar.blood"
} > pages.blood
# Replace the runtime handles and C string literals at the binding boundary.
{
    cat "$here/fake.blood"
    sed -n '/^fn fit_again(/,/^}/p; /^fn phone_capsule(/,/^}/p; /^fn phone_shape(/,/^}/p; /^fn smooth(/,/^}/p; /^fn mac_transparency(/,/^}/p; /^fn mac_material(/,/^}/p; /^fn phone_effect(/,/^}/p; /^fn attached(/,/^}/p' "$here/../../blood/apple_glass/views.blood" |
        sed 's/{ Kit, objc.Runtime }/{ Kit }/g; s/objc.Runtime\./Kit./g; s/(c"/("/g; s/, c"/, "/g; s/objc.CgRect/Frame/g'
} > api.blood
{
    cat "$here/slots_tests.blood"
    sed -n '/^fn attached(/,/^}/p; /^fn clear(/,/^}/p; /^fn base_key(/,/^}/p; /^fn reuse(/,/^}/p' "$here/../../blood/apple_glass/views.blood" |
        sed 's/{ Kit, objc.Runtime }/{ Kit }/g; s/objc.Runtime\./Kit./g; s/objc.ObjcSel/str/g; s/(c"/("/g'
} > slots_tests.blood
blood test
blood test --release
