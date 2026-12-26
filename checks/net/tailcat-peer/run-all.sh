#!/bin/sh
# Every run in the report, each in its own loopback-only network namespace.
#   ./run-all.sh <dir with tailcat-peer and libtailcat.so> <dir for logs>
set -u
here=$(cd "$(dirname "$0")" && pwd); bin=$1; out=$2; mkdir -p "$out"
lo="$here/loopback.sh"; peer="$bin/tailcat-peer"
net=connect,sendto,sendmsg,sendmmsg,bind
"$peer" vectors > "$out/vectors.txt"
for a in "selftest" "selftest -plain" "selftest -plain -relayed" "selftest -refuse-derp -relayed" \
  "miniclient" "miniclient -mss 0 -size 20000" "miniserver" "stranger"; do
  n=$(echo "$a" | tr -d ' ')
  timeout 100 "$lo" strace -f -qq -s 0 -e trace=$net -o "$out/$n.strace" "$peer" $a > "$out/$n.txt" 2>&1
  echo "exit $? : $a"
done
# Two processes, and the C API as the app calls it, against one relay.
timeout 100 "$lo" strace -f -qq -s 0 -e trace=$net -o "$out/capi.strace" sh -c '
  f=$(mktemp -u); (sleep 25 | "$1" serve -file "$f") & 
  while [ ! -s "$f" ]; do sleep 0.2; done
  "$1" dial -file "$f"; echo "dial exit $?"
  python3 -I "$2" "$3" "$f"; echo "capi exit $?"
  rm -f "$f"; wait' sh "$peer" "$here/capi_test.py" "$bin/libtailcat.so" > "$out/capi.txt" 2>&1
echo "exit $? : serve + dial + capi_test.py"
for c in absent-server no-server-key zero-server-key low-order-disco no-nodes port-out-of-range; do
  timeout 60 "$lo" "$peer" hostile $c > "$out/hostile-$c.txt" 2>&1
  echo "exit $? : hostile $c : $(grep -v '^\s*$' "$out/hostile-$c.txt" | head -1)"
done
echo "destinations in every trace (count, call, address):"
cat "$out"/*.strace | grep -oE '(connect|sendto|sendmsg|sendmmsg|bind)\(|sin_addr=inet_addr\("[^"]*"\)|inet_pton\(AF_INET6, "[^"]*"|sa_family=AF_(UNIX|NETLINK)' |
  awk '/\($/{c=$0;next}{k=c" "$0;n[k]++}END{for(k in n)print n[k],k}' | sort -k2
