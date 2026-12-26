# Checks of blood/net/tailcat

Report: `reports/net/tailcat.md`. On PATH: `blood` 0.0.23 (`. reports/fork/upstream-0.0.23/use.sh 23rel`). `BLOOD_PKG_CACHE` names a cache that has upstream's `cbor`.

    checks/net/tailcat/stage.sh W          # the packages under one workspace, which Blood wants; W is a scratch folder
    cd W && blood test --release blood/net/tailcat
    cd W && BLOOD_RELEASE_CC=libllvm blood build tailcat.tool.main --release -o TOOL     # and clang, with a BLOOD_CACHE_DIR of its own
    checks/net/tailcat/live.sh TOOL PEER SCRATCH           # needs root; about 40 s. HOLD=260 in front: 5 minutes, renews the keys twice
    checks/net/tailcat/broken.py SCRATCH                   # about 2 minutes

PEER is `checks/net/tailcat-peer` built; its README says how.
