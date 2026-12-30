#!/bin/sh
# No UIKit runtime or user data. Exercise the actual list guard and .Find arm.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
ui=$(cd "${1:?iOS toolkit pkg/ui folder}" && pwd)
tmp=$(mktemp -d "${2:-$PWD}/ios-find.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
export BLOOD_OFFLINE=1 BLOOD_TOOLCHAIN_AUTO=0
# Compile the actual key command selectors with the pinned BloodView header.
{
    echo '#import "BloodView.h"
#import "BloodApp.h"
#include <stdlib.h>'
    sed -n '/^enum { Dark = /p' "$here/../main.m"
    echo '@interface Page : UIViewController @end
@implementation Page { BloodView *_blood; }'
    awk '/^- \(NSArray<UIKeyCommand .*keyCommands {/ { emit=1 }
        /^- \(void\)pressesBegan:/ { last=1 }
        emit { print }
        last && /^}/ { exit }' "$here/../main.m"
    echo '@end'
} >"$tmp/find.m"
grep -Fq 'modifierFlags:UIKeyModifierCommand action:@selector(findInList:)' "$tmp/find.m"
grep -Fq 'if ([self canFindInList]) [_blood post:FindList bytes:nil]' "$tmp/find.m"
grep -Fq 'if phone_wants_back(d.front) { r = r | ui.ios.REQ_BACK }' "$here/../entry.blood"
grep -Fq 'ev.kind == ui.ios.EV_EXTERNAL && ev.a == FIND_LIST' "$here/../entry.blood"
id=$(sed -n 's/^const FIND_LIST: i32 = //p' "$here/../entry.blood")
test "$id" -gt 12
grep -Fq "FindList = $id," "$tmp/find.m"
grep -Fq 'presses.count == 1 ? presses.anyObject.key : nil' "$tmp/find.m"
grep -Fq '&& !key.modifierFlags' "$tmp/find.m"
grep -Fq '[self canUseShortcut] && vulti_ios_can_step_photo' "$tmp/find.m"
grep -Fq 'post:right ? PhotoRight : PhotoLeft bytes:nil' "$tmp/find.m"
grep -Fq '[super pressesBegan:presses withEvent:event]' "$tmp/find.m"
grep -Fq 'PhotoLeft = 14, PhotoRight = 15' "$tmp/find.m"
grep -Fq 'const PHOTO_LEFT: i32 = 14' "$here/../entry.blood"
grep -Fq 'const PHOTO_RIGHT: i32 = 15' "$here/../entry.blood"
grep -Fq 'phone_step_photo(mut d, ev.a == PHOTO_RIGHT, text)' "$here/../entry.blood"
sh "$here/check.sh" "$ui" "$tmp/find.m"
cd "$tmp"
echo 'Package { name: "app", src: ".", caps: [] }' >package.blood
cp "$here/find_tests.blood" "$here/photo_key_tests.blood" "$here/../hold.blood" .
{
    echo 'namespace app'
    sed -n '/^fn App.files_in_front(/,/^}/p; /^fn App.phone_folder_back(/,/^}/p' "$here/../../../blood/ui_app/screens/folders.blood"
    sed -n '/^fn App.row_accessible(/,/^}/p; /^fn App.center_search(/,/^}/p' "$here/../../../blood/ui_app/screens/list.blood"
    sed -n '/^pub const SEARCH: /p' "$here/../../../blood/ui_app/state.blood"
    sed -n '/^fn phone_wants_back(/,/^}/p; /^fn phone_find_ready(/,/^}/p; /^pub fn phone_can_find(/,/^}/p; /^fn phone_find(/,/^}/p' "$here/../entry.blood"
    sed -n '/^fn phone_shortcut_ready(/,/^}/p; /^fn phone_photo_slot(/,/^}/p; /^pub fn phone_can_step_photo(/,/^}/p; /^fn phone_step_photo(/,/^}/p' "$here/../entry.blood"
    sed -n '/^fn gallery_target(/,/^}/p; /^fn gallery_arrow(/,/^}/p; /^fn step_gallery(/,/^}/p' "$here/../../../blood/ui_app/screens/pictures.blood"
    echo 'fn deliver(mut s: App, m: Msg, mut c: Cmds) { match m {'
    sed -n '/^        \.Find =>/p' "$here/../../../blood/ui_app/state.blood"
    echo '    .Items { msg: .Step { forth, origin } } => step_gallery(mut s, forth, origin)
} }'
} >find.blood
blood test
