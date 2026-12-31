#!/bin/bash
# core-tools.sh      for .github/workflows/gate.yml, and for any new Linux x86-64 machine: what the CORE's tests need (scripts/check.sh,
# scripts/check-others.sh), in $VT (default /opt/vt-gate). What is there stays. Each from its own project's release, by its SHA-256:
#   - Blood 0.0.22, the compiler of BLOOD_VERSION: upstream's release archive; the program inside is the one BLOOD_VERSION.sha256 names
#   - Rust 1.100.1 (rustc, cargo, std for this system): static.rust-lang.org's standalone installer, not whatever the machine has
# Then: . $VT/core-env.sh      (VB_ROOT_BLOOD and cargo on PATH). 345 MB to fetch, some two minutes; no secret is used.
set -eu; here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); V=${VT:-/opt/vt-gate}; mkdir -p "$V"/{dl,blood22}; cd "$V"
BLOOD_URL=https://github.com/anomalyco/blood/releases/download/v0.0.22/blood-0.0.22-linux-x86_64.tar.gz
BLOOD_SUM=f2189452575967f00d754e8a9c67dc6a915f9d8e8110b65514dcf52547e20b7b
RUST=1.100.1
RUST_URL=https://static.rust-lang.org/dist/rust-$RUST-x86_64-unknown-linux-gnu.tar.xz
RUST_SUM=cf0d1dc00dbccc0bc63ec0bdb3da8bafe3e969cb3fbfa36dc5e6205467a50fea
BIN=$(sed -n 's/^linux-x86_64 \([0-9a-f]\{64\}\)$/\1/p' "$root/BLOOD_VERSION.sha256"); [ -n "$BIN" ] || { echo "core-tools: BLOOD_VERSION.sha256 names no Linux build" >&2; exit 1; }
get() { [ -e "dl/$1" ] || { curl -fsSL --retry 4 --proto '=https' -o "dl/$1.part" "$2"; echo "$3  dl/$1.part" | sha256sum -c --quiet; mv "dl/$1.part" "dl/$1"; }; }
if [ ! -x blood22/blood ]; then get blood22.tgz "$BLOOD_URL" $BLOOD_SUM; tar xzf dl/blood22.tgz -C blood22; rm dl/blood22.tgz; fi
[ "$(sha256sum < blood22/blood | cut -c1-64)" = "$BIN" ] || { echo "core-tools: $V/blood22/blood is not the build BLOOD_VERSION.sha256 names" >&2; exit 1; }
if [ "$(rust/bin/rustc --version 2> /dev/null | cut -d' ' -f2)" != $RUST ]; then
    get rust.tar.xz "$RUST_URL" $RUST_SUM; rm -rf rust rust-unpacked; mkdir rust-unpacked; tar xJf dl/rust.tar.xz -C rust-unpacked --strip-components 1
    rust-unpacked/install.sh --prefix="$V/rust" --components=rustc,cargo,rust-std-x86_64-unknown-linux-gnu --disable-ldconfig > rust.out 2>&1 || { tail -5 rust.out >&2; exit 1; }
    rm -rf rust-unpacked dl/rust.tar.xz
fi
echo "export VB_ROOT_BLOOD=$V/blood22/blood PATH=$V/rust/bin:\$PATH" > core-env.sh
echo "core-tools: $(blood22/blood --version), $(rust/bin/rustc --version), $(rust/bin/cargo --version), in $V"
