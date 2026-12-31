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
    sed -n '/enum PhoneBackground /p; /^fn PhoneBackground\./,/^}/p; /^fn away_ms(/p; /^fn phone_person(/,/^}/p; /^const \(DARK\|LIGHT\|FOREGROUND\|TRANSPARENCY\|LOOK\|FIND_LIST\|PHOTO_LEFT\|PHOTO_RIGHT\): i32 /p' "$e"
} >"$d/app/away.blood"
# What the entry does with them.
has() { grep -qF -- "$1" "$2" || { echo "away: not there: $1"; exit 1; }; }
has 'if d.front.background.advance(d.front.s.in_flow(), true) { d.front.s.left_page(); queue_lock(notices) }' "$e"
has 'if d.front.s.check_away(away_ms(text)) { d.front.said = true }' "$e"
has 'if d.front.background.leave(d.front.s.in_flow()) { d.front.s.left_page(); d.kept } else { 0 }' "$e"
has 'if phone_person(d.front.background, ev) { d.front.touched = ev.t_ns / 1000000 }' "$e"
has 'd.front.s.check_idle((ev.t_ns / 1000000).saturating_sub(d.front.touched))' "$e"
has '[view post:Foreground bytes:[NSData dataWithBytes:&gone length:sizeof gone]];' "$here/../main.m"
has '_left = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW);' "$here/../main.m"
has 'if (!page) [timer invalidate]; else if (view.handle && !view.away) [view wake];' "$here/../main.m"
cd "$d"
blood test app
