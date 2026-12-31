#!/bin/sh
# Compare the shared focus helpers with the paths emitted below each
# host's wrapper using this toolkit's own hierarchical view keys.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
ui=${1:?assembled Android workspace}/pkg/ui/ui.blood
ui=$(realpath "$ui")
d=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/focus.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
state=$here/../../../blood/ui_app/state.blood
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
cd "$d"
echo 'Package { name: "app", src: ".", caps: [] }' >package.blood
{
    echo 'namespace ui'
    sed -n '/^pub const NO_KEY:/p; /^pub fn Id.none(/,/^}/p; /^pub fn Id.is_none(/,/^}/p' "$ui"
    sed -n '/^pub const ROOT_KEY:/p; /^@derive(Ord, Hash, std.Default, Show, Copy)/,/^}/p; /^impl std.Eq for Id /,/^}/p; /^priv fn avalanche(/,/^}/p; /^priv fn step_key(/,/^}/p; /^pub fn Id.root(/,/^}/p; /^pub fn Id.child(/,/^}/p; /^pub fn Id.index(/,/^}/p; /^pub fn key(/,/^}/p' "$ui"
    echo 'pub struct Cmds<M> { at: Id = Id.none(), sent: Vec<M> = [] }'
    echo 'pub fn Cmds.focus<M>(mut c: Cmds<M>, id: Id) { c.at = id }'
    cat <<'KEYS'
@derive(Copy, Eq) pub enum KeyIn { Up, Down, PageUp, PageDown, Home, End }
pub struct Mods {}
pub struct View<M> { id: Id, keys: Vec<(KeyIn, M)> = [] }
pub fn View.last_id<M>(v: View<M>) -> Id { v.id }
pub fn View.on_key<M>(mut v: View<M>, key: KeyIn, _mods: Mods, move msg: M) {
    v.keys.push((key, move msg))
}
KEYS
} >id.blood
{
    echo 'namespace ui.engine'
    sed -n '/^pub const EV_KEY:/p; /^pub const HOST_KEY_F10:/p; /^pub const EV_A11Y_ACTION:/p; /^pub const A11Y_ACT_SHOW_MENU:/p; /^pub fn a11y_event_id(/,/^}/p' "$(dirname "$ui")/window/core.blood"
    echo '@derive(Copy)'
    sed -n '/^pub struct HostEvent {/,/^}/p' "$(dirname "$ui")/gpu/abi.blood"
} >engine.blood
{
    sed -n '/^namespace app.os/p; /pub enum Os {/p; /^pub fn Os.phone(/p; /^pub fn Os.desktop(/p' "$here/../../../blood/ui_app/core/os.blood"
    echo 'namespace app'
    sed -n '/pub enum RowOf {/p' "$here/../../../blood/ui_app/screens/d_rowmenu.blood"
    cat <<'ROWS'
enum Page { Settings, Site { name: str } }
struct Words { os: app.os.Os = .Android }
struct Entry { id: str }
struct Contents { entries: Vec<Entry> = [] }
struct Open { live: bool = true, contents: Contents = Contents {} }
enum Line { Entry { row: u64, recent: bool = false }, Other }
pub struct App {
    open: Open = Open {}
    lines: Vec<Line> = []
    items: Items = Items {}, menu: u8 = 0, list_back: ui.Id = ui.Id.none()
    choices: Vec<Choice> = []
    flow: bool = false, window: bool = true, screen: Screen = .Unlocked, path: Vec<Page> = []
    big: bool = false, sheet: Sheet = .None, alert: bool = false
    words: Words = Words {}
    w: f32 = 640.0
ROWS
    sed -n '/^    view_root: ui.Id =/p' "$state"
    echo '    edge: bool = false'
    echo '}'
    echo 'fn App.has_edge(s: App) -> bool { s.edge }'
    sed -n '/^fn App.bottom_search(/p; /^fn App.base(/p; /^fn App.search_inner(/p; /^pub fn App.search_id(/p; /^pub fn App.get_id(/p; /^pub fn App.plus_id(/p' "$state"
    list=$here/../../../blood/ui_app/screens/list.blood
    sed -n '/^pub struct FolderMove {/p' "$(dirname "$list")/d_rowmenu.blood"
    sed -n '/^fn entry_press(/p; /^fn list_press(/,/^}/p; /^fn App.row_id(/,/^}/p' "$list"
    echo 'fn android(mut s: App) {'
    sed -n '/^        s.view_root =/p' "$here/../entry.blood"
    echo '}'
    sed -n '/pub enum Hop {/p; /^const KEYS:/p; /^fn App.row_keys(/,/^}/p; /^fn App.row_accessible(/,/^}/p; /^fn row_choice_keys(/,/^}/p; /^fn row_choice_after(/,/^}/p' "$list"
    sed -n '/^fn choice_button(/,/^}/p; /^fn row_choice_press(/,/^}/p; /^fn App.row_choice_id(/,/^}/p; /^fn row_flat(/,/^}/p; /^fn row_enabled(/,/^}/p' "$list"
    sed -n '/^fn row_action(/,/^}/p; /^fn phone_menu_event(/,/^}/p; /^fn phone_menu_target(/,/^}/p; /^fn phone_menu_heard(/,/^}/p' "$here/../entry.blood"
    sed -n '/^fn App.row_site(/,/^}/p; /^fn App.row_owner(/,/^}/p; /^fn App.phone_hold(/,/^}/p; /^fn App.row_menu_blocked(/,/^}/p; /^fn App.dismiss_menu(/,/^}/p' "$(dirname "$list")/d_rowmenu.blood"
    echo 'fn route(mut s: App, move msg: Msg, mut c: ui.Cmds<Msg>) { match move msg {'
    sed -n '/^        \.RowMenuFocus { of, n, name, to, origin } => {/,/^        }/p' "$state"
    sed -n '/^        \.RowPicked { of, n, name, origin } => {/,/^        }/p' "$state"
    echo '    .MenuClosed => s.dismiss_menu(mut c)'
    echo '    .Items { msg: .Row { msg: opening } } => match move opening {'
    sed -n '/^        \.Open { of, x, y } => {/,/^        }/p' "$(dirname "$list")/d_rowmenu.blood"
    echo '    }'
    echo '    _ => ()'
    echo '} }'
} >focus.blood
cp "$here/row_focus_tests.blood" .
cat >focus_tests.blood <<'BLOOD'
namespace app
test "phone focus follows the current entry in a reused list slot while desktop paths stay unchanged" {
    for os in [app.os.Os.Android, .Ios, .Linux, .Mac, .Windows] {
        let s = App {}
        android(mut s)
        s.words.os = os
        s.open.contents.entries = [Entry { id: "first" }, Entry { id: "second" }]
        s.lines = [.Other, .Entry { row: 0 }]
        let parent = s.base().child("list").child("mid").child("in").child("lines").child("rows")
        let slot = parent.index(1)
        let old = s.row_id(1)
        assert old == slot.child(list_press(os, .Some(.Entry { id: "first" })))
        s.lines[1] = .Entry { row: 1 }
        assert s.row_id(1) == slot.child(list_press(os, .Some(.Entry { id: "second" })))
        assert (s.row_id(1) != old) == os.phone()
        if !os.phone() { assert old == slot.child("do") }
        assert s.row_id(0) == parent.index(0).child(list_press(os, .None))
        s.lines[1] = .Entry { row: 2 }
        assert s.row_id(1) == slot.child("do")
        assert s.row_id(2) == parent.index(2).child("do")
    }
}
fn paths(s: App, parent: ui.Id, placement: str) {
    let root = parent.child("root")
    let base = if s.edge { root.child("foot").child("over") } else { root }
    assert s.search_id() == base.child("list").child(placement).child("find").child("in").child("q")
    assert s.plus_id() == base.child("list").child("mid").child("adding").child("add").child("do")
    assert s.get_id() == base.child("page").child("mid").child("block").child("get").child("field").child("site")
}
test "desktop and wrapped phone controls retain distinct identities with and without notices" {
    for edge in [false, true] {
        let s = App { edge }
        paths(s, ui.Id.root(), "top")
        let desktop = s.search_id()
        android(mut s)
        paths(s, ui.Id.root().child("phone"), "top")
        s.w = 540.0
        paths(s, ui.Id.root().child("phone"), "bottom")
        let phone = s.search_id()
        s.view_root = ui.key("phone").child("in").child("root")
        paths(s, ui.Id.root().child("phone").child("in"), "bottom")
        s.w = 541.0
        paths(s, ui.Id.root().child("phone").child("in"), "top")
        assert phone != desktop && phone != s.search_id() && desktop != s.search_id()
    }
}
BLOOD
blood test
