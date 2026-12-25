#!/bin/bash
# build.sh OUT: the Blood agent as a library, the harness linked with it (diff,
# bench) and OUT/wipe, the scan for passwords left in memory. mutants.py takes
# the rules out one by one.
# Blood runs on a copy in OUT, so that nothing is written into blood/helpers.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$1/w"
out="$(cd "$1" && pwd)"
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 MACOSX_DEPLOYMENT_TARGET=14.0
export VB_AGENT_LIB="$out/libvb_agent.a" CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$here/../target/m-agentblood}"
rsync -a --delete --exclude .blood "$here/../blood/helpers/agent/" "$out/w/agent/"
echo 'Workspace { members: ["agent"] }' > "$out/w/workspace.blood"
(cd "$out/w" && blood build agent --release --emit staticlib -o "$VB_AGENT_LIB")
clang -O1 -Wall -Wno-comma -I "$here/../harness-kit/wipe" "$here/wipe/wipe.c" "$VB_AGENT_LIB" -o "$out/wipe"
cd "$here/.." && cargo build --release --offline -j 4 -p vb-agent-blood
