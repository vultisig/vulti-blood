#!/bin/sh
# What a part of a change retires (halves.blood): its tests, in the library's own package, then each broken copy must fail one.
#   mac/blood-ffi/halves.sh [scratch folder outside the checkout]
set -eu
here=$(cd "$(dirname "$0")" && pwd); t=${1:-$(mktemp -d)}; mkdir -p "$t"; bad=0
"$here/build.sh" -o "$t/whole" > "$t/log" 2>&1 || { tail -5 "$t/log"; exit 1; }
tests() { cp "$here/halves/halves_tests.blood" "$1/mac/"; sed -i.was "s/caps: \[.Random, .Scheduler\]/caps: [.Random, .Scheduler, .Stdio]/" "$1/package.blood"; (cd "$1" && BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 blood test --show-output mac/halves_tests.blood 2>&1); }
tests "$t/whole/src/vulti_mac" > "$t/said" || { cat "$t/said"; exit 1; }
grep -E "^ok|^listed" "$t/said"
while IFS='|' read -r what edit; do
    rm -rf "$t/broken"; mkdir "$t/broken"; cp -r "$t/whole/src/vulti_mac/." "$t/broken/"
    sed "$edit" "$here/halves.blood" > "$t/broken/mac/halves.blood"
    ! cmp -s "$here/halves.blood" "$t/broken/mac/halves.blood" || { echo "CHANGED NOTHING: $what"; bad=1; continue; }
    if tests "$t/broken" > "$t/broken.said"; then echo "MISSED: $what"; bad=1
    elif grep -q "executed=5" "$t/broken.said"; then echo "caught: $what"; else echo "NOT RUN: $what"; tail -3 "$t/broken.said"; bad=1; fi
done <<'L'
nothing is too early|s/if too_soon(stays, g, last) { out.push/if false { out.push/
an older version is enough|s/.Some(at) => at < g.at/.Some(_) => false/
what goes with this part counts as staying|s/if !gone.contains(std.enc.hex_str(std.crypto.sha256(b))) { stay/if true { stay/
what the log has that goes counts as staying|s/held => if !gone.contains(id) {/held => if true {/
the log is not looked through|s/if !open { return out }/if true { return out }/
what comes with the part does not count|s/^        if !gone.contains(std.enc.*$//
a save is held in the last part too|s/!last \&\& newest/newest/
a save goes in any part|s/if g.save { !last \&\& newest.is_none() }/if g.save { false }/
a save is taken for an entry|s/save: !own })/save: false })/
a save by the id of its own|s/let id = if own { e.id.clone() }/let id = if true { e.id.clone() }/
a marker is as any record|s/if e.deleted { MARKER } else //
a save is as any record|s/if !own { SAVE } else //
the activity is as any record|s/if actlog.activity.is_record(e.id) || e.id.starts_with("vulti-uses-") || e.id.starts_with("vulti-recent-") { ACTIVITY } else {/if false { ACTIVITY } else {/
a device's uses are as any record|s/ || e.id.starts_with("vulti-uses-")//
Recent is as any record|s/ || e.id.starts_with("vulti-recent-")//
L
[ $bad = 0 ] && echo "as expected" || { echo "NOT as expected"; exit 1; }
