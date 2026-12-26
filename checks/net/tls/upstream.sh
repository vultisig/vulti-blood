#!/bin/sh
# Whether blood/net/tls is upstream's pkg/tls with vulti.patch and nothing else: upstream.sh CHECKOUT_OF_UPSTREAM_AT_v0.0.23 SCRATCH
set -eu
top=$(cd "$(dirname "$0")/../../.." && pwd); up=$(cd "$1" && pwd)
[ "$(git -C "$up" rev-parse HEAD)" = f3fc22cb0beab5bef698feaf274a7d472deb61af ] || { echo "upstream: not v0.0.23" >&2; exit 1; }
rm -rf "$2/tls"; mkdir -p "$2/tls"
(cd "$up/pkg/tls" && find . -name "*.blood" -not -name "*_tests.blood" -not -path "./io/*" | tar -cf - -T -) | tar -xf - -C "$2/tls"
patch -s -d "$2/tls" -p1 <"$top/blood/net/tls/vulti.patch"
cp "$up/LICENSE" "$top/blood/net/tls/vulti.patch" "$2/tls/"
diff -r -x .blood -x "*_tests.blood" "$2/tls" "$top/blood/net/tls" && echo "the same: $(ls -R "$2/tls" | grep -c blood$) files of upstream's, $(grep -c '^[+][^+]' "$top/blood/net/tls/vulti.patch") lines added, $(grep -c '^-[^-]' "$top/blood/net/tls/vulti.patch") taken out"
