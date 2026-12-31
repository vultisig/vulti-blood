#!/bin/sh
# Public action captions and dispatch using a recording Blood view.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
ws=$(cd "${1:?assembled Android workspace}" && pwd)
d=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/file-actions.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
cd "$d"
echo 'Package { name: "app", src: ".", caps: [] }' >package.blood
cp "$ws/app/screens/wrapped_action.blood" "$here/tests/file_actions_tests.blood" .
{
    echo 'namespace app'
    # The actual Android branches include the common Enter shortcut.
    # An unexpected fallthrough to the desktop path fails this fixture.
    sed -n '/^fn sheet_buttons(/,/^    }$/p' "$ws/app/screens/entry.blood"
    echo '    assert false }'
    sed -n '/^fn say_button(/,/^    }$/p' "$ws/app/screens/way_in.blood"
    echo '    assert false }'
    sed -n '/^fn phone_file_area(/p; /^fn phone_text_reflows(/,/^}/p' "$here/entry.blood"
    sed -n '/^fn sheet_letters(/,/^}/p; /^fn sheet_one(/p; /^fn sheet_two(/,/^}/p; /^fn sheet_pair(/,/^}/p' "$ws/app/screens/entry.blood"
    sed -n '/^fn phone_camera_action(/,/^}/p' "$ws/app/screens/camera.blood"
    echo 'fn shared_button(s: App, mut v: ui.View<Msg>, c: app.look.Ink, here: bool) {'
    sed -n '/^        if s.words.os == .Android {$/,/^        }$/p' "$ws/app/screens/with_me.blood"
    echo '}'
    echo 'struct Attachment { blob: str = "local" }'
    echo 'fn blocked_shared(s: App, look: bool) -> bool { let f = Attachment {}'
    sed -n '/^            if (look && /p' "$ws/app/screens/with_me.blood"
    echo '    false }'
    echo '@derive(Eq) enum MoveMsg {'
    sed -n '/^    MoveTo { id: str, folder: str, sheet_no: u64 = 0 }$/p' "$ws/app/groups/items.blood"
    echo '}'
    sed -n '/^fn phone_folder_ready(/,/^}/p; /^fn phone_move_allowed(/,/^}/p' "$ws/app/screens/folders.blood"
    echo 'fn dispatch_sheet_move(mut s: App, move m: MoveMsg) { match move m {'
    sed -n '/^        \.MoveTo { id, folder, sheet_no } => {/,/^        }$/p' "$here/../../blood/ui_app/groups/items.blood"
    echo '} }'
    echo 'fn dispatch_move(mut s: App, move m: MoveMsg) { match move m {'
    sed -n '/^        \.MoveTo { id, folder, sheet_no } => {/,/^        }$/p' "$ws/app/groups/items.blood"
    echo '} }'
} >pair.blood
grep -Fq 'sheet_buttons(s, mut v, go, s.items_ready(),' "$ws/app/screens/folders.blood"
grep -q 'sheet_buttons(s, mut v, "Save", s.items_ready(),' "$ws/app/screens/files.blood"
cat > look.blood <<'BLOOD'
namespace app.look
@derive(Eq) pub enum Face { Pale, Filled }
pub struct Ink { primary: ui.Color = ui.Color {}, on_primary: ui.Color = ui.Color {}, quiet: ui.Color = ui.Color {}, error: ui.Color = ui.Color {}, surface: ui.Color = ui.Color {}, off: ui.Color = ui.Color {}, dim: ui.Color = ui.Color {} }
pub fn mixed(ground: ui.Color, _ink: ui.Color, _a: f32) -> ui.Color { ground }
// The look's own draws a ground and the word on it, and says that it is off.
pub fn off_ground<Msg>(mut v: ui.View<Msg>, key: str, label: str, w: ui.Sizing, h: f32, _ground: ui.Style, word: ui.Style) {
    v.grounds += 1
    v.text_box(key, label, w, .Fixed { pt: h }, word)
    v.describe(ui.DISABLED, "")
    v.describe_role(.Button)
}
pub const BODY: f32 = 17.0
fn press_of(_filled: bool) -> ui.Press { ui.Press {} }
pub fn font(pt: f32, face: u8) -> ui.Font { font_at(pt, face, .Center) }
pub fn line_of(pt: f32) -> f32 { pt * 1.25 }
pub fn font_at(pt: f32, _face: u8, _align: ui.Align) -> ui.Font { ui.Font { pt } }
BLOOD
sed -n '/^pub fn fit</,/^}/p; /^pub fn sheet_action</,/^}/p; /^fn worded</,/^}/p' "$here/../../blood/ui_app/screens/look.blood" >>look.blood
cat >ui.blood <<'BLOOD'
namespace ui
pub const FACE_SEMIBOLD: u8 = 1
pub const DISABLED: u8 = 1
pub enum Align { Center }
pub enum Role { Button, MenuItem }
@derive(Copy) pub enum Corner { Capsule }
// Clear, as every color here: the box of a wrapped action that has a ground is settings_text_tests.blood's.
@derive(Copy) pub struct Color { a: f32 = 0.0 }
pub fn Color.clear() -> Color { Color {} }
pub fn Color.with_alpha(c: Color, _a: f32) -> Color { c }
@derive(Copy) pub struct Font { pt: f32 }
@derive(Copy) pub enum Sizing { Fixed { pt: f32 }, Fill, Hug }
@derive(Copy) pub struct Insets { y: f32 }
pub fn Insets.xy(_x: f32, y: f32) -> Insets { Insets { y } }
@derive(Copy) pub struct Press { scale: f32 = 1.0, opacity: f32 = 1.0 }
@derive(Copy) pub struct Style { font: Font = Font { pt: 0.0 }, bg: Option<Color> = .None, pressed_bg: Option<Color> = .None, border: Option<Color> = .None, border_w: f32 = 0.0, radius: f32 = 0.0, color: Option<Color> = .None, pad: Insets = Insets { y: 0.0 }, press: Press = Press {}, opacity: f32 = 1.0, corners: Corner = .Capsule }
@derive(Copy) pub struct Box { style: Style = Style {}, w: Sizing = .Fill }
pub enum Key { Enter }
pub struct Mods {}
pub fn View.key<M>(mut v: View<M>, _key: Key, _mods: Mods, move m: M) { v.shortcuts.push(move m) }
pub struct View<M> {
    shortcuts: Vec<M> = [], widths: Vec<f32> = []
    labels: Vec<str> = [], names: Vec<str> = [], actions: Vec<M> = []
    heights: Vec<f32> = [], disabled: u64 = 0, grounds: u64 = 0, buttons: u64 = 0, menus: u64 = 0
}
pub fn View.measure_text<M>(_v: View<M>, text: str, font: Font) -> f32 { text.len().to_f32() * font.pt }
pub fn View.style<M>(mut _v: View<M>, st: Style) -> Style { st }
pub fn View.text_box<M>(mut v: View<M>, _key: str, label: str, w: Sizing, h: Sizing, st: Style) {
    if w is .Fixed { pt } { v.widths.push(pt) }
    v.labels.push(label.clone())
    v.heights.push(if h is .Fixed { pt } { pt } else { st.font.pt * 1.25 + 2.0 * st.pad.y })
}
@inline
pub fn View.row<M>(mut v: View<M>, _key: str, _b: Box, body: |mut View<M>| -> ()) { body(mut v) }
pub fn View.decorative<M>(mut _v: View<M>) { }
pub fn View.on_click<M>(mut v: View<M>, move m: M) { v.actions.push(move m) }
pub fn View.button_box<M>(mut v: View<M>, k: str, label: str, w: Sizing, h: Sizing, st: Style, move m: M) {
    v.text_box(k,label,w,h,st)
    v.actions.push(move m)
}
pub fn View.describe<M>(mut v: View<M>, flag: u8, _label: str) { assert flag == DISABLED; v.disabled += 1 }
pub fn View.describe_role<M>(mut v: View<M>, _role: Role) { if _role is .MenuItem { v.menus += 1 } else { v.buttons += 1 } }
pub fn View.describe_name<M>(mut v: View<M>, name: str) { v.names.push(name.clone()) }
BLOOD
blood test app
