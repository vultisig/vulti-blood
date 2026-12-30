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
    sed -n '/^@derive(Copy, Eq) enum Presence /p; /^fn Front.visible(/,/^}/p; /^fn Front.finish_hiding(/,/^}/p; /^fn Front.advance(/,/^}/p; /^fn Front.unseen(/,/^}/p' "$here/../entry.blood" | sed 's/^\(fn Front\.[a-z]*(.*)\) needs .* {$/\1 {/'
    sed -n '/^fn App.in_flow(/p; /^pub fn App.check_idle(/,/^}/p' "$root/blood/ui_app/state.blood"
    sed -n '/^fn App.locks_next(/p' "$root/blood/ui_app/work.blood"
} > entry.blood
{
    echo 'namespace app.system'
    sed -n '/^pub fn asked(/p' "$root/blood/ui_app/screens/d_agent.blood"
} > asked.blood
cp "$here/background_tests.blood" "$root/blood/ui_app/core/autolock.blood" .
blood test
