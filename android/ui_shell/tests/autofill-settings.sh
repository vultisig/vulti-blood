#!/bin/sh
# Exercise only the explicit Settings launch and reply. No OS services.
set -eu
src=$(cd "$(dirname "$0")/../../../blood/ui_app" && pwd)
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
tmp=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/settings.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/app"
cd "$tmp/app"
echo 'Package { name: "app", src: ".", caps: [] }' > package.blood
cat >settings.blood <<'BLOOD'
namespace app.system
BLOOD
sed -n '/^\(@derive([^)]*) \)\{0,1\}\(pub \)\{0,1\}enum Out /p; /^pub struct Browsers {/,/^}/{ /Playback/!p; }; /^fn in_settings(/,/^fn browsers_wait(/{ /^fn browsers_wait(/!p; }' "$src/screens/d_browsers.blood" | sed 's/ui_shell.jobs.Answer/app.Answer/g' >>settings.blood
sed -n '/^pub enum Wanted /p' "$src/groups/system.blood" | sed 's/ui_shell\.jobs\.Permission/Permission/' >>settings.blood
sed -n '/enum Permission /p' "$src/../ui_shell/jobs.blood" >>settings.blood
echo 'fn reply(mut s: app.App, w: Wanted, a: app.Answer) {' >>settings.blood
sed -n '/^    if w is .AutofillSettings /p' "$src/groups/system.blood" >>settings.blood
cat >>settings.blood <<'BLOOD'
}
fn request(mut s: app.App) -> Wanted {
    ask_autofill_settings(mut s)
    let .System { wanted } = move std.mem.replace(mut s.sent, .System { wanted: .Nothing }) else { return .Nothing }
    move wanted
}

test "only the current failed Android tap shows an error" {
    let s = app.App {}
    let old = request(mut s)
    let latest = request(mut s)
    reply(mut s, old, .Failed)
    assert s.error.is_empty()
    reply(mut s, latest, .Failed)
    assert s.error == "AutoFill — Failed"
    s.error = ""
    reply(mut s, latest, .Failed)
    assert s.error.is_empty()
    for a in [app.Answer.Yes, .Cancelled, .No] {
        let w = request(mut s)
        reply(mut s, w, a)
        assert s.error.is_empty() && s.system.browsers.settings_ask == 0
    }
}

test "Apple dispatch failure is reported only while its Settings page is current" {
    for os in [app.OS.Ios, .Mac] {
        let s = app.App {}
        s.words.os = os
        let before = request(mut s)
        let latest = request(mut s)
        reply(mut s, before, .Failed)
        assert s.error.is_empty()
        reply(mut s, latest, .Failed)
        assert s.error == "AutoFill — Failed"
        s.error = ""
        let gone = request(mut s)
        s.opened_n += 1
        reply(mut s, gone, .Failed)
        assert s.error.is_empty()
        let hidden = request(mut s)
        s.system.browsers.settings_ask = 0
        reply(mut s, hidden, .Failed)
        assert s.error.is_empty()
        for a in [app.Answer.Yes, .Cancelled, .No] {
            let w = request(mut s)
            let expect = s.words.os == .Mac && a is .No
            reply(mut s, w, a)
            assert (s.error == "AutoFill — Failed") == expect
            assert s.system.browsers.settings_ask == 0
        }
    }
}

test "other platforms, page changes, hidden or covered Settings stay quiet" {
    for i in 0..10 {
        let s = app.App {}
        if i == 0 { s.words.os = .Linux }
        let w = request(mut s)
        if i == 0 { assert w is .Nothing }
        if i == 1 { s.opened_n += 1 }
        if i == 2 { s.screen = .Locked }
        if i == 3 { s.path = [] }
        if i == 4 { s.path.push(.Other) }
        if i == 5 { s.window = false }
        if i == 6 { s.sheet = .Other }
        if i == 7 { s.menu = 1 }
        if i == 8 { s.error = "existing" }
        if i == 9 { s.system.browsers.settings_ask = 0 }
        reply(mut s, w, .Failed)
        assert s.error == (if i == 8 { "existing" } else { "" })
    }
}
BLOOD
cat >host.blood <<'BLOOD'
namespace app
pub enum Answer { Yes, Cancelled, No, Failed }
enum Wanted { System { wanted: app.system.Wanted } }
enum Span { App }
enum Job { AutofillSettings }
@derive(Eq) enum OS { Android, Ios, Mac, Linux, Windows }
@derive(Eq) enum Screen { Locked, Unlocked }
@derive(Eq) enum Section { Fill, Other }
@derive(Eq) enum Sub { Preferences { section: Section } }
@derive(Eq) enum Page { System { page: Sub }, Other }
@derive(Eq) enum Sheet { None, Other }
struct Words { os: OS = .Android }
struct System { browsers: app.system.Browsers = app.system.Browsers {} }
struct Open {}
fn Open.there(_o: Open) -> bool { true }
struct Rows { menu: Option<u64> = .None }
struct Eye {}
fn Eye.sheet(_e: Eye) -> Option<u64> { .None }
struct Items { rows: Rows = Rows {}, eye: Eye = Eye {} }
pub struct App {
    screen: Screen = .Unlocked, path: Vec<Page> = [.System { page: .Preferences { section: .Fill } }], sheet: Sheet = .None
    window: bool = true, big: bool = false, menu: u8 = 0, error: str = ""
    system: System = System {}, words: Words = Words {}, open: Open = Open {}, items: Items = Items {}
    last_ask: u64 = 2, opened_n: u64 = 8, sent: Wanted = .System { wanted: .Nothing }
}
fn App.asked_over(s: App) -> bool { !s.error.is_empty() }
fn App.in_flow(_s: App) -> bool { false }
fn App.t(_s: App, t: str) -> str { t.clone() }
fn App.ask(mut s: App, _span: Span, _job: Job, move w: Wanted) { s.last_ask += 1; s.sent = move w }
BLOOD
blood test
blood test --release
