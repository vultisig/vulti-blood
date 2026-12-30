#!/bin/bash
# vulti-core's three signing paths before and after vulti-stack.patch, and with both patches, on SCRATCH
# clones with tools/probe.rs added. fix.sh <clone of vulti at 3f6bfc16> <folder>
set -e
here=$(cd "$(dirname "$0")/.." && pwd) vulti=$1 out=$2
mkdir -p "$out"
for t in before after both; do
    git clone -q "$vulti" "$out/tree-$t"
    [ $t = after ] && git -C "$out/tree-$t" apply "$here/../../reports/crypto/rust-nonce-residue/vulti-stack.patch"
    [ $t = both ] && for p in vulti-stack vulti-stack-keys; do git -C "$out/tree-$t" apply "$here/../../reports/crypto/rust-nonce-residue/$p.patch"; done
    cat "$here/tools/probe.rs" >> "$out/tree-$t/crates/vulti-core/src/vault.rs"
    mkdir -p "$out/$t" && cp -r "$here/src" "$out/$t/" && cp -r "$here/fix" "$out/$t/"
    sed -i "s|CORE|$out/tree-$t|" "$out/$t/fix/Cargo.toml"
    cp "$vulti/Cargo.lock" "$out/$t/fix/"
    for p in release nolto size o2; do
        (cd "$out/$t/fix" && CARGO_TARGET_DIR="$out/target-$t-$p" cargo build --profile $p)
        x=$out/target-$t-$p/$p/nonce-residue-fix
        ($x; $x keys; $x outputs) > "$here/results/fix-$t-$p.txt"
    done
done
# On a quiet machine, in turns: .../release/nonce-residue-fix time
