#!/bin/sh
# The sharing record as the app writes it (marks.blood): its tests, in the library's own package, then each broken copy must fail one.
#   mac/blood-ffi/marks.sh [scratch folder outside the checkout]
set -eu
here=$(cd "$(dirname "$0")" && pwd); t=${1:-$(mktemp -d)}; mkdir -p "$t"; bad=0
"$here/build.sh" -o "$t/whole" > "$t/log" 2>&1 || { tail -5 "$t/log"; exit 1; }
tests() { cp "$here/marks/marks_tests.blood" "$1/mac/"; sed -i.was "s/caps: \[.Random, .Scheduler\]/caps: [.Random, .Scheduler, .Stdio]/" "$1/package.blood"; (cd "$1" && BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 blood test --show-output mac/marks_tests.blood 2>&1); }
tests "$t/whole/src/vulti_mac" > "$t/said" || { cat "$t/said"; exit 1; }
grep -E "^x to|^joined|^ok|^listed" "$t/said"
while IFS='|' read -r what edit; do
    rm -rf "$t/broken"; mkdir "$t/broken"; cp -r "$t/whole/src/vulti_mac/." "$t/broken/"
    sed "$edit" "$here/marks.blood" > "$t/broken/mac/marks.blood"
    ! cmp -s "$here/marks.blood" "$t/broken/mac/marks.blood" || { echo "CHANGED NOTHING: $what"; bad=1; continue; }
    if tests "$t/broken" > "$t/broken.said"; then echo "MISSED: $what"; bad=1
    elif grep -q "executed=7" "$t/broken.said"; then echo "caught: $what"; else echo "NOT RUN: $what"; tail -3 "$t/broken.said"; bad=1; fi
done <<'L'
the clock alone|s/std.num.max(now, std.u64.saturating_add(was, 1))/now/
as late as it was, not later|s/saturating_add(was, 1))/saturating_add(was, 0))/
timed after the newest of the record|s/note.change_each(s, now, at)/note.change_each(s, at, at)/
a mark's own time is not asked|s/.Some(m) => next(now, m.at)/.Some(_) => now/
one that comes back is timed by the clock|s/.Some(went) => next(now, went)/.Some(_) => now/
one that goes is timed by the clock|s/n.gone.insert(id, at)/n.gone.insert(id, now)/
one that goes is timed by what it had|s/n.gone.insert(id, at)/n.gone.insert(id.clone(), std.num.max(now, n.members[i].at))/
its own choice, there again, is timed by the clock|s/new.own.change_each(state.members\[i\], from)/new.own.change_each(state.members[i], now)/
asking first, there again, is timed by the clock|s/new.ask.change_each(state.members\[i\], from)/new.ask.change_each(state.members[i], now)/
a new name keeps the old time|s/if same { n.members/if true { n.members/
all logins keep the old time|s/n.all_at = next(now, n.all_at)/n.all_at = n.all_at/
its own choice is not timed|s/o.on_at = next(now, o.on_at)/o.on_at = o.on_at/
asking first is not timed|s/a.on_at = next(now, a.on_at)/a.on_at = a.on_at/
the record as old as the clock|s/let at = std.num.max(std.num.max(s.updated_at, now).*/let at = now/
L
[ $bad = 0 ] && echo "as expected" || { echo "NOT as expected"; exit 1; }
