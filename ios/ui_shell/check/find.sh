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
    sed -n '/^- (NSArray<UIKeyCommand .*keyCommands {/,/^- (void)findInList:/p; /^- (void)findInList:/,/^}/ { /^- (void)findInList:/!p; }' "$here/../main.m"
    echo '@end'
} >"$tmp/find.m"
grep -Fq 'modifierFlags:UIKeyModifierCommand action:@selector(findInList:)' "$tmp/find.m"
grep -Fq 'if ([self canFindInList]) [_blood post:FindList bytes:nil]' "$tmp/find.m"
grep -Fq 'if phone_wants_back(d.front) { r = r | ui.ios.REQ_BACK }' "$here/../entry.blood"
grep -Fq 'ev.kind == ui.ios.EV_EXTERNAL && ev.a == FIND_LIST' "$here/../entry.blood"
id=$(sed -n 's/^const FIND_LIST: i32 = //p' "$here/../entry.blood")
test "$id" -gt 12
grep -Fq "FindList = $id " "$tmp/find.m"
sh "$here/check.sh" "$ui" "$tmp/find.m"
cd "$tmp"
echo 'Package { name: "app", src: ".", caps: [] }' >package.blood
cp "$here/find_tests.blood" "$here/../hold.blood" .
{
    echo 'namespace app'
    sed -n '/^fn App.row_accessible(/,/^}/p' "$here/../../../blood/ui_app/screens/list.blood"
    sed -n '/^pub const SEARCH: /p' "$here/../../../blood/ui_app/state.blood"
    sed -n '/^fn phone_wants_back(/,/^}/p; /^fn row_available(/,/^}/p; /^fn phone_find_ready(/,/^}/p; /^pub fn phone_can_find(/,/^}/p; /^fn phone_find(/,/^}/p' "$here/../entry.blood"
    echo 'fn deliver(mut s: App, m: Msg, mut c: Cmds) { match m {'
    sed -n '/^        \.Find =>/p' "$here/../../../blood/ui_app/state.blood"
    echo '} }'
} >find.blood
blood test
