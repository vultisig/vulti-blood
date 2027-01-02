#!/bin/sh
# build.sh OUT [x64|arm64]   vulti-agent, all in Blood: this machine's program, or that of Linux for the processor named. Nothing but the C library is linked in.
#   VB_AGENT_VERSION=27.7    what `vulti-agent --version` says; without it the test's 9.8.7
#   VB_AGENT_TRIAL=1         with the switches of a test build (stage.sh); any other program is looked through for them
#   arm64 from another machine: BLOOD_CC, a C compiler for it (linux/pkg/arm64.sh writes one; `clang --target=aarch64-linux-gnu -fuse-ld=lld` with gcc-aarch64-linux-gnu and libc6-dev-arm64-cross does)
# The package and the network under it are built in a workspace of their own, OUT.ws (stage.sh). Needs BLOOD_SRC as stage.sh does.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd); mkdir -p "$(dirname "$1")"; out=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
export PATH="$PATH:$HOME/.blood/bin" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's
target=
# A server may be older than the machine that builds: no more of the processor than the app asks for (linux/ui_shell/build.sh).
case ${2:-} in
    "") ;;
    x64) target="--target linux-x64"; export BLOOD_CPU=x86-64-v2 ;;
    arm64) target="--target linux-arm64"; unset BLOOD_CPU; [ "$(uname -m)" = aarch64 ] || : "${BLOOD_CC:?a C compiler for arm64}" ;;
    *) echo "build: $2 is neither x64 nor arm64" >&2; exit 1 ;;
esac
rm -rf "$out.ws"; sh "$here/harness-agent-net/stage.sh" "$out.ws"
(cd "$out.ws" && blood build blood/helpers/agent_net --release ${VB_PACKAGED:+--strip-blame} $target -o "$out")
[ "${VB_AGENT_TRIAL:-}" = 1 ] || ! grep -q VB_AGENTNET_ "$out" || { echo "$out has the switches of a test build" >&2; rm -f "$out"; exit 1; }
