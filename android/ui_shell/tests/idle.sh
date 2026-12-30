#!/bin/sh
# Exercise the shell against the selected Android event ABI without JNI.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$here/../../..
. "$here/../toolkit.sh"
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
tmp=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/idle.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
ui=$BLOOD_SRC/pkg/ui
if [ -z "${UI_TREE:-}" ]; then
    git -C "$BLOOD_SRC" archive "$UI_REV" pkg/ui/window/core.blood pkg/ui/gpu/abi.blood \
        pkg/ui/android/view.blood pkg/ui/android/editor.blood pkg/ui/android/access.blood | tar -xf - -C "$tmp"
    ui=$tmp/pkg/ui
fi
cd "$tmp"
mkdir app ui
echo 'Workspace { members: ["app", "ui"] }' > workspace.blood
echo 'Package { name: "app", src: ".", deps: [Dep { name: "ui" }] }' > app/package.blood
echo 'Package { name: "ui", src: "." }' > ui/package.blood
{
    echo 'namespace ui.engine'
    sed -n '/^pub const A11Y_ACT_PRESS:/p; /^pub const A11Y_ACT_SHOW_MENU:/p; /^pub const BLUR_POINTER:/p; /^pub fn a11y_event_id(/,/^}/p' "$ui/window/core.blood"
    sed -n '/^pub const EV_.*: u32 = [0-9]/p; /^pub const WHEEL_.*: u32 = [0-9]/p' "$ui/window/core.blood"
    echo '@derive(Copy)'
    sed -n '/^pub struct HostEvent {/,/^}/p' "$ui/gpu/abi.blood"
} > ui/engine.blood
{
    echo 'namespace ui.android'
    sed -n '/^pub fn scaled_size(/,/^}/p' "$ui/android/view.blood"
    sed -n '/^pub const TYPING_TEXT:/p' "$ui/android/view.blood"
    sed -n '/^pub const EV_.*: u32 = [0-9]/p' "$ui/android/view.blood" "$ui/android/editor.blood" "$ui/android/access.blood"
} > ui/android.blood
{
    echo 'namespace app'
    sed -n '/^@derive(Copy, Eq) enum Presence /p; /^fn person_input(/,/^}/p; /^fn phone_touch_focus(/,/^}/p; /^fn phone_release_focus(/,/^}/p' "$here/../entry.blood"
    sed -n '/^@derive(Copy) struct Finger /p; /^@derive(Copy) struct Had /p' "$here/../entry.blood"
    sed -n '/^fn row_action(/,/^}/p; /^fn finger_at(/,/^}/p; /^fn held(/,/^}/ {
        s/ needs { app.phone.Java, ui.WindowHost }//
        s/app.phone.tick_felt()/d.front.said = true/
        s/ui.android.route_text_with/hold_record/
        p
    }' "$here/../entry.blood"
    sed -n '/^fn preview_button_size(/,/^}/p' "$here/../preview.blood"
} > app/idle.blood
cp "$root/blood/ui_app/core/autolock.blood" "$here/idle_tests.blood" app/
{
    echo 'namespace app.host'
    sed -n '/^pub enum Said /p' "$root/blood/ui_app/core/host.blood"
} > app/reply.blood
cp "$here/paste_host.blood" ui/
cp "$here/paste_tests.blood" app/
sed '/^fn draw_paste(/,$d; s/ needs { ui.WindowHost }//' "$here/../paste.blood" > app/paste.blood
cat >> ui/engine.blood <<'BLOOD'
pub fn host_clipboard_read(host: u64) -> Option<str> {
    if host == 10 { return .None }
    assert host == 9
    .Some("synthetic")
}
pub fn sync_field_clipboard_in(mut w: ui.Scene, host: u64, ev: HostEvent) {
    assert host == 1 && ev.kind == EV_KEY && ev.a == 118 && ev.mods == 1
    w.reads += 1
}
BLOOD
cat >> ui/android.blood <<'BLOOD'
pub fn cancel(mut w: ui.Scene) { w.cancelled = true }
pub fn route_text_with<F>(mut w: ui.Scene, mut f: F, ev: ui.engine.HostEvent, text: [u8], draw: || -> (), on: || -> ()) {
    assert w.reads == 1 && ev.kind == ui.engine.EV_KEY && ev.a == 118 && ev.mods == 1 && text.is_empty()
    w.routes += 1
}
BLOOD
blood test app
