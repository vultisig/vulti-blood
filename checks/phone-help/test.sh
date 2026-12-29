#!/bin/sh
# Exercise the shared phone screenshot queue without a live window or network.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
out=$(mktemp -d "${1:-${TMPDIR:-/tmp}}/phone-help.XXXXXXXX")
trap 'rm -rf "$out"' EXIT
root="$here/../.."
ui="$root/blood/ui_app/screens"
for phone in android ios; do
    host="$root/$phone/ui_shell/entry.blood"
    grep -F 'app.system.phone_shots(mut s, h)' "$host" >/dev/null
    grep 'ev.kind == END.*app.system.phone_shots(mut d.front.s, h, true)' "$host" >/dev/null
done
mkdir "$out/app"
cd "$out/app"
echo 'Package { name: "app", src: ".", caps: [] }' > package.blood
cp "$here/phone_tests.blood" .
{
    echo 'namespace app'
    sed -n '/^pub struct Shown /p; /^pub struct Fresh /p; /^pub struct Pictures {/,/^}/p' "$ui/pictures.blood"
    echo 'namespace app.help'
    sed -n '/^pub fn address(/,/^}/p' "$ui/../core/help.blood"
    echo 'namespace app.system'
    sed -n '/^@derive(Eq) pub enum Paper /p' "$ui/d_docs.blood"
    sed -n '/^fn shot_of(/,/^}/p; /^fn main_shot_of(/,/^}/p; /^fn want_shot(/,/^}/p; /^fn shot_in(/p; /^pub fn phone_shots(/,/^}/p' "$ui/d_shots.blood"
} > shots.blood
# Exercise the real two-stage request loop, isolating the Help branch from unrelated services.
cp "$here/queue_tests.blood" .
{
    echo 'namespace app'
    sed -n '/^pub struct Asked /p; /^pub fn App.ask(/p; /^pub fn App.ask_one(/,/^}/p' "$ui/../jobs.blood"
    echo 'fn App.hear(mut s: App) needs { app.host.Host } {'
    sed -n '/^fn App.hear(/,/^}/p' "$ui/../jobs.blood" | sed -n '/^    for a in mut s.asks {/,$p'
    echo 'fn App.handed(mut s: App, move w: Wanted, move a: ui_shell.jobs.Answer) needs { app.host.Host } fails { app.call.Fault } {'
    echo '    match move w {'
    sed -n '/^        .System { wanted } => app.system.heard(/p' "$ui/../jobs.blood"
    echo '    }'
    echo '}'
    echo 'fn App.drawn(mut s: App) { for d in move std.mem.replace(mut s.todo, []) { if d is .Items { work } { match work {'
    sed -n '/^        .Shown => s.version += 1,/p' "$ui/../groups/items.blood"
    echo '    } } } }'
    echo 'namespace app.system'
    sed -n '/^pub enum Wanted /p' "$ui/../groups/system.blood"
    echo 'pub fn heard(mut s: app.App, move w: Wanted, move a: ui_shell.jobs.Answer) needs { app.host.Host } fails { app.call.Fault } {'
    sed -n '/^    if w is .Shot {/p' "$ui/../groups/system.blood"
    echo '    assert false'
    echo '}'
    sed -n '/^const SHOT_SIDE/p; /^const SHOT_MOST/p; /^pub fn tend_shots(/,/^}/p; /^fn ask_shot(/,/^}/p; /^fn shot_came(/,/^}/p' "$ui/d_shots.blood"
} > route.blood
blood test
