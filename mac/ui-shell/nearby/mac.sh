#!/bin/sh
# The system's Bonjour through Blood (blood/net/nearby_apple) beside Apple's own `dns-sd` and beside Blood's own Bonjour, each finding the others:
# mac.sh SCRATCH. About 25 s after the builds. A service type of its own, _vbprobe._tcp, so no Vulti app takes the names for devices. Everyone on
# the local network can see the four names while it runs; nothing listens on their ports. macOS may ask whether the terminal may use the
# local network: allow it.
set -u
type=_vbprobe._tcp
here=$(cd "$(dirname "$0")" && pwd); net=$(cd "$here/../../../blood/net" && pwd); mkdir -p "$1"; cd "$1" || exit 1; out=$PWD
"$here/build.sh" "$out" || exit 1
rm -rf "$out/src"; mkdir "$out/src"; cp -R "$net/nearby" "$net/bonjour" "$net/here" "$out/src/"
echo 'Workspace { members: ["nearby", "bonjour", "here"] }' > "$out/src/workspace.blood"
(cd "$out/src" && BLOOD_CACHE_DIR="$out/cache" blood build here.tool.main --release -o "$out/here") || exit 1
me=$(ipconfig getifaddr en0 || ipconfig getifaddr en1) || { echo "no address on en0 or en1"; exit 2; }
pids=
late() { "$@" & pids="$pids $!"; }
late dns-sd -B $type local. >apple-browse 2>&1
late dns-sd -R "Apple two" $type local. 48022 auto=1 >apple-two 2>&1; two=${pids##* }
sleep 4
"$out/nearby-probe" "Blood. é one" 48021 14 $type >one 2>&1 & p1=$!
sleep 1
"$out/nearby-probe" "Apple two" 48024 5 $type >taken 2>&1 & p2=$!
"$out/here" "Blood own" 48023 7 $type >own 2>&1 & p3=$!
late dns-sd -L "Blood. é one" $type local. >apple-look 2>&1
sleep 9
kill "$two" 2>/dev/null
wait $p1 $p2 $p3
sleep 1
kill $pids 2>/dev/null; wait 2>/dev/null
bad=0
want() { if grep -q -- "$2" "$1"; then echo "ok      $3"; else echo "FAILED  $3 (no \"$2\" in $1)"; bad=1; fi; }
never() { if grep -qE -- "$2" "$1"; then echo "FAILED  $3 (\"$2\" in $1)"; bad=1; else echo "ok      $3"; fi; }
want one "^up Blood. é one$" "the name is up"
want apple-browse "Add.*Blood. é one$" "Apple finds it"
want apple-look ":48021" "Apple reads its port"
want apple-look "auto=1" "and its TXT record"
want taken "^up Apple two (2)$" "a name that is taken becomes another"
want one "^found Apple two txt 7 at.* $me:48022" "Apple's is found, with this Mac's address and its TXT record"
want one "^found .*fe80::[^ ]*%[0-9]" "an IPv6 address with its network"
want one "^found Blood own .*$me:48023" "Blood's own Bonjour is found"
want own "^found Blood. é one " "and finds this one"
want one "^lost Apple two$" "Apple's is lost when it goes"
want one "^lost Blood own$" "Blood's own too"
want one "^lost Apple two (2)$" "and the other program's"
want apple-browse "Rmv.*Blood. é one$" "Apple hears the goodbye"
for f in one taken; do never $f "failed|still there|no handle" "nothing failed ($f)"; done
if awk '/longest call/ { exit !($4 < 50) }' one; then echo "ok      no call waits: $(grep longest one)"; else echo "FAILED  a call waits: $(grep longest one)"; bad=1; fi
[ $bad = 0 ] && echo "all as expected" || { echo "what each said is in $out:"; tail -n 12 one taken own apple-browse apple-look apple-two; }
exit $bad
