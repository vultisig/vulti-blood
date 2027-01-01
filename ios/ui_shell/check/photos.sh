#!/bin/sh
# The actual asynchronous handoff helpers without any UIKit calls.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
out=$(mktemp -d "$PWD/photos.XXXXXXXX")
trap 'rm -rf "$out"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
mkdir "$out/src"
echo 'Workspace { members: ["src"] }' > "$out/workspace.blood"
out_src=$out/src
echo 'Package { name: "ui_shell", caps: [] }' > "$out_src/package.blood"
{
    echo 'namespace ui_shell.show'
    sed -n '/^pub struct Photos {/p; /pub enum Shared {/p' "$here/../../../blood/ui_shell/show.blood"
    sed -n '/^struct PhonePick {/,/^}/p; /^struct PhotoData {/p; /^const PHOTO_LIMIT/p; /^fn deliver_photo(/,/^}/p; /^fn take_photo(/,/^}/p; /^fn collect_photo(/,/^}/p' "$here/../photos_ios.blood" | sed "/task: Option<ui_shell.cf.Ref>/d"
    sed -n '/^struct Activity {/,/^}/p; /^fn activity_finish(/,/^}/p; /^pub fn activity_next(/,/^}/p' "$here/../activity_ios.blood" | sed '/Option<ui_shell.cf.Ref>/d; /= s.controller else/d; s/^        provide { PhotoKit } .*/        .None/; /^pub fn activity_next(/s/ needs { std.Unsafe, std.os.Libc }//'
} > "$out_src/slots.blood"
cp "$here/photos_tests.blood" "$here/../shown.blood" "$out_src/"
cd "$out"
blood test ui_shell
blood test ui_shell --release
