#!/bin/bash
# core-tools.sh      for .github/workflows/gate.yml, and for any new Linux x86-64 machine: what the CORE's tests (scripts/check.sh,
# scripts/check-others.sh) need beside the compiler, which is the app's (checks/ci/tools.sh), in $VT (default /opt/vt-gate). What is there stays:
#   - Rust 1.100.1 (rustc, cargo, std for this system): static.rust-lang.org's standalone installer, not whatever the machine has
# Then: . $VT/core-env.sh      (cargo on PATH). 345 MB to fetch, some two minutes; no secret is used.
set -eu; V=${VT:-/opt/vt-gate}; mkdir -p "$V"/dl; cd "$V"
RUST=1.100.1
RUST_URL=https://static.rust-lang.org/dist/rust-$RUST-x86_64-unknown-linux-gnu.tar.xz
RUST_SUM=cf0d1dc00dbccc0bc63ec0bdb3da8bafe3e969cb3fbfa36dc5e6205467a50fea
get() { [ -e "dl/$1" ] || { curl -fsSL --retry 4 --proto '=https' -o "dl/$1.part" "$2"; echo "$3  dl/$1.part" | sha256sum -c --quiet; mv "dl/$1.part" "dl/$1"; }; }
if [ "$(rust/bin/rustc --version 2> /dev/null | cut -d' ' -f2)" != $RUST ]; then
    get rust.tar.xz "$RUST_URL" $RUST_SUM; rm -rf rust rust-unpacked; mkdir rust-unpacked; tar xJf dl/rust.tar.xz -C rust-unpacked --strip-components 1
    rust-unpacked/install.sh --prefix="$V/rust" --components=rustc,cargo,rust-std-x86_64-unknown-linux-gnu --disable-ldconfig > rust.out 2>&1 || { tail -5 rust.out >&2; exit 1; }
    rm -rf rust-unpacked dl/rust.tar.xz
fi
echo "export PATH=$V/rust/bin:\$PATH" > core-env.sh
echo "core-tools: $(rust/bin/rustc --version), $(rust/bin/cargo --version), in $V"
