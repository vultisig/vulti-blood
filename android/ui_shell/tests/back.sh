#!/bin/sh
# Android's Back dispatch and the Blood host, with synthetic events only.
set -eu
ws=$(cd "${1:?folder produced by android/ui_shell/workspace.sh}" && pwd)
tmp=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/phone-back.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
cd "$tmp"
ui="$ws/pkg/ui/android"
mkdir app ui
echo 'Workspace { members: ["app", "ui"] }' > workspace.blood
echo 'Package { name: "app", src: ".", deps: [Dep { name: "ui" }] }' > app/package.blood
echo 'Package { name: "ui", src: "." }' > ui/package.blood
cat >ui/record.blood <<'BLOOD'
namespace ui
@derive(Copy) pub struct Id { bits: u64 }
pub fn Id.none() -> Id { Id { bits: 0 } }
pub fn Id.is_none(id: Id) -> bool { id.bits == 0 }
pub struct Scene<M> { cancelled: u64 = 0, taps: Vec<M> = [] }
pub struct Cmds<M> { cleared: bool = false, focused: u64 = 0, actions: Vec<M> = [] }
pub fn Cmds.focus<M>(mut c: Cmds<M>, id: Id) { c.cleared = id.bits == 0; c.focused = id.bits }
BLOOD
{
    echo 'namespace ui.android'
    sed -n '/^pub const TYPING_NONE:/p' "$ui/view.blood"
    echo 'pub fn cancel<M>(mut scene: ui.Scene<M>) { scene.cancelled += 1 }'
    echo '@derive(Copy, Eq)'
    sed -n '/^pub struct Insets {/,/^}/p; /^pub fn Insets.zero()/,/^}/p' "$ui/android.blood"
    sed -n '/^pub struct Edges {/,/^pub fn Edges.combined(/p' "$ui/view.blood"
    sed -n '/^pub fn Edges.combined(/,/^}/ { /^pub fn Edges.combined(/!p; }' "$ui/view.blood"
} >ui/edges.blood
{
    echo 'namespace ui.engine'
    sed -n '/^pub const EV_KEY/p; /^pub const HOST_KEY_F10:/p; /^pub const EV_A11Y_ACTION:/p; /^pub const A11Y_ACT_SHOW_MENU:/p; /^pub fn a11y_event_id(/,/^}/p' "$ui/../window/core.blood"
    echo '@derive(Copy)'
    sed -n '/^pub struct HostEvent {/,/^}/p' "$ui/../gpu/abi.blood"
} >ui/engine.blood
cat >app/back.blood <<'BLOOD'
namespace app
const SEARCH: u64 = 0
const GET: u64 = 1
const PLAIN: u64 = 2
@derive(Copy, Eq) enum Screen { Locked, Unlocked, Setup }
@derive(Copy, Eq) enum Sheet { None, Form }
@derive(Eq) enum ItemMsg { Folder { path: str }, Gallery { at: u64 }, Step { forth: bool, origin: Option<(u64, u64)> }, FileHop { revision: u64 }, NoSearch, PreviewTurn { forward: bool, arrow: bool = false }, PreviewRetry { key: u64 }, PasteCode, TakePhoto, Shutter, StartItemCamera { owner: u64 }, ItemShutter { owner: u64 } }
@derive(Copy, Eq) enum Presence { Visible, Hidden, Deferred }
@derive(Eq) enum Msg { Escape, Cancel, PhonePaste, RowMenuFocus { n: u64 }, Items { msg: ItemMsg } }
struct Field { value: str = "" }
fn Field.set(mut v: Field, text: str) { v.value = text.clone() }
struct Eye { opened: bool = false }
fn Eye.sheet(e: Eye) -> Option<u64> { if e.opened { .Some(1) } else { .None } }
@derive(Copy, Eq) enum Os { Android }
fn Os.desktop(_os: Os) -> bool { false }
fn Os.phone(_os: Os) -> bool { true }
enum Page { Settings, Site { name: str } }
struct Words { os: Os = .Android }
struct Rows { carry: Vec<u64> = [], menu: Option<u64> = .None, back: ui.Id = ui.Id.none() }
struct Tree { found: bool = false }
struct Items { files: bool = false, folder: str = "", tree: Tree = Tree {}, typing: Option<u64> = .None, eye: Eye = Eye {}, rows: Rows = Rows {} }
@derive(Copy, Eq) enum PickerPage { None, Setups }
struct Picker { page: PickerPage = .None }
struct Open { live: bool = true }
fn Open.there(o: Open) -> bool { o.live }
struct Sharing { with_me_on: bool = false }
fn fit_with_me(mut _s: App) {}
fn empty(mut f: Field) { f.set("") }
fn App.drop_found(mut s: App) { s.got = .None }
fn App.in_flow(s: App) -> bool { s.flow }
fn App.no_panel(s: App) -> bool { !s.panel }
struct App {
    panel: bool = false
    picker: Picker = Picker {}
    list_back: ui.Id = ui.Id.none()
    window: bool = true, big: bool = false, flow: bool = false
    open: Open = Open {}, sharing: Sharing = Sharing {}, got: Option<u64> = .None
    words: Words = Words {}
    first: u8 = 0, screen: Screen = .Unlocked, fields: Vec<Field> = [Field {}, Field {}], finding: bool = false
    menu: u8 = 0, path: Vec<Page> = [], sheet: Sheet = .None, items: Items = Items {}, alert: bool = false
}
// The shared toolbar restores desktop focus only. Android row focus is separate.
fn App.list_menu_ready(s: App, _menu: u8) -> bool { s.words.os.desktop() }
fn App.row_owner(_s: App, _of: u64) -> bool { true }
fn App.sheet_page(_s: App) -> Option<u64> { .None }
fn App.asked_over(s: App) -> bool { s.alert }
fn App.hide(mut s: App) {}
fn App.anew(mut s: App) {}
struct PasteOffer { chosen: bool = false }
struct Front {
    presence: Presence = .Visible, finger: Option<u64> = .None, scan_paste: bool = false
    s: App = App {}, said: bool = false, paste: Option<PasteOffer> = .None
    had: Option<u64> = .Some(1), back: Option<u64> = .Some(1)
}
fn dismiss_paste(mut f: Front) { f.paste = .None }
fn cancel(mut s: App) { s.sheet = .None }
fn on(mut s: App, move m: Msg, mut c: ui.Cmds<Msg>) {
    c.actions.push(m.clone())
    match m {
        .Items { msg: .Folder { path } } => s.items.folder = path.clone(),
        .Items { msg: .NoSearch } => s.end_search(mut c),
BLOOD
sed -n '/^        \.Escape => {/,/^        }/p' "$ws/app/state.blood" >>app/back.blood
cat >>app/back.blood <<'BLOOD'
        _ => ()
    }
}
BLOOD
sed -n '/^fn App.phone_hold(/,/^}/p; /^fn App.row_menu_blocked(/,/^}/p; /^fn App.dismiss_menu(/,/^}/p' "$ws/app/screens/d_rowmenu.blood" >>app/back.blood
sed -n '/^fn App.using_get(/,/^}/p; /^fn App.end_get(/,/^}/p; /^fn App.end_search(/,/^}/p' "$ws/app/screens/motion.blood" >>app/back.blood
sed -n '/^fn App.up(/,/^}/p' "$ws/app/state.blood" >>app/back.blood
sed -n '/^fn phone_edges</,/^}/p; /^@derive(Copy, Eq) enum PhoneBack /p; /^fn App.phone_back(/,/^}/p; /^fn row_action(/,/^}/p; /^fn phone_menu_event(/,/^}/p; /^fn phone_shortcut_ready(/,/^}/p; /^fn phone_find(/,/^}/p; /^fn heard(/,/^}/p' "$ws/app/main.blood" >>app/back.blood
sed -n '/^fn App.files_in_front(/,/^}/p; /^fn App.phone_folder_back(/,/^}/p' "$ws/app/screens/folders.blood" >>app/back.blood
sed -n '/^fn App.row_accessible(/,/^}/p; /^fn App.center_search(/,/^}/p' "$ws/app/screens/list.blood" >>app/back.blood
cat >app/first.blood <<'BLOOD'
namespace app.system
// 1: the welcome; 2: the rows (screens/d_first.blood, with tests of its own).
pub fn at_welcome(s: app.App) -> bool { s.first == 1 }
BLOOD
{
    echo 'namespace app.b'
    sed -n '/^fn last(t: str,/p; /^pub fn parent(path:/p' "$ws/app/screens/b_model.blood"
} >app/parent.blood
cat >app/back_tests.blood <<'BLOOD'
namespace app

