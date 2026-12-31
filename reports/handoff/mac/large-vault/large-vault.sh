#!/bin/sh
# Two copies of the app with a large made-up vault, over the machine's own network: does the
# one that locks get its link back while the other stays open, and does an ask for a code come once both are locked?
#   large-vault.sh <vulti-ui-driver> <pair> <logins> <new folder> [port]
# <pair>: a folder with a/ and b/, two devices of one throwaway vault named "blood test one", as pair.sh leaves them. It is copied, not changed.
# The driver is mac/ui-shell/app.sh --driver. The port also names the Bonjour kind, so that no real app is met; never 47823.
# About 100 s, at most 125. A test vault only.
set -eu
app=$(cd "$(dirname "$1")" && pwd)/$(basename "$1"); pair=$(cd "$2" && pwd); n=$3 port=${5:-47931}
[ "$port" != 47823 ] || { echo "47823 is the apps' own port"; exit 2; }
mkdir "$4"; cd "$4"; mkdir log; cp -R "$pair/a" a; cp -R "$pair/b" b; rm -f a/lk.png
cat > A.txt <<W
wait	locked	8
press	Unlock
wait	namefalse	3
type	Vault name	blood test one
press	Unlock
wait	hosting	10
sleep	1
savekey	/x/lk.png
wait	unlocked	20
expect	Linked to Mac B	5
benchlogins	$n
sleep	8
nav	add
sleep	0.7
type	#0	reuse.example
type	#1	carl
type	#2	Test-1!amber lamp
press	Enter setup key
sleep	0.5
type	#0	JBSWY3DPEHPK3PXP
press	Add
sleep	0.5
press	Save
sleep	48
press	Lock
wait	locked	5
sleep	5
browser	/x/q.json
browser	/x/u.json
sleep	6
end
W
{ cat <<W
wait	locked	8
waitfile	/x/lk.png	45
drop	/x/lk.png
wait	unlocked	20
expect	Linked to Mac A	5
sleep	20
press	Lock
wait	locked	5
press	Inbox
W
for s in 1 1 1 4 4 4 4 4; do printf 'sleep\t%s\ntree\n' $s; done
printf 'press\tDone\nsleep\t30\nexpect\tShow code\t5\nend\n'; } > B.txt
for f in a b; do printf '{"type":"query","host":"reuse.example"}' > $f/q.json; printf '{"type":"used","host":"reuse.example","username":"carl"}' > $f/u.json; done
export VULTI_NET=l VULTI_PORT=$port VULTI_KIND=_vbtest$port._tcp VULTI_STAMPS=1 VULTI_XFER=$PWD/a
VULTI_NAME="Mac A" perl -e 'alarm shift; exec @ARGV or die' 125 "$app" walk a A.txt > log/A.txt 2>&1 & p=$!
VULTI_NAME="Mac B" perl -e 'alarm shift; exec @ARGV or die' 125 "$app" walk b B.txt > log/B.txt 2>&1 || :
wait $p || :
echo "$n logins; main.log $(wc -c < a/main/main.log) bytes"
# "Last synced" is said once a session with the open one has done its work. Up to 2c94b1300 the inbox says "Not connected." beside it although the session is
# there: a locked device had no name for an open one, and left it out (vulti-wip/inbox-connected).
echo "8 looks at the locked one's inbox: $(grep -c 'Last synced' log/B.txt || :) say Last synced, $(grep -c 'Connected (' log/B.txt || :) say Connected"
grep -h -E '^FAIL|expect Show code|blood trap' log/A.txt log/B.txt | cut -c1-170 || :
