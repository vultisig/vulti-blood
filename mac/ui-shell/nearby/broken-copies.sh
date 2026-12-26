#!/bin/sh
# Copies of blood/net/nearby_apple with one thing broken in each: its tests must fail on every one.
set -eu
here=$(cd "$(dirname "$0")" && pwd); net=$(cd "$here/../../../blood/net" && pwd)
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
w=$(mktemp -d); trap 'rm -rf "$w"' EXIT
k=0; jobs=$(getconf _NPROCESSORS_ONLN)
one() { k=$((k + 1)); try "$w/$k" "$1" "$2" > "$w/$k.said" & [ $((k % jobs)) != 0 ] || wait; }
try() {
    mkdir "$1"; cp -r "$net/nearby" "$net/nearby_apple" "$1/"; echo 'Workspace { members: ["nearby", "nearby_apple"] }' > "$1/workspace.blood"
    f=nearby_apple/system.blood
    sed "$3" "$net/$f" > "$1/$f"
    if cmp -s "$1/$f" "$net/$f"; then echo "$2: nothing was changed"; return; fi
    r=$(cd "$1" && BLOOD_CACHE_DIR="$1.cache" blood test nearby_apple 2>&1 | tail -1)
    rm -rf "$1" "$1.cache"
    case "$r" in *" refused=0"*) ;; *) echo "$2: does not compile"; return ;; esac
    case "$r" in *" failed=0 "*) echo "$2: NOT CAUGHT" ;; *) echo "$2: caught" ;; esac
}
one "lost with the first network" 's/if !still \&\& o.untell(name)/if o.untell(name)/'
one "a loss told of one never found" 's/if !still \&\& o.untell(name)/let _ = o.untell(name); if !still/'
one "found without an address" 's/^        if s.at.is_empty() { continue }$//'
one "the same told again" 's/^        if same { continue }$//'
one "only the first network's addresses" 's/^            for a in s.at { if !f.at.contains(a) { f.at.push(a) } }$//'
one "an address that went stays" 's/if !add { s.at.retain { b => b != a } } else if/if add \&\&/'
one "a link-local address without its network" 's/if scope != 0 { scope } else { on }/0/'
one "the system's own scope passed over" 's/if scope != 0 { scope } else { on }/on/'
one "the resolved question left open" 's/^                closed.push(op)$//'
one "a question of an instance that went left open" 's/^    if o.seen\[i\].lookup is .Some(op) { closed.push(op) }$//'
one "no IPv6 taken for a failure" 's/^            if error != 0 { return 0 }$/            if error != 0 { return error }/'
one "a refusal not told" 's/^            if error != 0 { return error }$//'
one "a dead service not told" 's/^    let bad = code$/    let bad: i32 = 0/'
one "sockets left open after a failure" 's/^        o.stop()$/        o.main = .None/;s/^        came.push(.Failed { code: bad })$/        came.push(.Failed { code: bad }); o.main = .None/'
one "a name given up told as up" 's/if add { came.push(.Up/if true { came.push(.Up/'
one "no end to the instances" 's/^    if o.seen.len() >= MOST_SEEN {$/    if false {/'
one "one that answers pushed out" 's/if idle is .None \&\& o.seen\[i\].at.is_empty() {/if idle is .None {/'
one "no end to the addresses" 's/ \&\& s.at.len() < MOST_ADDRESSES//'
one "a flood opens every socket at once" 's/ \&\& closed.len() < MOST_CLOSED//'
one "an old answer taken for a new question's" 's/^        o.heard.retain { x => !closed.contains(x.op()) }$//'
one "the computer's name instead of none" 's/if name.is_empty() || kind.is_empty()/if kind.is_empty()/'
wait
for i in $(seq "$k"); do cat "$w/$i.said"; done
[ "$(cat "$w"/*.said | grep -c ': caught$')" = "$k" ]