test "Back in the first run is the page's own from the rows, and from the welcome it leaves the app" {
    let f = Front {}
    f.s.screen = .Setup
    f.s.first = 2
    assert f.s.phone_back() == .Layer
    f.s.first = 1
    assert f.s.phone_back() == .System
}

test "Scan Paste is consumed locally and a hidden screen cannot ask for a photo" {
    let f = Front {}
    let m = heard(mut f, .Items { msg: .PasteCode }, ui.Cmds<Msg> {})
    assert m.actions.is_empty() && f.scan_paste
    for presence in [Presence.Hidden, .Deferred] {
        f.presence = presence
        for msg in [ItemMsg.PreviewTurn { forward: true }, .PreviewRetry { key: 3 }, .TakePhoto, .Shutter, .StartItemCamera { owner: 1 }, .ItemShutter { owner: 1 }] {
            let c = heard(mut f, .Items { msg: msg.clone() }, ui.Cmds<Msg> {})
            assert c.actions.is_empty()
        }
    }
    f.presence = .Visible
    let c = heard(mut f, .Items { msg: .Shutter }, ui.Cmds<Msg> {})
    assert c.actions == [Msg.Items { msg: .Shutter }]
}

test "PDF keyboard actions wait until touch and typing release the view" {
    let f = Front {}
    let turn = Msg.Items { msg: .PreviewTurn { forward: true, arrow: true } }
    f.finger = .Some(1)
    assert heard(mut f, turn.clone(), ui.Cmds<Msg> {}).actions.is_empty()
    f.finger = .None
    f.s.items.typing = .Some(1)
    assert heard(mut f, turn.clone(), ui.Cmds<Msg> {}).actions.is_empty()
    f.s.items.typing = .None
    assert heard(mut f, turn.clone(), ui.Cmds<Msg> {}).actions == [turn]
}

