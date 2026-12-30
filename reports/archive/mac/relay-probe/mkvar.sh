#!/bin/zsh
# mkvar.sh NAME PATCHES(ssl p1 p2 p3 ...): a scratch copy of attempt 3's blood/net with those changes, built as the archive was; OUT var/NAME
W=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/relay; cd $W; n=$1; shift; rm -rf var/$n; mkdir -p var/$n; cp -cR src var/$n/src
python3 $W/patches.py var/$n/src/blood/net $@ || exit 1
diff -ru src/blood/net var/$n/src/blood/net > var/$n/change.diff
source $W/env.sh; H=/Users/dev/Dev/Vulti/worktrees/mac/first-mac-build-relay/bindings/ios/CTailcat.xcframework/macos-arm64_x86_64/Headers
nice var/$n/src/checks/net/libtailcat/build.sh $H var/$n/out > var/$n/build.log 2>&1 || { tail -30 var/$n/build.log; exit 1; }
cc -dynamiclib -o var/$n/libtailcat.dylib -Wl,-force_load,var/$n/out/libtailcat.a && tail -1 var/$n/build.log
