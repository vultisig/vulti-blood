#!/bin/sh
# Does a test notice? Each line breaks one thing in a copy of the workspace, by a
# sed on one file; the test it names must then fail. In three copies at once.
#   broken.sh <folder made by workspace.sh> <folder for the copies> [only lines with this]
# All of them: about two minutes on 4 cores.
set -u
from=$(cd "$1" && pwd); mkdir -p "$2"; to=$(cd "$2" && pwd)
case $(blood --version) in *0.0.23*) ;; *) echo "broken: Blood 0.0.23 is needed" >&2; exit 2;; esac
# Blood keeps some 90 MB for each folder it has seen and never lets it go: a cache of its own, which goes at the end.
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_CACHE_DIR=$to/cache
trap 'rm -rf "$to/cache" "$to"/ws?' EXIT
cat > "$to/list" <<'L'
the secret field is a plain box~app/screens/fields.blood~s/if s.secure_now(at) \&\& masks \&\& !lines {/if false {/~a login's page
a hidden value stays in its store~app/state.blood~s/{ s.reveal = ""; if s.seen is .Some(cell) { cell.clear() } }/{ s.reveal = "" }/~a login's page
a password is shown unasked~app/screens/entry.blood~s/let masked = hidden \&\& s.reveal != key/let masked = false/~a login's page
the row tells the password~app/screens/list.blood~s/let said = "$one, $two"$/let said = "$one, ${e.password}"/~the list: recent
two different names are taken~app/state.blood~s/(!create || s.names_same())/true/~add a vault
a short passphrase is taken~app/core/keys.blood~s/if n < emergency.MIN_PASSPHRASE { return .Some(.Short) }//~the code's passphrase
the vault's name as its passphrase~app/core/keys.blood~s/if same_name(passphrase, name) { return .Some(.Name) }//~the code's passphrase
the code is kept after leaving~app/state.blood~/zeroize(mut s.code)/,+1d~the key screens
a check without a picture~app/state.blood~s/if s.step == .Picture \&\& s.picture.is_some()/if s.step == .Picture/~the key screens
the vault is written before the checks~app/core/keys.blood~/^pub fn alone(/s/needs {/needs { app.device.Disk,/; s/^    a.stored.share = with$/    a.stored.share = with; let _ = app.device.Disk.write("slots\/early", [1])/~made, saved
a wrong name opens nothing~app/core/stored.blood~s/^    let other = load(decoy_slot, name)?/    let other = load(slot, name)?/~made, saved
a login is not written~app/core/session.blood~s/^    o.stored.save()?$//~made, saved
lock leaves the vault open~app/state.blood~s/^    s.let_go_open(.*$//~a second device
DELETE in any case~app/state.blood~s/== "DELETE"/!= ""/~settings: Delete
a letter's tile opens nothing~app/state.blood~s/s.letter = if s.letter == letter { "" } else { letter }/s.letter = ""/~a long list
all rows are drawn at once~app/screens/list.blood~s/for i in at.first..std.num.min(at.end, s.lines.len())/for i in 0..s.lines.len()/~a long list
a plural is not looked up~app/core/words.blood~s/if t is .Some(x) { x } else { plain(en) }/plain(en)/~another language
the code's mask is wrong~app/core/qr.blood~s/4 => (x \/ 3 + y \/ 2)/4 => (x \/ 2 + y \/ 2)/~a code of another
a stranger's answer is taken~app/flow.blood~s/peers(s.flow.stored, s.flow.adding)/peers(s.flow.stored, true)/; s/s.flow.peer == 0 || s.flow.peer == s.flow.stored.device/false/~a run that is left
a change made while another comes is lost~app/flow.blood~s/if all_told { s.flow.told = s.log_version() }/s.flow.told = s.log_version()/~a second device
the new device keeps nothing~app/flow.blood~s/^    s.flow.stored.save()?$//~a second device
the old share stays~app/core/stored.blood~s/^    s.take(share, id, pin, name)$/    app.call.end(share)/~a second device
a frame that was changed is taken~app/core/link.blood~s/let plain = app.call.bytes(64 + sealed.len(), .*$/let plain = sealed.clone()/~a run that is left
the code tells its text~app/screens/way_in.blood~s/app.look.code(mut v, s.flow.qr, s.t(\"Vulti code\"), 280.0, c)/app.look.code(mut v, s.flow.qr, s.flow.qr, 280.0, c)/~a code for another
Get shows the password~app/screens/way_in.blood~s/f.password, true, c)/f.password, false, c)/~Get while locked
what Get found stays~app/state.blood~s/if at == GET .*$//~Get while locked
a refused save says nothing~app/screens/entry.blood~s/^    if !s.error.is_empty() { app.look.say(mut v, "error".*$//~a save that is refused
a question is not left at Cancel~app/jobs.blood~s/if a.ticket != 0 { s.left_asks.push(a.ticket) }/if a.ticket != 0 { }/~what the system is asked
an object in use is refused, not waited for~app/mac/patient.blood~s/.Busy => { rest(); return true }/.Busy => return false,/~an object in use
Lock ends nothing that a job may use~app/jobs.blood~s/^    if !(s.old.opens.is_empty.*$//~Lock while a job
a cancelled job's answer lands~app/jobs.blood~s/if !wanted { drop_answer(move answer); continue }//~opened beside
L
if [ $# -gt 2 ]; then grep -- "$3" "$to/list" > "$to/some"; mv "$to/some" "$to/list"; fi
rm -f "$to"/part?; touch "$to/part0" "$to/part1" "$to/part2"
n=0
while IFS= read -r line; do echo "$line" >> "$to/part$((n % 3))"; n=$((n + 1)); done < "$to/list"
one() {
    k=$1; ws=$to/ws$k; rm -rf "$ws"; mkdir -p "$ws"
    cp -R "$from/pkg" "$from/app" "$from/shell" "$from/workspace.blood" "$ws/"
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
rm -f "$to"/out*
one 0 > "$to/out0" & one 1 > "$to/out1" & one 2 > "$to/out2" & wait
cat "$to"/out?
rm -f "$to"/part? "$to"/keep? 
! grep -vq '^caught' "$to"/out?