test "a covered preview cannot change pages or dismiss Paste" {
    let f = Front {}
    for turn in [Msg.Items { msg: .PreviewTurn { forward: true } }, .Items { msg: .PreviewRetry { key: 3 } }] {
        f.paste = .Some(PasteOffer {})
        let hidden = heard(mut f, turn.clone(), ui.Cmds<Msg> {})
        assert hidden.actions.is_empty() && f.paste.is_some()
        f.paste = .None
        f.s.alert = true
        let alert = heard(mut f, turn.clone(), ui.Cmds<Msg> {})
        assert alert.actions.is_empty()
        f.s.alert = false
        let active = heard(mut f, turn.clone(), ui.Cmds<Msg> {})
        assert active.actions == [turn.clone()]
    }
}

test "queued gallery taps and arrows leave covered and background views alone" {
    for msg in [ItemMsg.Gallery { at: 2 }, .Step { forth: true, origin: .Some((1, 2)) }, .Step { forth: false, origin: .Some((1, 2)) }] {
        let turn = Msg.Items { msg: msg.clone() }
        for n in 0..9 {
            let f = Front {}
            match n {
                0 => f.presence = .Hidden,
                1 => f.presence = .Deferred,
                2 => f.paste = .Some(PasteOffer {}),
                3 => f.s.window = false,
                4 => f.s.screen = .Locked,
                5 => f.s.alert = true,
                6 => f.s.menu = 1,
                7 => f.s.items.rows.menu = .Some(1),
                _ => f.s.items.eye.opened = true
            }
            let blocked = heard(mut f, turn.clone(), ui.Cmds<Msg> {})
            assert blocked.actions.is_empty()
            if n == 2 { assert f.paste.is_some() }
        }
        let f = Front {}
        let shown = heard(mut f, turn.clone(), ui.Cmds<Msg> {})
        assert shown.actions == [turn]
    }
}

