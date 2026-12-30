#!/bin/bash
# build.sh OUT: the Blood agent as a library, the harness linked with it (diff,
# bench) and OUT/wipe, the scan for passwords left in memory. mutants.py takes
# the rules out one by one.
# Blood runs on a copy in OUT, so that nothing is written into blood/helpers.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$1/w"
out="$(cd "$1" && pwd)"
export PATH="$PATH:$HOME/.blood/bin" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 MACOSX_DEPLOYMENT_TARGET=14.0
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's
export VB_AGENT_LIB="$out/libvb_agent.a" CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$here/../../target/m-agentblood}"
if command -v rsync > /dev/null; then
  rsync -a --delete --exclude .blood "$here/../../blood/helpers/agent/" "$out/w/agent/"
else
  # Into an empty folder, so that nothing old is built.
  [ ! -e "$out/w/agent" ] || { echo "build: no rsync, and $out/w/agent is there: name another folder" >&2; exit 1; }
  mkdir "$out/w/agent" && cp "$here"/../../blood/helpers/agent/*.blood "$out/w/agent/"
fi
echo 'Workspace { members: ["agent"] }' > "$out/w/workspace.blood"
(cd "$out/w" && blood build agent --release --emit staticlib -o "$VB_AGENT_LIB")
linux=
[ "$(uname -s)" = Darwin ] || linux="-D_GNU_SOURCE -lpthread -ldl -lm"
# shellcheck disable=SC2086
clang -O1 -Wall -Wno-comma -I "$here/../kit/wipe" "$here/wipe/wipe.c" "$VB_AGENT_LIB" $linux -o "$out/wipe"
cd "$here/../.." && cargo build --release --offline -j 4 -p vb-agent-blood
