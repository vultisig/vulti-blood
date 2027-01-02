#!/bin/sh
# away.sh ASSEMBLED [DIR]     what the iPhone's entry does as the app is left, stays away and comes back: its own pieces, without a phone. That every screen is
# locked then is blood/ui_app/tests/away_tests.blood; the whole entry does it with scripts/away.txt (walk.sh); that iOS says these things when it should, only a phone shows.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
assembled=$(cd "${1:?assembled iOS workspace}" && pwd)
d=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/phone-away.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
e=$here/../entry.blood
mkdir "$d/app"
cp -R "$assembled/pkg" "$d/"
cp "$here/away_tests.blood" "$here/../background_tests.blood" "$here/../../../blood/ui_app/core/autolock.blood" "$here/../pinch.blood" "$d/app/"
echo 'Workspace { members: ["pkg/color", "pkg/gpu", "pkg/motion", "pkg/abi", "pkg/ui", "pkg/ui/app", "pkg/ui/authority", "pkg/ui/doc", "pkg/ui/handoff", "pkg/ui/render_plan", "pkg/ui/tokens", "pkg/verify", "app"] }' >"$d/workspace.blood"
echo 'Package { name: "app", caps: [], deps: [Dep { name: "ui", allow_ffi: true }, Dep { name: "ui.tokens" }] }' >"$d/app/package.blood"
{
    echo 'namespace app'
    sed -n '/enum PhoneBackground /p; /^fn PhoneBackground\./,/^}/p; /^fn away_ms(/p; /^fn was_locked(/p; /^fn time_is_up(/p; /^fn how_long(/p; /^fn phone_person(/,/^}/p; /^const \(DARK\|LIGHT\|FOREGROUND\|TRANSPARENCY\|LOOK\|AWAY\|COVERS\|FIND_LIST\|PHOTO_LEFT\|PHOTO_RIGHT\): i32 /p' "$e"
} >"$d/app/away.blood"
# What the entry does with them.
has() { grep -qF -- "$1" "$2" || { echo "away: not there: $1"; exit 1; }; }
has 'if was_locked(text) { app.name_dark(mut d.front.s) }' "$e"
has 'if d.front.stays_away(ev, text) { queue_lock(notices); d.front.s.heed(); d.front.said = true }' "$e"
has 'd.front.comes_back(ev, text)' "$e"
# The vault's name that an unlock keeps (core/held_name.blood): wiped before anything else as the app is left, and back in front before anything else is done.
[ "$(sed -n '/pub fn phone_left(/,/^    left(h)/p' "$e" | grep -c 'app.name_left(mut d.front.s, false)')" = 1 ] || { echo 'away: the kept name does not go first as the app is left'; exit 1; }
[ "$(sed -n '/^            FOREGROUND => {/,/comes_back/p' "$e" | grep -c 'app.name_back(mut d.front.s)')" = 1 ] || { echo 'away: the kept name is not told first that the app is back'; exit 1; }
has 'if f.s.came_back(gone) { f.said = true; return }' "$e"
has 'if f.background == .Away && !f.s.is_left { f.s.left_open(f.untouched(ev)); f.said = true }' "$e"
has 'if d.front.background.leave(d.front.s.in_flow(), d.front.s.open.there()) { d.front.s.left_page(); d.kept } else { 0 }' "$e"
has 'if phone_person(d.front.background, ev) { d.front.touched = ms_of(ev) }' "$e"
has 'd.front.s.check_idle(d.front.untouched(ev))' "$e"
# The watch is told by what is in sight, not by what is open: its session ends as the app is left (watch_host_tests.blood, "the background ends it").
has 'd.front.s.system.watch.settle(d.front.background == .Visible, ' "$e"
# Every event comes through the one that asks first.
has 'if asks_first(h, kind, a) { let _ = one_event(h, ui.ios.EV_EXTERNAL, 0, AWAY, 0, now, still, how_long(Outside.gone(), Outside.phone())) }' "$e"
n=$(grep -c ' one_event(h' "$e"); [ "$n" = 3 ] || { echo "away: $n lines with one_event, not 3"; exit 1; }
m=$here/../main.m
# The cover for the picture that iOS keeps hangs on no switch of a build.
[ "$(sed -n '/^- (void)sceneWillResignActive:/,/^}/p' "$m" | grep -c '\[self cover\]')" = 1 ] && [ "$(sed -n '/^- (void)sceneDidBecomeActive:/,/^}/p' "$m" | grep -c '\[s uncover\]')" = 1 ] && [ "$(grep -c ' uncover\]' "$m")" = 1 ] ||
    { echo 'away: the cover goes up as the app is no longer active, and down only as it is again'; exit 1; }
# Down only if nothing was said since: each of the three counts.
[ "$(grep -c '_turns++;\|++_turns;' "$m")" = 3 ] && grep -q 's->_turns == turn && scene.activationState == UISceneActivationStateForegroundActive' "$m" || { echo 'away: an app that is active for a moment uncovers itself'; exit 1; }
# Its colours are the app's.
for c in 0x120D08 0xFFF8F4; do grep -qE "^    \[0x(7D581D|E9C088), .*$c" "$here/../../../blood/ui_app/screens/tones.blood" && grep -q "$c" "$m" || { echo "away: the cover is not in the app's ground, $c"; exit 1; }; done
! grep -q 'VB_CAPTURE' "$m" || { echo 'away: the cover hangs on release/capture'; exit 1; }
has '[view post:Foreground bytes:said];' "$m"
has 'leftAt = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW);' "$m"
has 'UIApplicationProtectedDataWillBecomeUnavailable' "$m"
has 'if (!page) [timer invalidate]; else if (view.handle && !view.away) [view wake];' "$m"
cd "$d"
blood test app