test "Back pops one Settings page at a time before closing search" {
    let f = Front {}
    f.s.path = [.Settings, .Site { name: "example.invalid" }]
    f.s.finding = true
    f.s.fields[SEARCH].set("example")
    for n in [1u64, 0u64] {
        assert f.s.phone_back() == .Layer
        let c = heard(mut f, .Escape, ui.Cmds<Msg> {})
        assert c.actions == [Msg.Escape] && !c.cleared
        assert f.s.path.len() == n && f.s.fields[SEARCH].value == "example"
    }
    assert f.s.phone_back() == .Search
    let c = heard(mut f, .Escape, ui.Cmds<Msg> {})
    assert c.cleared && f.had.is_none() && f.back.is_none()
    assert c.actions == [Msg.Items { msg: .NoSearch }]
}

test "Back clears a filter before climbing one Files folder per press" {
    let f = Front {}
    f.s.items.files = true
    f.s.items.folder = "Trips/Åland"
    f.s.fields[SEARCH].set("item")
    assert f.s.phone_back() == .Search
    let filter = heard(mut f, .Escape, ui.Cmds<Msg> {})
    assert filter.actions == [Msg.Items { msg: .NoSearch }] && f.s.items.folder == "Trips/Åland"
    for path in ["Trips", ""] {
        assert f.s.phone_back() == .Folder && phone_find(f, ui.android.TYPING_NONE)
        let c = heard(mut f, .Escape, ui.Cmds<Msg> {})
        assert c.actions == [Msg.Items { msg: .Folder { path: path.clone() } }]
        assert f.s.items.folder == path && !c.cleared
    }
    assert f.s.phone_back() == .System
}

test "Back never climbs a covered, inactive or stale Files folder" {
    for n in 0..18 {
        let f = Front {}
        f.s.items.files = true
        f.s.items.folder = "A/B"
        assert f.s.phone_back() == .Folder
        match n {
            0 => f.s.window = false,
            1 => f.s.items.files = false,
            2 => f.s.items.tree.found = true,
            3 => f.s.items.typing = .Some(1),
            4 => f.s.items.rows.carry.push(3),
            5 => f.s.panel = true,
            6 => f.s.sharing.with_me_on = true,
            7 => f.s.screen = .Locked,
            8 => f.s.path = [.Settings],
            9 => f.s.sheet = .Form,
            10 => f.s.menu = 1,
            11 => f.s.alert = true,
            12 => f.s.open.live = false,
            13 => f.s.items.eye.opened = true,
            14 => f.s.items.rows.menu = .Some(3),
            15 => f.presence = .Hidden,
            16 => f.finger = .Some(1),
            _ => f.paste = .Some(PasteOffer {})
        }
        if n < 15 { assert f.s.phone_back() != .Folder }
        let _ = heard(mut f, .Escape, ui.Cmds<Msg> {})
        assert f.s.items.folder == "A/B" && f.paste.is_none()
    }
}

