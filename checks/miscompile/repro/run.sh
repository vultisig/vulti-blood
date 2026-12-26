#!/bin/sh
# Upstream's reproducer of the triangular pair loop miscompile, on one compiler,
# both back ends, --dev, --release --opt 0 and --release.
#   run.sh OUT [BLOOD]     OUT: an empty folder; BLOOD: the compiler (default: blood)
set -eu
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1"; out=$(cd "$1" && pwd); blood=${2:-blood}
export BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1
"$blood" --version
for cc in libllvm clang; do
    for how in "--dev" "--release --opt 0" "--release"; do
        exe=$out/$cc$(echo "$how" | tr -d ' ')
        # its own cache folder: no answer may come from another back end's build
        (cd "$here" && BLOOD_CACHE_DIR=$exe.cache BLOOD_RELEASE_CC=$cc BLOOD_DEV_CC=$cc "$blood" build . $how -o "$exe")
        echo "== $cc, $how"
        "$exe" || echo "exit $?"
    done
done
