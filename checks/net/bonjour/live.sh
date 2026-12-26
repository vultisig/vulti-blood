#!/bin/sh
# Blood's Bonjour against JmDNS 3.6.5, which Vulti's desktop app has, over
# multicast on 127.0.0.1: each side advertises to and browses for the other.
#   live.sh BONJOUR JMDNS.jar SCRATCH
# BONJOUR is bonjour.tool.main built. About 14 s. Prints a line for each
# expectation and ends 0 when all hold.
set -eu
tool=$1; jar=$2; mkdir -p "$3/out"; out=$(cd "$3" && pwd)
here=$(cd "$(dirname "$0")" && pwd)
unset JAVA_TOOL_OPTIONS _JAVA_OPTIONS
export LC_ALL=C.UTF-8
javac -cp "$jar" -d "$out/out" "$here"/jmdns/Peer.java "$here"/jmdns/org/slf4j/*.java
peer() { java -Dstdout.encoding=UTF-8 -Dsun.jnu.encoding=UTF-8 -cp "$out/out:$jar" Peer "$@"; }
cd "$out"
peer browse 11 > j-browse 2>&1 &
"$tool" browse 127.0.0.1 11 > b-browse 2>&1 &
sleep 1
"$tool" advertise 127.0.0.1 0123456789abcdef hosta 47001 6 auto > b-sync 2>&1 &
"$tool" advertise 127.0.0.1 "My. Téléphone" hostb 47823 6 > b-code 2>&1 &
peer advertise fedcba9876543210 47002 6 auto > j-sync 2>&1 &
peer advertise "dev@mbp" 47003 6 > j-code 2>&1 &
sleep 3
# One that asks when all of them are up, once by JmDNS and once by Blood.
peer list 2 > j-list 2>&1 &
"$tool" browse 127.0.0.1 2 > b-late 2>&1 &
# A name that another program on this machine has: each program shares the port, so its defence must be heard.
"$tool" advertise 127.0.0.1 "dev@mbp" hostc 47004 4 > b-taken 2>&1 &
wait
bad=0
want() { if grep -qxF "$2" "$1"; then echo "ok    $1: $2"; else echo "MISSING $1: $2"; bad=1; fi; }
for f in j-browse b-browse j-list b-late; do
    want $f "found sync 127.0.0.1:47001 0123456789abcdef"
    want $f "found code 127.0.0.1:47823 My. Téléphone"
    want $f "found sync 127.0.0.1:47002 fedcba9876543210"
    want $f "found code 127.0.0.1:47003 dev@mbp"
done
for n in 0123456789abcdef "My. Téléphone"; do want j-browse "lost $n"; done
# Not asked of j-browse: JmDNS does not tell of another JmDNS's goodbye here,
# with no Blood program running either (reports/net/bonjour.md).
for n in 0123456789abcdef "My. Téléphone" fedcba9876543210 "dev@mbp"; do want b-browse "lost $n"; done
want b-sync "up 0123456789abcdef"
want b-code "up My. Téléphone"
want b-taken "up dev@mbp (2)"
want j-sync "up fedcba9876543210"
want j-code "up dev@mbp"
# It takes the asker for its own name for itself, both being on 127.0.0.1, and keeps the name all the same.
if grep -h "jmdns warns\|Exception" j-* | grep -v "Got conflicting probe from ourselves"; then echo "JmDNS complained"; bad=1; fi
exit $bad
