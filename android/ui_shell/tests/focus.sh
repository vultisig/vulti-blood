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
    sed -n '/^pub const ROOT_KEY:/p; /^@derive(Ord, Hash, std.Default, Show, Copy)/,/^}/p; /^impl std.Eq for Id /,/^}/p; /^priv fn avalanche(/,/^}/p; /^priv fn step_key(/,/^}/p; /^pub fn Id.root(/,/^}/p; /^pub fn Id.child(/,/^}/p; /^pub fn Id.index(/,/^}/p; /^pub fn key(/,/^}/p' "$ui"
} >id.blood
{
    sed -n '/^namespace app.os/p; /pub enum Os {/p; /^pub fn Os.phone(/p' "$here/../../../blood/ui_app/core/os.blood"
    echo 'namespace app'
    sed -n '/pub enum RowOf {/p' "$here/../../../blood/ui_app/screens/d_rowmenu.blood"
    cat <<'ROWS'
struct Words { os: app.os.Os = .Android }
struct Entry { id: str }
struct Contents { entries: Vec<Entry> = [] }
struct Open { contents: Contents = Contents {} }
enum Line { Entry { row: u64, recent: bool = false }, Other }
pub struct App {
    open: Open = Open {}
    lines: Vec<Line> = []
    words: Words = Words {}
    w: f32 = 640.0
ROWS
    sed -n '/^    view_root: ui.Id =/p' "$state"
    echo '    edge: bool = false'
    echo '}'
    echo 'fn App.has_edge(s: App) -> bool { s.edge }'
    sed -n '/^fn App.bottom_search(/p; /^fn App.base(/p; /^pub fn App.search_id(/p; /^pub fn App.get_id(/p; /^pub fn App.plus_id(/p' "$state"
    list=$here/../../../blood/ui_app/screens/list.blood
    sed -n '/^fn entry_press(/p; /^fn list_press(/,/^}/p; /^fn App.row_id(/,/^}/p' "$list"
    echo 'fn android(mut s: App) {'
    sed -n '/^        s.view_root =/p' "$here/../entry.blood"
    echo '}'
} >focus.blood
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
        s.w = 440.0
        paths(s, ui.Id.root().child("phone"), "bottom")
        let phone = s.search_id()
        s.view_root = ui.key("phone").child("in").child("root")
        paths(s, ui.Id.root().child("phone").child("in"), "bottom")
        s.w = 441.0
        paths(s, ui.Id.root().child("phone").child("in"), "top")
        assert phone != desktop && phone != s.search_id() && desktop != s.search_id()
    }
}
BLOOD
blood test
