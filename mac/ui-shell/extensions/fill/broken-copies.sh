#!/bin/sh
# Does fill_test.c notice? Each line breaks one thing in the library's workspace (a file, a sed), and the test must then fail, or a C compiler refuse.
#   BLOOD_SRC=… BLOOD_STD_STORE=… broken-copies.sh <a folder for the copies>
set -u
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "${1:?a folder}"; to=$(cd "$1" && pwd)
BLOOD_CACHE_DIR=$(mktemp -d); export BLOOD_CACHE_DIR; trap 'rm -rf "$BLOOD_CACHE_DIR" "$to"/ws "$to"/edit' EXIT
bad=0 n=0
while IFS='~' read -r what file how; do
    n=$((n + 1)); printf 'cp "$1/%s" keep-it; sed -i.was '"'%s'"' "$1/%s"; ! cmp -s keep-it "$1/%s" || { echo "NOT BROKEN"; exit 9; }\n' "$file" "$how" "$file" "$file" > "$to/edit"
    out=$(cd "$to" && "$here/test.sh" "$to/ws" "$to/edit" 2>&1); code=$?
    if echo "$out" | grep -q "NOT BROKEN"; then echo "NOT BROKEN  $what"; bad=1
    elif echo "$out" | grep -q "rejected"; then echo "DOES NOT BUILD  $what"; echo "$out" | grep rejected | head -2; bad=1
    elif [ $code = 0 ]; then echo "MISSED  $what"; bad=1; else echo "caught  $what"; fi
done <<'L'
the check stays open after its lookup~fill_ext.blood~s/^        if under != 0 { Mac.done(under) }$//
the key is used without a check~fill_ext.blood~s/under != 0 \&\& Mac.agree(under, peer, mut out)/Mac.agree(if under == 0 { 1 } else { under + 1 }, peer, mut out)/
the app is not told that a code waits~fill_ext.blood~s/if ok \&\& name == app.fill.CODES_OUT { Mac.post() }//
without the key it looks all the same~fill_ext.blood~s/if key.is_empty() || selected.is_none() { f.begun = true }//
a new passkey is not listed~fill_ext.blood~s/^            let _ = ui_shell.listed.List.add(.*$/            let _ = listed.rp_id.clone()/
a filled login's code is not named~fill_ext.blood~s/if x.coded is .Some(c) { ui_shell.listed.pick(c.0, c.1) }//
a code from the other device names a login~core/fill.blood~s/if l.totp.is_some() \&\& !(half \&\& f.codes())/if l.totp.is_some()/
an end is given twice~fill_ext.blood~s/if e.is_some() { p.flow.wipe(); p.flow.end = .Some(.Cancel) }/if e is .Some(x) { p.flow.end = .Some(x.end.clone()) }/
too small a room is written to~fill_ext.blood~s/if b.len() <= out.len() { let _ = std.slice.copy_bytes(mut out, b) }/let _ = std.slice.copy_bytes(mut out, b)/
a part's length is one less~fill_ext.blood~s/b.len().to_i64() + 1$/b.len().to_i64()/
the limit's item is another one's~fill_ext.blood~s/if Mac.set_item(account, text) { .Yes } else { .Failed }/.Failed/
a list that is cut short is taken~fill_ext.blood~s/if b.len() - at < n { return .None }/if b.len() - at < n { break }/
Taiwan's Chinese is China's~fill_ext.blood~s/place != "TW" \&\& //
a wait is not told~fill_ext.blood~s/s |= WAITS/s |= 0/
Get is on while it looks~core/fill_panel.blood~s/what: SEARCH, off: f.busy/what: SEARCH, off: false/
the app is not told that a panel is up~fill_ext.blood~s/x.hold(app.ssh.uuid())/""/
a panel that is over holds the vault still~fill_ext.blood~s/app.places.let_go(x.hold)/()/
a panel that stays up is taken for a dead one~core/places.blood~s/if now - was >= 30 {/if now - was >= 3000 {/
the panel is gold whatever the person chose~fill_ext.blood~s/let h = app.places.select_home("", text(folder)) ?? { return GONE }; if/let h = app.places.select_home("", text(folder)) ?? { return GONE }; let _ = h.colour_name(); if/;s/{ return GONE }; h.colour_name() }/{ return GONE }; "gold" }/
L
echo "$n copies"; exit $bad
