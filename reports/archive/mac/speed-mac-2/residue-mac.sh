#!/bin/zsh
# the memory searches of mac/blood-ffi (residue.sh) on this Mac, over the committed library sources; both back ends
M=SCRATCH/mac3; E=$M/e38; V=$E/main; source $E/env.sh; export VB_ROOT=$V
nice env CARGO_HOME=$M/blood-core/cargohome CARGO_TARGET_DIR=$V/target/mac-cases cargo build --release --locked --offline -j 6 --manifest-path $V/mac/differential/Cargo.toml 2>&1 | tail -3
w=(); for d in $V/mac/blood-ffi/for-tests/*/; do w+=(--with $d); done
for k in own clang; do mkdir -p $V/target/mac-diff/$k; [ $k = clang ] && c=(--clang) || c=(); nice env VB_ROOT=DEV/vulti-blood $V/mac/blood-ffi/build.sh $c $w -o $V/target/mac-diff/$k > $E/logs/residue-build-$k.log 2>&1; echo "library $k: exit $?, $(tail -1 $E/logs/residue-build-$k.log)"; done
# cc with /proc/self/maps for a Mac
mkdir -p $E/ccshim; printf '#!/bin/sh\nexec /usr/bin/cc -include %s/blood-core/macos_maps.h "$@"\n' $M > $E/ccshim/cc; chmod +x $E/ccshim/cc
PATH=$E/ccshim:$PATH PYTHONPATH=$M/blood-core/pyshim $V/mac/blood-ffi/residue.sh; echo "residue exit $?"
