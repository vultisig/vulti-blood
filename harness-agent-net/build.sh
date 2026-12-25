#!/bin/sh
# Builds vulti-agent in Blood: build.sh <out file> [<libvb_agent_net.a>]
# Without a library it takes the one of this repository's release build. Blood
# links only what lies in the package, so the library is copied there.
set -e
here=$(cd "$(dirname "$0")/.." && pwd)
lib=${2:-$here/target/release/libvb_agent_net.a}
mkdir -p "$here/blood/helpers/agent_net/native"
cp "$lib" "$here/blood/helpers/agent_net/native/libvb_agent_net.a"
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
cd "$here/blood/helpers" && blood build agent_net --release -o "$1"
