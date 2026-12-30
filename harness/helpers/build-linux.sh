#!/bin/bash
# The Blood helpers as Linux programs, into $1. Blood's own link fails without a
# Linux sysroot (no crt1.o, -lgcc), so: its archive, linked by zig against glibc
# 2.28, as Vulti's desktop core is. Never run here: this Mac has no Linux.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
out="$1"; shift
mkdir -p "$out"
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_CPU=generic
export BLOOD_LLVM_BIN="${BLOOD_LLVM_BIN:-$(ls -d /opt/homebrew/share/android-commandlinetools/ndk/*/toolchains/llvm/prebuilt/*/bin | tail -1)}"
export ZIG_GLOBAL_CACHE_DIR="$out/zig" ZIG_LOCAL_CACHE_DIR="$out/zig"
# As build.sh does: the relays in a workspace of their own.
relays="$out/blood-src"
mkdir -p "$relays"
rsync -a --delete "$here"/../../blood/helpers/{relay,mcp,native_host} "$relays/"
echo 'Workspace { members: ["relay", "mcp", "native_host"] }' > "$relays/workspace.blood"
for p in "$@"; do
  for t in x64:x86_64 arm64:aarch64; do
    a="$out/$p-${t%%:*}.a"
    workspace="$here/../../blood/helpers"
    case $p in
      ssh_agent) unit=ssh_agent; main="-DSSH $here/stubs.c" ;;
      agent) unit=agent; main="-DAGENT $here/stubs.c" ;;
      *) unit=$p.main; main="$out/$p.c"; workspace="$relays"
         echo "int vb_helpers_$p(void); int main(void) { int r = vb_helpers_$p(); return r ? r - 1 : 134; }" > "$main" ;;
    esac
    (cd "$workspace" && blood build "$unit" --release --emit staticlib --target "linux-${t%%:*}" -o "$a")
    # shellcheck disable=SC2086
    zig cc -target "${t##*:}-linux-gnu.2.28" -s -o "$out/$p-linux-${t%%:*}" $main "$a" -lpthread -ldl -lm
    rm -f "$out/$p.c" "$a"
  done
done
