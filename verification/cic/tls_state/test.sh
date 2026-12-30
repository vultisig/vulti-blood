#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$1" && pwd)
repo=${BLOOD_SRC:-"$HOME/Dev/Vulti/blood-fork"}
b=${BLOOD_NET:-"$HOME/Dev/Vulti/blood-out/upstream-0.0.23/blood"}
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
cd "$out"
python3 -B "$here/stage.py" "$root" "$out"
rev=f3fc22cb0beab5bef698feaf274a7d472deb61af
git -C "$repo" archive --format=tar "$rev" pkg/tls pkg/verify >source.tar
tar -xf source.tar
"$b" --version
for variant in upstream vulti; do
    echo "$variant"
    dir="$out/$variant/net/tls"
    mkdir -p "$dir"
    mkdir "$variant/pkg"; cp -R pkg/verify "$variant/pkg/"
    if [ "$variant" = upstream ]; then
        cp pkg/tls/*.blood "$dir/"
        cp -R pkg/tls/handshake pkg/tls/x509 "$dir/"
        echo 'Package { name: "tls", caps: [.Fs], test_deps: [Dep { name: "verify" }] }' >"$dir/package.blood"
        echo 'Workspace { members: ["pkg/verify", "net/tls"] }' >"$variant/workspace.blood"
    else
        cp -R "$root/blood/net/tls/." "$dir/"
        sed -i.bak '/^    name: "tls"/a\
    test_deps: [Dep { name: "verify" }]
' "$dir/package.blood"
        cp -R "$root/blood/mlkem" "$variant/"
        cp pkg/tls/*_tests.blood "$dir/"
        python3 - "$dir/handshake_tests.blood" <<'PYFIX'
from pathlib import Path
import sys
p=Path(sys.argv[1])
s=p.read_text()
if s.count("HelloPlan { cfg:")!=3 or s.count("TrafficState {")!=3:
    sys.exit("unexpected upstream TLS fixtures")
s=s.replace("HelloPlan { cfg:", "HelloPlan { fresh: [0; 64], cfg:")
s=s.replace("TrafficState {", "TrafficState { exporter: [0; 48],")
p.write_text(s)
PYFIX
        echo 'Workspace { members: ["pkg/verify", "net/tls", "mlkem"] }' >"$variant/workspace.blood"
    fi
    (cd "$variant" && BLOOD_NO_VERDICT_CACHE=1 "$b" test net/tls/handshake_tests.blood) >result 2>&1 || { cat result; exit 1; }
    cat result
    grep -q 'picked=84 executed=84 passed=84 failed=0 skipped=0 refused=0' result
done
