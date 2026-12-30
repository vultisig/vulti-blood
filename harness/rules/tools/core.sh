#!/bin/bash
# core.sh WORKTREE OUT: workspace tests, clippy, fmt, extension
W=$1; O=$2; mkdir -p $O; cd $W || exit 1; . scripts/env.sh
cargo test --offline --release -j 6 --workspace --no-fail-fast > $O/workspace.log 2>&1; echo "workspace exit $?"
grep -E "FAILED|panicked" $O/workspace.log | head; awk '/^test result/{p+=$4;f+=$6;i+=$8}END{print "workspace",p,"passed",f,"failed",i,"ignored"}' $O/workspace.log
cargo clippy --offline -j 6 --workspace --all-targets -- -D warnings > $O/clippy.log 2>&1; echo "clippy exit $?: $(grep -c '^warning\|^error' $O/clippy.log) lines"
cargo fmt --all --check && echo fmt ok
cargo build --offline -j 6 -p vulti-ffi -p vulti-host > $O/build.log 2>&1; echo "debug build exit $?"
