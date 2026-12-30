#!/bin/sh
# Headless UIKit event path with the actual Blood Surface and router.
# The synthetic button advertises the same action as the app's list rows.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
assembled=$(cd "${1:?assembled iOS workspace}" && pwd)
d=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/phone-hold.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir "$d/app"
cp -R "$assembled/pkg" "$d/"
cp "$here"/../hold*.blood "$here/hold_router_tests.blood" "$d/app/"
echo 'Workspace { members: ["pkg/color", "pkg/gpu", "pkg/motion", "pkg/abi", "pkg/ui", "pkg/ui/app", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "pkg/verify", "app"] }' >"$d/workspace.blood"
echo 'Package { name: "app", caps: [], deps: [Dep { name: "ui", allow_ffi: true }, Dep { name: "ui.tokens" }] }' >"$d/app/package.blood"
{
    sed -n '/^namespace app.os/p; /pub enum Os {/p; /^pub fn Os.phone(/p; /^pub fn Os.desktop(/p' "$here/../../../blood/ui_app/core/os.blood"
    echo 'namespace app'
    sed -n '/pub enum RowOf {/p; /^fn App.row_site(/,/^}/p; /^fn App.row_owner(/,/^}/p; /^fn App.phone_hold(/,/^}/p; /^fn App.row_menu_blocked(/,/^}/p' "$here/../../../blood/ui_app/screens/d_rowmenu.blood"
    sed -n '/^fn App.top_inset(/p' "$here/../../../blood/ui_app/own_keys.blood"
    sed -n '/^fn entry_press(/p; /^fn list_press(/,/^}/p; /^fn App.position_menu(/,/^}/p; /^fn App.row_accessible(/,/^}/p' "$here/../../../blood/ui_app/screens/list.blood"
    sed -n '/^pub fn phone_edges</,/^}/p; /^fn row_available(/,/^}/p; /^fn row_held(/,/^}/p; /^fn phone_input(/,/^}/p' "$here/../entry.blood"
    echo 'fn step(mut d: Phone, ev: ui.engine.HostEvent) { phone_input(mut d, ev, []) }'
} >"$d/app/router.blood"
cd "$d"
blood test app
blood test app --release
