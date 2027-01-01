#!/bin/sh
# Exercise Android's actual visibility and work transitions without a vault or JNI.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$here/../../..
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
tmp=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/background.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/app"
cd "$tmp/app"
echo 'Package { name: "app", src: ".", caps: [] }' > package.blood
# Only replace work's external services. Keep the actual flow and prompt tests.
{
    echo 'namespace app'
    sed -n '/^@derive(Copy, Eq) enum Presence /p; /^struct Away /p; /^const AWAY_MS/p; /^fn Away.back(/,/^}/p; /^fn Front.visible(/,/^}/p; /^fn Front.covered(/,/^}/p; /^fn Front.idles(/,/^}/p; /^fn Front.returns(/,/^}/p; /^fn Front.finish_hiding(/,/^}/p; /^fn Front.shuts(/,/^}/p; /^fn Front.woken_up(/,/^}/p; /^fn Front.looks_next(/,/^}/p; /^fn Front.sends_open(/,/^}/p; /^fn Front.advance(/,/^}/p' "$here/../entry.blood" | sed 's/^\(fn Front.[a-z_]*(mut f: Front)\) needs .* {$/\1 {/'
    sed -n '/^fn App.in_flow(/p; /^fn App.other_flow(/p; /^pub fn App.check_idle(/,/^}/p; /^pub fn App.check_away(/,/^}/p; /^pub fn App.came_back(/,/^}/p' "$root/blood/ui_app/state.blood"
    sed -n '/^fn App.locks_next(/p' "$root/blood/ui_app/work.blood"
} > entry.blood
{
    echo 'namespace app.system'
    sed -n '/^pub fn asked(/p' "$root/blood/ui_app/screens/d_agent.blood"
    echo 'pub fn wrist_on(s: app.App) -> bool { s.system.watch }'
    echo 'pub fn wrist_done(mut _s: app.App) {}'
    echo 'pub fn waits_for_person(_s: app.App) -> bool { false }'
    echo 'pub fn in_first_run(s: app.App) -> bool { s.system.first }'
} > asked.blood
{ echo 'namespace app.phone'; sed -n '/^pub const \(RANG\|HIDDEN\|SHOWN\|COVERED\): i32 /p' "$here/../phone.blood"; } > phone.blood
cp "$here/background_tests.blood" "$root/blood/ui_app/core/autolock.blood" .
# What the phone does with it.
grep -q 'd.reader.say(d.view, d.front.presence == .Visible && !d.unseen && d.front.s.window)' "$here/../entry.blood"
[ "$(grep -c 'd.unseen = true' "$here/../entry.blood")" = 2 ]
grep -q 'if d.front.presence == .Visible { d.layout_pending = false;.* d.unseen = false }' "$here/../entry.blood"
grep -q 'let late = d.front.returns(d.front.clock)' "$here/../entry.blood"
grep -q 'if d.front.presence != .Visible {.* d.front.idles(app.phone.since_start_ms()); d.front.advance() }' "$here/../entry.blood"
grep -q 'app.phone.COVERED => {.* d.front.covered() }' "$here/../entry.blood"
grep -q '(k.away.back(ev.a, app.phone.since_start_ms()) || ev.a == app.phone.NEWS) && !k.way.is_empty() { k.way\[0\].woke() }' "$here/../entry.blood"
# The phone's own lock, and when Android is to wake the app.
grep -q 'if d.front.presence != .Visible { d.front.woken_up() }' "$here/../entry.blood"
grep -q 'if late { d.front.advance() }' "$here/../entry.blood"
grep -q 'app.phone.guard(mut d.front.guard, d.front.looks_next(app.phone.since_start_ms()))' "$here/../entry.blood"
grep -q "app.phone.CARDS => tell_cards(d.front.s, text, d.front.presence == .Visible)" "$here/../entry.blood"
echo 'namespace app.auto
pub const LEAVE_MOST: u64 = 20' > leaving.blood
blood test
