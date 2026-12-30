#!/bin/sh
# Speed of blood/helpers/ssh_agent beside vulti-core's ssh.rs: `ssh speed`, with
# a library of its own that has bench/bench.blood in it.
#   harness/helpers/bench-ssh.sh <scratch folder>
# BLOOD_RELEASE_CC=clang builds it with clang; VB_SSH_SRC names another package.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1/w/ssh_agent"; out=$(cd "$1" && pwd)
rm -f "$out"/w/ssh_agent/*.blood
cp "${VB_SSH_SRC:-$here/../../blood/helpers/ssh_agent}"/*.blood "$here/bench/bench.blood" "$out/w/ssh_agent/"
sed -i.old 's/symbols: \[/symbols: ["vbb_*", /' "$out/w/ssh_agent/package.blood"; rm "$out/w/ssh_agent/package.blood.old"
echo 'Workspace { members: ["ssh_agent"] }' > "$out/w/workspace.blood"
PATH="$PATH:$HOME/.blood/bin"; export PATH
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's
(cd "$out/w" && blood build ssh_agent --release --emit staticlib -o "$out/libvb_ssh.a" > "$out/build.txt" 2>&1) || { cat "$out/build.txt" >&2; exit 1; }
cd "$here/../.."
VB_HELPERS_LIBS=$out VB_SSH_BENCH=1 cargo run --offline --locked --release -q -p vb-helpers --bin ssh -- speed
