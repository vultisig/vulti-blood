#!/bin/sh
# The one command for a clean checkout: what the root workspace's tests need, then the tests.
#   scripts/check.sh [--slow] [arguments for cargo test]
# --slow: after them, the tests a plain `cargo test` leaves out for their minutes, each by name (25 minutes on 4 cores):
#   vb-picture_key's ten slow lines of the vectors (tests/vectors.rs).
# 1. Three tests compare the copies of Vulti's reference in the harnesses with Vulti's own files at the pinned commit, read from a clone
#    (VULTI_CLONE, else ../vulti). Where there is none, two of them pass having checked nothing and one fails. So the clone is made when it is
#    absent: github.com/vultisig/vulti, public, read only; nothing of it is built or run. An existing folder is left as it is.
# 2. scripts/build-blood.sh: the Blood libraries the tests load, and the crypto seam.
# 3. cargo test.
set -eu
cd "$(dirname "$0")/.."
clone=${VULTI_CLONE:-$(pwd)/../vulti}
[ -d "$clone" ] || git clone --quiet --no-checkout https://github.com/vultisig/vulti "$clone"
export VULTI_CLONE="$clone"
slow=; [ "${1:-}" != --slow ] || { slow=1; shift; }
scripts/build-blood.sh
[ -n "$slow" ] || exec cargo test "$@"
rc=0; cargo test "$@" || rc=$?
cargo test -p vb-picture_key --test vectors -- --ignored --exact every_side_reproduces_the_slow_vectors || rc=$?
exit "$rc"