test "search never takes the dismissal from a camera, modal, alert or menu" {
    let f = Front {}
    f.s.finding = true
    assert f.s.phone_back() == .Search
    f.s.finding = false
    assert f.s.phone_back() == .System
    f.s.fields[SEARCH].set("sample")
    assert f.s.phone_back() == .Search
    f.s.items.eye.opened = true
    assert f.s.phone_back() == .Layer
    let c = heard(mut f, .Cancel, ui.Cmds<Msg> {})
    assert !c.cleared && c.actions == [Msg.Cancel]
    f.s.items.eye.opened = false
    f.s.sheet = .Form
    assert f.s.phone_back() == .Layer
    f.s.sheet = .None
    f.s.alert = true
    assert f.s.phone_back() == .Layer
    f.s.alert = false
    f.s.items.rows.menu = .Some(1)
    assert f.s.phone_back() == .Layer
    let _ = heard(mut f, .Escape, ui.Cmds<Msg> {})
    assert f.s.items.rows.menu.is_none() && f.s.phone_back() == .Search
    f.s.screen = .Locked
    assert f.s.phone_back() == .System
    f.s.screen = .Setup
    assert f.s.phone_back() == .Layer
}

test "Shift F10 targets only the current focus and preserves explicit menu actions" {
    let f = Front {}
    let id = ui.Id { bits: 0x92400000FF011224 }
    let key = ui.engine.HostEvent { kind: ui.engine.EV_KEY, mods: 2, a: ui.engine.HOST_KEY_F10, b: 140, t_ns: 432 }
    let .Some(show) = phone_menu_event(f, 0, id, false, key) else { assert false; return }
    assert show.kind == ui.engine.EV_A11Y_ACTION && show.mods == ui.engine.A11Y_ACT_SHOW_MENU
    assert ui.engine.a11y_event_id(show).bits == id.bits && show.t_ns == 432
    let .Some(same) = phone_menu_event(f, 1, ui.Id.none(), false, show) else { assert false; return }
    assert ui.engine.a11y_event_id(same).bits == id.bits
    assert phone_menu_event(f, 0, ui.Id.none(), false, key).is_none()
    assert phone_menu_event(f, 0, id, true, key).is_none()
    for mods in [0u32, 1u32, 3u32, 6u32, 10u32, 18u32] {
        assert phone_menu_event(f, 0, id, false, ui.engine.HostEvent { mods, ..key }).is_none()
    }
    assert phone_menu_event(f, 0, id, false, ui.engine.HostEvent { kind: ui.engine.EV_KEY_UP, ..key }).is_none()
    assert phone_menu_event(f, 0, id, false, ui.engine.HostEvent { a: 13, ..key }).is_none()
}

test "Find and row menus preserve editors, modal layers and pending gestures" {
    for scene in 0..34 {
        let site = scene >= 17
        let n = scene % 17
        let f = Front {}
        if site { f.s.path = [.Site { name: "example.invalid" }] }
        if n == 1 { f.presence = .Hidden }
        if n == 2 { f.presence = .Deferred }
        if n == 3 { f.s.window = false }
        if n == 4 { f.s.screen = .Locked }
        if n == 5 { f.s.open.live = false }
        if n == 6 { f.s.big = true }
        if n == 7 { f.s.flow = true }
        if n == 8 { f.s.sheet = .Form }
        if n == 9 { f.s.menu = 1 }
        if n == 10 { f.s.items.rows.menu = .Some(1) }
        if n == 11 { f.s.alert = true }
        if n == 12 { f.s.items.eye.opened = true }
        if n == 13 { f.s.path = [.Settings] }
        if n == 14 { f.paste = .Some(PasteOffer {}) }
        if n == 15 { f.finger = .Some(1) }
        if n == 16 { f.s.fields[SEARCH].set("sample") }
        let key = ui.engine.HostEvent { kind: ui.engine.EV_KEY, mods: 2, a: ui.engine.HOST_KEY_F10, b: 140, t_ns: 432 }
        let id = ui.Id { bits: 93 }
        assert phone_menu_event(f, 0, id, false, key).is_some() == (n == 0 || n == 16)
        assert phone_menu_event(f, 1, id, false, key).is_none()
        assert phone_menu_event(f, 2, id, false, key).is_none()
        assert phone_find(f, 0u32) == (!site && (n == 0 || n == 16))
        assert !phone_find(f, 1u32) && !phone_find(f, 2u32)
    }
}

