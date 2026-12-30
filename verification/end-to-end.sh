#!/bin/sh
# Exit on any compiler failure, incomplete test run or unexpected verdict.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
export BLOOD_SRC=${BLOOD_SRC:-"$HOME/Dev/Vulti/blood-fork"}
export BLOOD_NO_VERDICT_CACHE=1
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
run_suite() {
    echo "Running $1"
    log="$work/$1.log"
    "$here/$1/run.sh" >"$log" 2>&1 || { cat "$log"; exit 1; }
    cat "$log"
    grep -qx "ok listed=0 picked=$2 executed=$2 passed=$2 failed=0 skipped=0 refused=0" "$log"
}
run_suite lifecycle 4
run_suite mirror 2
run_suite recovery 2
run_suite aead 2
run_suite algorithms 3
run_suite handshake 8
