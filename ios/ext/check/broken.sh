#!/bin/sh
# broken.sh NEWFOLDER      copies of the sheet with one fault each: test.sh has to notice every one. ONLY=name for one alone; JOBS at once (3).
set -eu
here=$(cd "$(dirname "$0")" && pwd); out=${1:?a new folder}; mkdir "$out"; out=$(cd "$out" && pwd)
one() { # name, was, is
    [ -z "${ONLY:-}" ] || [ "$ONLY" = "$1" ] || return 0
    python3 -I - "$out/$1.sh" "$2" "$3" <<'P'
import shlex, sys
to, was, now = sys.argv[1:]
code = "import sys; f = sys.argv[1] + '/sheet.blood'; t = open(f).read(); assert t.count(sys.argv[2]) == 1, 'the fault does not fit'; open(f, 'w').write(t.replace(sys.argv[2], sys.argv[3]))"
open(to, "w").write(f'exec python3 -I -c {shlex.quote(code)} "$1" {shlex.quote(was)} {shlex.quote(now)}\n')
P
}
one typed-at-once 'all.len() == 1 && l.of_site && !l.similar' 'all.len() == 1 && !l.similar'
one similar-at-once 'all.len() == 1 && l.of_site && !l.similar' 'all.len() == 1 && l.of_site'
one whole-address 's.page = login_page.normalize_login_url(address, s.page_site) ?? ""' 's.page = address.clone()'
one page-of-another 's.fill_form(at, if at == s.page_site { s.page.clone() } else { "" }, "", "")' 's.fill_form(at, s.page.clone(), "", "")'
one kept-after-a-no 'if !g.kept { return }' ''
one always-shown 'two: if s.reveal { vault.text.own(l.password) } else { "••••••••••" }' 'two: vault.text.own(l.password)'
one no-tick 's.step == .Copy && s.login is .Some(l) && l.totp.is_some()' 'false'
one no-limit 'app.throttle.record(!l.found.is_empty())' ''
one no-key-no-matter 'if at.is_empty() || !s.ready { return }
    s.step = .Get' 'if at.is_empty() { return }
    s.step = .Get'
one form-not-wiped 'for x in mut s.form { std.text.zeroize(mut x) }' 's.form = ["", "", "", ""]'
one login-not-wiped 'is .Some(l) { let x = l; x.wipe() } }
pub fn Sheet.wipe' 'is .Some(l) { let _ = l } }
pub fn Sheet.wipe'
one short-clone 'let one = held(all[0])' 'let one = all[0].clone()'
ls "$out"/*.sh | xargs -P "${JOBS:-3}" -I{} sh -c '"$0" "${1%.sh}" "$1" > "${1%.sh}.txt" 2>&1; echo $? > "${1%.sh}.end"' "$here/test.sh" {}
bad=0; n=0
for f in "$out"/*.end; do
    n=$((n + 1)); name=$(basename "$f" .end); t=${f%.end}.txt
    if [ "$(cat "$f")" = 1 ] && grep -q 'of [0-9]* checks' "$t"; then echo "noticed: $name: $(grep '^line\|in memory' "$t" | head -1 | cut -c1-140)"; else echo "NOT noticed: $name ($(tail -1 "$t"))"; bad=$((bad + 1)); fi
done
echo "$((n - bad)) of $n noticed"; [ $bad = 0 ]