test "Get keeps Back only while editing or showing a result" {
    for mode in 0..3 {
        let f = Front {}
        f.s.screen = .Locked
        f.s.open.live = false
        assert f.s.phone_back() == .System
        if mode == 0 { f.s.items.typing = .Some(PLAIN + GET) }
        if mode == 1 { f.s.fields[GET].set("sample") }
        if mode == 2 { f.s.got = .Some(1) }
        assert f.s.phone_back() == .Layer
        f.s.menu = 3
        let menu = heard(mut f, .Escape, ui.Cmds<Msg> {})
        assert !menu.cleared && f.s.menu == 0 && f.s.using_get()
        let closed = heard(mut f, .Escape, ui.Cmds<Msg> {})
        assert closed.cleared && !f.s.using_get()
        assert f.s.phone_back() == .System && f.s.screen == .Locked
    }
}

test "Back leaves a page of Home's vault picker, and then the app" {
    let f = Front {}
    f.s.screen = .Locked
    f.s.open.live = false
    f.s.picker.page = .Setups
    assert f.s.phone_back() == .Layer
    let _ = heard(mut f, .Escape, ui.Cmds<Msg> {})
    assert f.s.picker.page == .None && f.s.phone_back() == .System
}

test "menu and file navigation wait for the active list with no press, editing or paste offer" {
    for n in 0..6 {
        let f = Front {}
        if n == 1 { f.presence = .Hidden }
        if n == 2 { f.presence = .Deferred }
        if n == 3 { f.finger = .Some(1) }
        if n == 4 { f.paste = .Some(PasteOffer {}) }
        if n == 5 { f.s.items.typing = .Some(1) }
        for m in [Msg.RowMenuFocus { n: 0 }, .Items { msg: .FileHop { revision: 1 } }] {
            let c = heard(mut f, m.clone(), ui.Cmds<Msg> {})
            assert c.actions.is_empty() == (n != 0)
        }
        assert f.paste.is_some() == (n == 4)
    }
}

test "Back restores the opening row only while the list is uncovered" {
    for sheet in [Sheet.None, .Form] {
        let f = Front {}
        f.s.sheet = sheet
        f.s.items.rows.menu = .Some(3)
        f.s.list_back = ui.Id { bits: 91 }
        f.s.items.rows.back = ui.Id { bits: 17 }
        let c = heard(mut f, .Escape, ui.Cmds<Msg> {})
        assert f.s.items.rows.menu.is_none() && f.s.items.rows.back.is_none() && f.s.list_back.is_none()
        assert !c.cleared && c.focused == (if sheet == .None { 17 } else { 0 })
        assert f.s.sheet == sheet
    }
}

