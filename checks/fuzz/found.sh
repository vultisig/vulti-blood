#!/bin/sh
# Every input that once stopped a fuzzer on a real fault, again: found/<target>/<name>. Red until the port is mended, green after. After the build.sh of its program.
set -u
here=$(cd "$(dirname "$0")" && pwd); bin=$here/../../target/fuzz; red=0 n=0
for f in "$here"/found/*/*; do
    t=$(basename "$(dirname "$f")"); p=
    for q in core net help app pkg img; do [ -x "$bin/$q" ] && FZ= "$bin/$q" 2>&1 | grep -qx "  $t" && p=$q; done
    n=$((n + 1)); if [ -z "$p" ]; then echo "NOT RUN: no program built here has the target $t"; red=$((red + 1)); continue; fi
    if log=$(FZ=$t "$bin/$p" -timeout=60 -artifact_prefix=/tmp/ "$f" 2>&1) && echo "$log" | grep -q '^Executed'; then echo "green $t/$(basename "$f")"
    else red=$((red + 1)); echo "RED   $t/$(basename "$f"): $(echo "$log" | grep -a -m1 -E 'FINDING|ERROR')"; fi
done
echo "$n inputs, $red red"; [ $red = 0 ]
