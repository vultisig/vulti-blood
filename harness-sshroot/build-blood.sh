#!/bin/sh
# Builds blood/sshroot (release) as the static library this crate links.
# The compiler is release/pins' (scripts/compiler.sh).
#
#   target/m-sshroot/blood/libvr_sshroot.a
#
# VR_PKG=<dir> builds another copy of the package (the deliberately broken
# ones of the report) into VR_OUT=<dir>.
#
# With the word `bench`: the package and bench/seam_bench.blood, into
# target/m-sshroot/blood-bench, for the benchmark only.
set -eu
cd "$(dirname "$0")/.."
PATH="$PATH:$HOME/.blood/bin"
export PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
scripts/compiler.sh harness-sshroot   # release/pins' compiler and no other (VB_BLOOD=<version>: a trial)
if [ -z "${VR_PKG:-}" ]; then harness-sshroot/sync-copies.sh --check; fi
if [ "${1:-}" = bench ]; then
    VR_PKG=$(pwd)/target/m-sshroot/bench-pkg VR_OUT=$(pwd)/target/m-sshroot/blood-bench
    rm -rf "$VR_PKG"; mkdir -p "$VR_PKG"
    cp blood/sshroot/*.blood harness-sshroot/bench/seam_bench.blood "$VR_PKG/"
fi
out=${VR_OUT:-$(pwd)/target/m-sshroot/blood}
mkdir -p "$out"
cd "${VR_PKG:-blood/sshroot}"
blood build sshroot --release --emit staticlib --emit-header "$out/vr.h" -o "$out/libvr_sshroot.a"
ls -l "$out"
