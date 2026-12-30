#!/bin/sh
# Copies with one thing wrong, each of which run.py must not let pass.     broken.sh <clone of vulti at v26.9> <folder made by build.sh; its app is made anew at the end> <the extension>
set -u
# ONLY=text: the copies with that in their name alone.
here=$(cd "$(dirname "$0")" && pwd); v=$1; b=$(cd "$2" && pwd); x=$(cd "$3" && pwd); bad=0; w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
cp -R "$b/ws/app" "$w/app"; cp "$b/chrome-app" "$w/chrome-app"
look() { # name, sites
    case $1 in *"${ONLY:-}"*) ;; *) return ;; esac
    if python3 "$here/run.py" "$v" "$b" --extension "$x" --jobs 3 $2 > "$w/said" 2>&1; then echo "$1: NOT CAUGHT"; bad=1; else echo "$1: caught ($(grep -c '^  FAIL' "$w/said") failures seen)"; fi
}
broken() { # name, sites, file, sed
    case $1 in *"${ONLY:-}"*) ;; *) return ;; esac
    cp "$w/app/$3" "$w/was"; sed "$4" "$w/was" > "$b/ws/app/$3"
    if cmp -s "$w/was" "$b/ws/app/$3"; then echo "$1: nothing was changed"; bad=1; return; fi
    if (cd "$b/ws" && blood build app.chrome_app.main --release -o "$b/chrome-app") > "$w/log" 2>&1; then look "$1" "$2"; else echo "$1: does not build: $(head -3 "$w/log" | tr '\n' ' ')"; bad=1; fi
    cp "$w/was" "$b/ws/app/$3"
}
# The browser's word of the host (blood_app.mjs, installHost).
VB_BREAK=origin; export VB_BREAK; look "the host is another extension's" "s002"
VB_BREAK=helper; look "the helper is a copy elsewhere, a stranger to the app" "s002"
unset VB_BREAK
broken "a lookup leaves out the logins shared with this device" "s101" core/browse.blood 's/for file in \[app.quick.STORE.clone(), app.member.STORE.clone()\]/for file in [app.quick.STORE.clone()]/'
broken "no code is looked for on a page" "s151" core/files.blood 's/clean ?? on_a_page(mut p)?/clean?/'
broken "a code of eight digits goes out as six" "s061" screens/d_browser.blood '/^fn put_code(/,/^}/s/t: vault.entry.Totp, now: u64) {/t0: vault.entry.Totp, now: u64) { let t = t0.clone(); t.digits = 6/'
broken "a save is told and another password kept" "s002" screens/d_work.blood 's/^    s.change_one(e.twin(), .Told { n })$/    let x = e.twin(); x.password = "another"; s.change_one(move x, .Told { n })/'
broken "a card goes without its CVV" "s166" screens/d_browser.blood 's/cvv: own_of(it, "cvv")/cvv: ""/'
broken "what the page says of an agent's fill is not heard" "s105" screens/d_work.blood 's/d.filled(std.bytes.of_str(rotation), move r, now)/let _ = move r; let _ = now/'
broken "a declined code is told as still asked" "s099" screens/d_browser.blood 's/"declined"/"asking"/'
broken "a row does not say which vault it is of" "--two" screens/d_browser.blood 's/^fn put_mark(.*$/fn put_mark(mut _o: Out, _mark: str) { }/'
broken "what is asked of the other vault's row is done in this one" "--two" screens/d_work.blood 's/if s.system.switches || (row \&\& (!mark.is_empty() || s.route.other)) {/if s.system.switches {/'
broken "the vaults change while AutoFill asks the person" "--two" screens/d_work.blood 's/ || app.device.Disk.held(s.now) { return fail_with("busy") }/ { return fail_with("busy") }/; s/s.route.switch = !app.device.Disk.held(s.now)/s.route.switch = true/'
# That the window waits until the answer is out is a matter of turns: blood/ui_app/tests/two_vaults_tests.blood has it, not this.
cp "$w/chrome-app" "$b/chrome-app"
exit $bad
