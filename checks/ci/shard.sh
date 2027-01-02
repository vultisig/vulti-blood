#!/bin/sh
# shard.sh <n>      the names of lot n of checks/ci/others-shards.txt, for scripts/check-others.sh. Exit 2 unless the lots together are
# exactly the harnesses outside the root workspace (Cargo.toml, exclude; without harness-ct, as check-others.sh has it), each once.
# A harness in slices (name@k/n) counts as there once when its slices 0 to n-1 are there, each once, and it is nowhere whole. name@/n is
# the whole harness, its n slices side by side on that one machine.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd)
want=$(grep '^exclude' "$root/Cargo.toml" | grep -oE 'harness-[a-z0-9_-]+' | sed 's/^harness-//' | grep -vx ct | sort)
have=$(grep -v '^#' "$here/others-shards.txt" | cut -d' ' -f2- | tr ' ' '\n' | grep . | awk '
    !/@/ { print; next }
    /^[a-z0-9_-]+@\/[2-9]$/ { sub(/@.*/, ""); print; next }
    !/^[a-z0-9_-]+@[0-9]+\/[1-9][0-9]*$/ { print "not a slice: " $0; next }
    { split($0, a, /[@\/]/); x = a[1]; k = a[2] + 0; n = a[3] + 0
      if (k >= n || ((x, k) in seen) || ((x in of) && of[x] != n)) { print "a slice too many: " $0; next }
      seen[x, k] = 1; of[x] = n; got[x]++ }
    END { for (x in of) print (got[x] == of[x] ? x : "slices missing: " x) }' | sort)
[ "$want" = "$have" ] || { echo "shard: others-shards.txt and Cargo.toml's exclude do not name the same harnesses, each once:" >&2; echo "$want" > /tmp/shard.$$.w; echo "$have" | diff /tmp/shard.$$.w - >&2 || :; rm -f /tmp/shard.$$.w; exit 2; }
line=$(grep "^${1:?the lot} " "$here/others-shards.txt") || { echo "shard: no lot $1" >&2; exit 2; }
echo "${line#* }"
