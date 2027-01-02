#!/bin/sh
# Builds vulti-agent in Blood: build.sh <out file> [<libvb_agent_net.a>]
# Without a library it takes the one of this repository's release build. Blood
# links only what lies in the package, so the library is copied there. The package and the
# network under it are built in a workspace of their own, <out file>.ws (stage.sh).
set -e
here=$(cd "$(dirname "$0")/.." && pwd)
lib=${2:-$here/target/release/libvb_agent_net.a}
export PATH="$PATH:$HOME/.blood/bin" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's
if [ "$(uname -s)" != Darwin ]; then
  # package.blood names no library for Linux, and the package agent names a core
  # (vh_agent_*) that this one never calls. So as build-linux.sh does it, with
  # this machine's own compiler: Blood's archive, linked without what is unused.
  # Blood's own main sets the two names it reads the arguments from; an archive has none.
  cat > "$1.c" <<'C'
extern int __blood_argc;
extern char **__blood_argv;
int vb_agentnet_main(void);
int main(int n, char **a) { __blood_argc = n; __blood_argv = a; int r = vb_agentnet_main(); return r ? r - 1 : 134; }
C
  sh "$here/harness-agent-net/stage.sh" "$1.ws"
  (cd "$1.ws" && blood build agent_net.main --release --emit staticlib -o "$1.a")
  cc -Wl,--gc-sections -o "$1" "$1.c" "$1.a" "$lib" -lpthread -ldl -lm -lgcc_s
  [ "${VB_AGENT_TRIAL:-}" = 1 ] || ! grep -q VB_AGENTNET_ "$1" || { echo "$1 has the switches of a test build" >&2; exit 1; }
  exit
fi
sh "$here/harness-agent-net/stage.sh" "$1.ws"
mkdir -p "$1.ws/blood/helpers/agent_net/native"
cp "$lib" "$1.ws/blood/helpers/agent_net/native/libvb_agent_net.a"
cd "$1.ws" && blood build blood/helpers/agent_net --release -o "$1"
[ "${VB_AGENT_TRIAL:-}" = 1 ] || ! grep -q VB_AGENTNET_ "$1" || { echo "$1 has the switches of a test build" >&2; exit 1; }
