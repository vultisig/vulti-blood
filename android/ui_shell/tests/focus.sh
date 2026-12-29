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
    sed -n '/^pub const ROOT_KEY:/p; /^@derive(Ord, Hash, std.Default, Show, Copy)/,/^}/p; /^impl std.Eq for Id /,/^}/p; /^priv fn avalanche(/,/^}/p; /^priv fn step_key(/,/^}/p; /^pub fn Id.root(/,/^}/p; /^pub fn Id.child(/,/^}/p; /^pub fn key(/,/^}/p' "$ui"
} >id.blood
{
    echo 'namespace app'
    echo 'pub struct App {'
    sed -n '/^    view_root: ui.Id =/p' "$state"
    echo '    edge: bool = false'
    echo '}'
    echo 'fn App.has_edge(s: App) -> bool { s.edge }'
    sed -n '/^fn App.base(/p; /^pub fn App.search_id(/p; /^pub fn App.get_id(/p; /^pub fn App.plus_id(/p' "$state"
    echo 'fn android(mut s: App) {'
    sed -n '/^        s.view_root =/p' "$here/../entry.blood"
    echo '}'
} >focus.blood
cat >focus_tests.blood <<'BLOOD'
namespace app
fn paths(s: App, parent: ui.Id) {
    let root = parent.child("root")
    let base = if s.edge { root.child("foot").child("over") } else { root }
    assert s.search_id() == base.child("list").child("top").child("find").child("in").child("q")
    assert s.plus_id() == base.child("list").child("mid").child("adding").child("add").child("do")
    assert s.get_id() == base.child("page").child("mid").child("block").child("get").child("field").child("site")
}
test "desktop and wrapped phone controls retain distinct identities with and without notices" {
    for edge in [false, true] {
        let s = App { edge }
        paths(s, ui.Id.root())
        let desktop = s.search_id()
        android(mut s)
        paths(s, ui.Id.root().child("phone"))
        let phone = s.search_id()
        s.view_root = ui.key("phone").child("in").child("root")
        paths(s, ui.Id.root().child("phone").child("in"))
        assert phone != desktop && phone != s.search_id() && desktop != s.search_id()
    }
}
BLOOD
blood test
