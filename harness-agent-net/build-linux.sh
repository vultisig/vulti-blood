#!/bin/bash
# vulti-agent in Blood as Linux programs, into $1: Blood's archive and the Rust
# side, linked by zig against glibc 2.28 (Blood's own link needs a Linux
# sysroot). $2: the folder with <arch>-unknown-linux-gnu/release/libvb_agent_net.a,
# made by `cargo zigbuild --release -p vb-agent-net --lib --target <arch>-unknown-linux-gnu.2.28`.
# Never run here: this Mac has no Linux.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
out="$1" rust="$2"
mkdir -p "$out"
export PATH="$PATH:$HOME/.blood/bin" BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_CPU=generic
echo "blood: $(command -v blood), $(blood --version)" >&2   # the caller's, else the installed one; the hash tells the fork from upstream's
export BLOOD_LLVM_BIN="${BLOOD_LLVM_BIN:-$(ls -d /opt/homebrew/share/android-commandlinetools/ndk/*/toolchains/llvm/prebuilt/*/bin | tail -1)}"
export ZIG_GLOBAL_CACHE_DIR="$out/zig" ZIG_LOCAL_CACHE_DIR="$out/zig"
echo 'int vb_agentnet_main(void); int main(void) { int r = vb_agentnet_main(); return r ? r - 1 : 134; }' > "$out/main.c"
VB_AGENT_TRIAL= sh "$here/harness-agent-net/stage.sh" "$out/ws"
for t in x64:x86_64 arm64:aarch64; do
  (cd "$out/ws" && blood build agent_net.main --release --emit staticlib --target "linux-${t%%:*}" -o "$out/${t%%:*}.a")
  zig cc -target "${t##*:}-linux-gnu.2.28" -s -Wl,--gc-sections -o "$out/vulti-agent-linux-${t%%:*}" "$out/main.c" "$out/${t%%:*}.a" \
    "$rust/${t##*:}-unknown-linux-gnu/release/libvb_agent_net.a" -lpthread -ldl -lm -lunwind
  ! grep -q VB_AGENTNET_ "$out/vulti-agent-linux-${t%%:*}" || { echo "the switches of a test build are in it" >&2; exit 1; }
  rm "$out/${t%%:*}.a"
done
