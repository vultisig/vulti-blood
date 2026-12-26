#!/bin/sh
# Blood's Bonjour beside macOS's own responder, each finding the other: mac.sh SCRATCH [ADDRESS]. About 30 s.
# Wants `blood` 0.0.23. ADDRESS: this Mac's own on the local network; the first one of en0 or en1 if none is given.
# It uses a service type of its own, _vbprobe._tcp, so that no Vulti app takes the names for devices. Everyone on the local network can
# see the four names while it runs; nothing listens on their ports. macOS may ask whether the terminal may use the local network: allow
# it, or all of Blood's part fails.
set -u
type=_vbprobe._tcp
here=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"; cd "$1" || exit 1; out=$PWD
me=${2:-$(ipconfig getifaddr en0 || ipconfig getifaddr en1)}
[ -n "$me" ] || { echo "no address on en0 or en1: give one"; exit 2; }
if [ ! -x "$out/bonjour" ]; then
    rm -rf "$out/src"; cp -R "$here/../../../blood/net/bonjour" "$out/src"
    (cd "$out/src" && BLOOD_CACHE_DIR="$out/cache" blood --db "$out/db" build bonjour.tool.main --release -o "$out/bonjour") || exit 1
fi
pids=
late() { "$@" & pids="$pids $!"; }
"$out/bonjour" browse "$me" 24 $type >b-browse 2>&1 & bb=$!
late dns-sd -B $type local. >apple-browse 2>&1
sleep 1
"$out/bonjour" advertise "$me" "Blood. é one" bloodprobe 47991 17 plain $type >b-one 2>&1 & b1=$!
late dns-sd -R "Apple two" $type local. 47992 auto=1 >apple-two 2>&1; two=${pids##* }
sleep 4
late dns-sd -L "Blood. é one" $type local. >apple-look 2>&1
late dns-sd -G v4 bloodprobe.local. >apple-host 2>&1
# The same name as Apple's: Blood has to give way. At this moment, some 3.5 s after Apple took it, Apple has just repeated its record and
# answers nobody for up to a second: what let Blood take the name in the first runs (reports/net/bonjour.md).
"$out/bonjour" advertise "$me" "Apple two" bloodprobe2 47993 10 plain $type >b-three 2>&1 & b3=$!
# And the other way round: Apple is asked for a name that Blood has.
late dns-sd -R "Blood. é one" $type local. 47994 >apple-rival 2>&1
sleep 9
kill "$two" 2>/dev/null
wait $b1 $b3 $bb
kill $pids 2>/dev/null; wait 2>/dev/null
bad=0
want() { if grep -q -- "$2" "$1"; then echo "ok      $3"; else echo "FAILED  $3 (no \"$2\" in $1)"; bad=1; fi; }
want b-one "^up Blood. é one$" "Blood's name is up beside Apple's responder"
want apple-browse "Add.*Blood. é one$" "Apple finds Blood's"
want apple-look "bloodprobe.local.:47991" "Apple reads its host and port"
want apple-host "$me" "Apple finds the host's address"
want apple-browse "Rmv.*Blood. é one$" "Apple hears Blood's goodbye"
want b-browse "^found .*:47992 Apple two$" "Blood finds Apple's"
want b-browse "^lost Apple two$" "Blood hears Apple's goodbye"
want b-three "^up Apple two (2)$" "a name Apple has is not taken: Blood calls itself another"
want apple-rival "Blood. é one (2).*registered and active" "a name Blood has is not taken: Apple calls itself another"
if grep -q "removed" apple-two; then echo "FAILED  Apple keeps its name (apple-two)"; bad=1; else echo "ok      Apple keeps its name"; fi
[ $bad = 0 ] && echo "all as expected" || { echo "what each said is in $out:"; tail -n 8 b-one b-browse b-three apple-browse apple-look apple-host apple-two apple-rival; }
exit $bad
