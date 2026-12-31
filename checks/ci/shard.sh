#!/bin/sh
# shard.sh <n>      the names of lot n of checks/ci/others-shards.txt, for scripts/check-others.sh. Exit 2 unless the lots together are
# exactly the harnesses outside the root workspace (Cargo.toml, exclude; without harness-ct, as check-others.sh has it), each once.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd)
want=$(grep '^exclude' "$root/Cargo.toml" | grep -oE 'harness-[a-z0-9_-]+' | sed 's/^harness-//' | grep -vx ct | sort)
have=$(grep -v '^#' "$here/others-shards.txt" | cut -d' ' -f2- | tr ' ' '\n' | grep . | sort)
[ "$want" = "$have" ] || { echo "shard: others-shards.txt and Cargo.toml's exclude do not name the same harnesses, each once:" >&2; echo "$want" > /tmp/shard.$$.w; echo "$have" | diff /tmp/shard.$$.w - >&2 || :; rm -f /tmp/shard.$$.w; exit 2; }
line=$(grep "^${1:?the lot} " "$here/others-shards.txt") || { echo "shard: no lot $1" >&2; exit 2; }
echo "${line#* }"
