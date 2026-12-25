#!/bin/sh
# Builds vulti-agent in Blood: build.sh <out file> [<libvb_agent_net.a>]
# Without a library it takes the one of this repository's release build. Blood
# links only what lies in the package, so the library is copied there.
set -e
here=$(cd "$(dirname "$0")/.." && pwd)
lib=${2:-$here/target/release/libvb_agent_net.a}
export PATH="$HOME/.blood/bin:$PATH" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
if [ "$(uname -s)" != Darwin ]; then
  # package.blood names no library for Linux, and the package agent names a core
  # (vh_agent_*) that this one never calls. So as build-linux.sh does it, with
  # this machine's own compiler: Blood's archive, linked without what is unused.
  echo 'int vb_agentnet_main(void); int main(void) { int r = vb_agentnet_main(); return r ? r - 1 : 134; }' > "$1.c"
  (cd "$here/blood/helpers" && blood build agent_net.main --release --emit staticlib -o "$1.a")
  cc -Wl,--gc-sections -o "$1" "$1.c" "$1.a" "$lib" -lpthread -ldl -lm -lgcc_s
  exit
fi
mkdir -p "$here/blood/helpers/agent_net/native"
cp "$lib" "$here/blood/helpers/agent_net/native/libvb_agent_net.a"
cd "$here/blood/helpers" && blood build agent_net --release -o "$1"
