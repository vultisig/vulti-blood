#!/bin/sh
# broken.sh      each line spoils one rule in a copy (`~`: a new line); the tests must see every one. Exit 0: they did.
set -eu
here=$(cd "$(dirname "$0")" && pwd); up=$here/..; w=$(mktemp -d); n=0; missed=0
mkdir -p "$w/android/ui_shell"; ln -s "$(realpath "$up/../../blood")" "$w/blood"
while IFS='|' read file from to; do
    [ -n "$file" ] || continue
    n=$((n + 1)); rm -rf "$w/android/ui_shell"; mkdir -p "$w/android"; cp -R "$up" "$w/android/ui_shell"
    python3 -I - "$w/android/ui_shell/$file" "$from" "$to" <<'P'
import sys
p, a, b = (x.replace('~', '\n') for x in sys.argv[1:]); s = open(p, encoding="utf-8").read(); assert s.count(a) == 1, (s.count(a), a); open(p, "w", encoding="utf-8").write(s.replace(a, b))
P
    if "$w/android/ui_shell/tests/test.sh" "$w/ws" > "$w/log" 2>&1; then echo "NOT SEEN $from -> $to"; missed=$((missed + 1))
    elif grep -q "refused=0" "$w/log" && ! grep -q "error:" "$w/log"; then echo "seen     $from -> $to"; else echo "DID NOT BUILD $from -> $to"; missed=$((missed + 1)); fi
done <<'L'
sheet.blood|for x in l.signers { if !by.signers.contains(x) { same = false } }|
sheet.blood|by.past.contains(l.signers[0])|true
sheet.blood|(key.is_empty() \|\| l.site == key)|true
sheet.blood|if whole { return .Listed }|if whole \|\| !certs.is_empty() { return .Listed }
sheet.blood|if linked == PAGE { settle(mut s, now) } else { hand_over(mut s, now) }|hand_over(mut s, now)
sheet.blood|if a == .Listed { go_on(mut s, a, site, now) } else { s.says = .Some(a) }|go_on(mut s, a, site, now)
sheet.blood|else if k != key { return .None }|
sheet.blood|if !g.asked { s.over = .Some(.Nothing); return }~            app.throttle|if !g.asked { s.over = .Some(.Logins { all: [], one: true }); return }~            app.throttle
sheet.blood|code.len() == s.takes.boxes|s.takes.boxes > 0
passkeys.blood|(host == rp \|\| host.ends_with(".$rp"))|true
passkeys.blood|!key.is_empty() && key == site_key(host)|true
passkeys.blood|(!allow.is_empty() && !allow.contains(one))|false
passkeys.blood|if !ours { return .None }|
passkeys.blood|if !may_use(rp, origin) { return out }|
java/com/vulti/blood/Form.java|(plain && here)|plain
java/com/vulti/blood/Form.java|if (at != null && at.isEmpty() != here.isEmpty()) return null;|
L
rm -rf "$w"; echo "$((n - missed)) of $n seen"; [ "$missed" = 0 ]
