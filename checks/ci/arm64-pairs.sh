#!/bin/bash
# NEVER TO BE MERGED. On a real arm64 Linux machine: the steps of reading a log, timed alone (187367a58), then pairs of picture and key of harness-picture_key/tests/told.rs: does
# the told reader choose as the free one, and is every 20th picture the reference's? Made-up pictures and keys alone; 30 pairs in a piece, each piece's result printed as it ends.
#   arm64-pairs.sh make FOLDER           on x86-64, with the pinned compiler
#   arm64-pairs.sh run FOLDER FROM N MIN TIMES   on arm64: pieces from pair FROM on, N of them, none begun after MIN minutes; TIMES=yes: the log's steps first
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd); root=$(cd "$here/../.." && pwd); how=${1:?}; mkdir -p "${2:?}"; d=$(cd "$2" && pwd)
T=aarch64-unknown-linux-gnu
case $how in
make)
    unset BLOOD_CC BLOOD_LIBLLVM BLOOD_DB; export VB_BLOOD=0.0.27
    (cd "$root/blood/picture_key" && blood build picture_key --release --target $T --emit staticlib -o "$d/picture_key.a")
    cd "$root"; git fetch -q --depth 1 origin 187367a58d73d5e8052043122457f709800cbd33; rm -rf "$d/w" "$d/src"; git worktree add -q --detach "$d/w" FETCH_HEAD; b=$d/w/harness-sync/bench/log-read; mkdir "$d/src"
    cp "$d"/w/blood/sync/*.blood "$d/src/"; rm -f "$d"/src/*_tests.blood; cp "$b/parts.blood" "$d/src/"; cp "$b/parts.c" "$d/"
    (cd "$d/src" && blood build sync --release --target $T --emit staticlib --emit-header "$d/vy.h" -o "$d/libvy_sync.a"); git worktree remove --force "$d/w"; rm -rf "$d/src"; ls -l "$d" ;;
run)
    from=$3 n=$4 min=$5; lscpu | grep -E 'Model name|^CPU\(s\)|Stepping' || :
    cc -O2 -I"$d" "$d/parts.c" "$d/libvy_sync.a" -o "$d/parts" -lm -lpthread -ldl
    [ "${6:-}" != yes ] || { sleep 20; echo "== the steps of reading a log, load $(cut -d' ' -f1 /proc/loadavg)"; for _ in 1 2 3; do "$d/parts"; done; echo "== log: done"; }
    cc -shared -Wl,-Bsymbolic -Wl,--whole-archive "$d/picture_key.a" -Wl,--no-whole-archive -lm -lpthread -ldl -o "$d/picture_key.so"
    cd "$d"; R=rust-1.100.1-$T.tar.xz; curl -fsSL --retry 4 --proto '=https' -o $R https://static.rust-lang.org/dist/$R
    echo "480fe52727ce7372f0b2597c24e462bb3f25d1dc534a05c3e003cf7254e69153  $R" | sha256sum -c --quiet; mkdir rust-un; tar xJf $R -C rust-un --strip-components 1
    rust-un/install.sh --prefix="$d/rust" --components=rustc,cargo,rust-std-$T --disable-ldconfig > rust.out 2>&1; export PATH="$d/rust/bin:$PATH"; rm -rf rust-un $R
    cd "$root"; . scripts/reference.sh; reference_for_cargo; export VB_BLOOD_LIB_PICTURE_KEY="$d/picture_key.so" CARGO_TARGET_DIR="$d/cargo"
    cargo test --release --locked -p vb-picture_key --test told --no-run > "$d/built" 2>&1 || { tail -20 "$d/built"; exit 1; }
    t=$(find "$d/cargo" -type f -name 'told-*' -perm -u+x ! -name '*.d' | head -1); cd harness-picture_key; end=$(($(date +%s) + min * 60));
    mkdir -p "$d/said"; export t d end
    piece() { [ "$(date +%s)" -lt "$end" ] || { echo "piece $1: not begun"; return 0; }; s=$(date +%s); rc=0; VB_TOLD_PAIRS=30 VB_TOLD_FROM=$1 VB_TOLD_WHOLE=20 "$t" --nocapture > "$d/said/$1" 2>&1 || rc=$?
        echo "piece $1: exit $rc after $(($(date +%s) - s)) s: $(grep -E 'pairs from' "$d/said/$1")"; grep -E '^ +pair |^pair |panicked' "$d/said/$1" || :; echo $rc > "$d/said/$1.rc"; }; export -f piece
    seq "$from" 30 $((from + 30 * (n - 1))) | xargs -P"$(nproc)" -I{} bash -c 'piece {}'
    good=$(cat "$d"/said/*.rc | grep -cx 0 || :); all=$(ls "$d"/said/*.rc | wc -l); echo "arm64 pairs: $good of $all pieces good"; [ "$good" = "$all" ] ;;
esac
