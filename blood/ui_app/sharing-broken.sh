#!/bin/sh
# As broken.sh, for the pages of group C:
# each line breaks one thing in a copy, and the test it names must then fail.
#   sharing-broken.sh <folder made by workspace.sh> <folder for the copies> [only lines with this]
# Three copies at once; about 10 s a line on 4 cores, so give it a word for a part of the list.
set -u
from=$(cd "$1" && pwd); mkdir -p "$2"; to=$(cd "$2" && pwd)
case $(blood --version) in *0.0.23*) ;; *) echo "sharing-broken: Blood 0.0.23 is needed" >&2; exit 2;; esac
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
cat > "$to/list" <<'L'
backup: a blob is not looked at~app/core/backup.blood~s/if (std.text.from_utf8_slice(id) ?? "") != x.0 || !is_blob(x.0) {/if false {/~a backup: made
backup: a cut file is said to be whole~app/core/backup.blood~s/if x.1 > file.len() - at { return (n, true) }/if x.1 > file.len() - at { return (n, false) }/~a backup: made
backup: asked for each day~app/core/backup.blood~s/now - m.at >= REMIND_AFTER/now - m.at >= 86400/~when a backup is asked for
backup: the folder is forgotten~app/core/backup.blood~s/^    k.auto = auto_of(d)$//~when a backup is asked for
backup: the mark is not kept~app/screens/backup.blood~s/^    k.mark = .Some(app.backup.Mark { at, newest, count })$//~the list asks for a backup
backup: a panel that was closed counts as saved~app/screens/backup.blood~s/^        .Cancelled => (),$/        .Cancelled => s.backed_up(s.now)?,/~the list asks for a backup
backup: Not now for good~app/groups/sharing.blood~s/^    s.sharing = State {}$/    s.sharing = State { not_now: s.sharing.not_now }/~Not now hides
backup: automatic, with no wait~app/groups/sharing.blood~s/s.now + AUTO_AFTER/s.now/~the page: a backup
backup: a failure is not said~app/screens/backup.blood~s/catch { app.call.Fault { .. } => true }/catch { app.call.Fault { .. } => false }/~the page: a backup
csv: written without a word~app/groups/sharing.blood~s/s.sheet = .Sharing { sheet: .AskCsv }/s.sheet = .Sharing { sheet: .AskCsv }; s.todo.push(.Sharing { work: .Csv })/~the CSV: asked first
csv: a Trash that refuses is not told~app/groups/sharing.blood~s/when you are done with it.", \[f.0\]); fail unwritten() }/when you are done with it.", [f.0]) }/~the CSV: asked first
import: a password is listed~app/core/bring.blood~s/p.listed.push((j.text() ?? "", j.secret() ?? ""))/p.listed.push((j.text() ?? "", "${j.secret() ?? ""} Fresh-7"))/~import: the sheet
import: the core keeps it~app/core/bring.blood~s/^        app.call.end(p.made)$//; s/let _ = mac.imports.vb_mac_login_import_wipe(p.made, mut out)/let _ = out/~import: the sheet
import: twice what came meanwhile~app/core/bring.blood~s/let there = app.backup.framed(o.contents.entries)/let there = app.backup.framed([])/~the CSV: written
restore: the first key is kept after leaving~app/groups/sharing.blood~s/^    app.call.end(r.first)$//~a restore that is left
layout: a banner too low~app/screens/backup.blood~s/lines.to_f32() \* 19.0 + 70.0/lines.to_f32() * 19.0 + 50.0/~nothing clipped
layout: a sheet wider than the window~app/screens/backup.blood~s/std.num.min(420.0, s.w - 24.0)/420.0/~nothing clipped
L
if [ $# -gt 2 ]; then grep -- "$3" "$to/list" > "$to/some"; mv "$to/some" "$to/list"; fi
rm -f "$to"/part? "$to"/out?; touch "$to/part0" "$to/part1" "$to/part2"
n=0
while IFS= read -r line; do echo "$line" >> "$to/part$((n % 3))"; n=$((n + 1)); done < "$to/list"
one() {
    k=$1; ws=$to/ws$k; rm -rf "$ws"; mkdir -p "$ws"
    cp -R "$from/pkg" "$from/app" "$from/workspace.blood" "$ws/"
    while IFS='~' read -r what file how test; do
        cp "$ws/$file" "$to/keep$k"
        sed "$how" "$to/keep$k" > "$ws/$file"
        if cmp -s "$to/keep$k" "$ws/$file"; then echo "NOT BROKEN  $what"; continue; fi
        out=$(cd "$ws" && blood test app -k "$test" --skip-tag slow 2>&1)
        if echo "$out" | grep -qE 'refused=[1-9]'; then echo "DOES NOT BUILD  $what"; echo "$out" | grep rejected | head -2
        elif echo "$out" | grep -qE 'failed=[1-9]'; then echo "caught  $what"
        else echo "MISSED  $what"; fi
        cp "$to/keep$k" "$ws/$file"
    done < "$to/part$k"
}
one 0 > "$to/out0" & one 1 > "$to/out1" & one 2 > "$to/out2" & wait
cat "$to"/out?
rm -f "$to"/part? "$to"/keep?
! grep -vq '^caught' "$to"/out?