test "keyboard animation uses the greater bottom inset and cancels touches only on reflow" {
    let s = ui.Scene<Msg> {}
    let edge = ui.android.Insets.zero()
    let data: [u8; 64] = [0u8; 64]
    std.bytes.store_u32_le_slice(mut data, 28u64, 384u32)
    assert phone_edges(mut s, mut edge, data) && edge.bottom == 24.0
    for h in [16u32, 32u32, 320u32, 320u32, 100u32, 0u32] {
        std.bytes.store_u32_le_slice(mut data, 60u64, h * 16)
        let height = std.num.max(24.0, h.to_f32())
        let reflow = height != edge.bottom
        assert phone_edges(mut s, mut edge, data) == reflow
        assert edge.bottom == height
    }
    assert s.cancelled == 5
}
BLOOD
blood test app
# Record the actual toolkit key and system callbacks without Android.
cat > Back.java <<'JAVA'
class Build { static class VERSION { static int SDK_INT; } }
class android {
    static class window {
        interface OnBackInvokedCallback { void onBackInvoked(); }
        interface OnBackAnimationCallback extends OnBackInvokedCallback {
            void onBackStarted(BackEvent e);
            void onBackProgressed(BackEvent e);
            void onBackCancelled();
        }
        static class BackEvent {
            static final int EDGE_LEFT = 0, EDGE_RIGHT = 1;
            int getSwipeEdge() { return EDGE_LEFT; }
            float getProgress() { return 0.5f; }
        }
        static class OnBackInvokedDispatcher {
            static final int PRIORITY_DEFAULT = 0;
            OnBackInvokedCallback live;
            void registerOnBackInvokedCallback(int priority, OnBackInvokedCallback c) {
                assert priority == PRIORITY_DEFAULT && live == null;
                live = c;
            }
            void unregisterOnBackInvokedCallback(OnBackInvokedCallback c) {
                assert live == c;
                live = null;
            }
        }
    }
}
record KeyEvent(int getAction, int getRepeatCount, boolean isCanceled) {
    static final int KEYCODE_BACK = 4, KEYCODE_TAB = 61, ACTION_DOWN = 0, ACTION_UP = 1;
    int getKeyCode() { return KEYCODE_BACK; }
    long getEventTime() { return 20; }
    boolean isPrintingKey() { return false; }
}
class ViewConfiguration { static int getDoubleTapTimeout() { return 300; } }
class Host {
    boolean dispatchKeyEvent(KeyEvent e) { return false; }
    boolean dispatchKeyEventPreIme(KeyEvent e) { return false; }
}
class Back extends Host {
    boolean visible = true, changingFocus = true;
    long lastNavigationKey;
    Back editor = this;
    boolean hasFocus() { return true; }
    int events;
    void send(int kind, int mods, int a, int b, long ns, byte[] data) {
        assert kind == (events % 2 == 0 ? 7 : 18) && mods == 0 && a == 27 && b == 4;
        events++;
    }
    android.window.OnBackInvokedDispatcher dispatcher = new android.window.OnBackInvokedDispatcher();
    android.window.OnBackInvokedDispatcher findOnBackInvokedDispatcher() { return dispatcher; }
JAVA
sed -n '/^    private static final int FRAME =/p; /^    private static final int PREVIEW =/p; /^    private static final int BEGAN =/p; /^    private int backMode;/,/^    @Override public boolean dispatchKeyEvent(KeyEvent e) {/p; /^    @Override public boolean dispatchKeyEvent(KeyEvent e) {/,/^        }$/{ /^    @Override public boolean dispatchKeyEvent(KeyEvent e) {/!p; }' "$ui/java/org/bloodlang/ui/BloodView.java" >> Back.java
cat >> Back.java <<'JAVA'
        return false;
    }
    public static void main(String[] args) {
        for (int api : new int[]{31,33,34}) {
            Build.VERSION.SDK_INT = api;
            Back v = new Back();
            KeyEvent down = new KeyEvent(0,0,false), up = new KeyEvent(1,0,false);
            assert !v.dispatchKeyEvent(down) && !v.dispatchKeyEvent(up);
            v.backMode = BACK;
            v.updateBack();
            // IME must get first refusal even during an editor navigation burst.
            assert !v.dispatchKeyEventPreIme(down) && !v.dispatchKeyEventPreIme(up);
            assert v.dispatchKeyEvent(down) && v.dispatchKeyEvent(new KeyEvent(0,1,false));
            assert v.dispatchKeyEvent(new KeyEvent(1,0,true)) && v.events == 0;
            assert v.dispatchKeyEvent(down) && v.dispatchKeyEvent(up) && v.events == 2;
            if (api >= 33) {
                v.dispatcher.live.onBackInvoked();
                assert v.events == 4;
                v.backMode = 0;
                v.updateBack();
            }
            assert v.dispatcher.live == null;
        }
        System.out.println("Back, cancellation, IME precedence and system callbacks passed on API 31, 33 and 34 paths");
    }
}
JAVA
java -XX:ActiveProcessorCount=1 -m jdk.compiler/com.sun.tools.javac.Main Back.java
java -ea Back
